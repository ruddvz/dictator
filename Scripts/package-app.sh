#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

xcodegen generate
derived_data="$(mktemp -d "${TMPDIR:-/tmp}/Dictator-build.XXXXXX")"
stage_dir=""
backup_dir=""
backup_path=""
cleanup() {
  rm -rf "$derived_data"
  if [[ -n "$stage_dir" && -d "$stage_dir" ]]; then rm -rf "$stage_dir"; fi
  if [[ -n "$backup_path" && -d "$backup_path" && ! -d "$project_root/dist/Dictator.app" ]]; then
    mv "$backup_path" "$project_root/dist/Dictator.app"
  fi
  if [[ -n "$backup_dir" && -d "$backup_dir" ]]; then rm -rf "$backup_dir"; fi
}
trap cleanup EXIT
# Every build says which one it is: the build number is the number of commits, and About shows the
# commit too, with a "+" when it was built with changes that weren't committed.
version_settings=()
if build_number="$(git rev-list --count HEAD 2>/dev/null)" && commit="$(git rev-parse --short=7 HEAD 2>/dev/null)"; then
  if [[ -n "$(git status --porcelain --untracked-files=no 2>/dev/null)" ]]; then commit="$commit+"; fi
  version_settings+=("CURRENT_PROJECT_VERSION=$build_number" "DICTATOR_COMMIT=$commit")
fi
# DICTATOR_SWIFT_FLAGS adds compile conditions for a developer build, e.g. "-D LIVE_TYPING_REHEARSAL".
extra_build_settings=()
if [[ -n "${DICTATOR_SWIFT_FLAGS:-}" ]]; then
  extra_build_settings+=("OTHER_SWIFT_FLAGS=\$(inherited) $DICTATOR_SWIFT_FLAGS")
fi
xcodebuild -quiet -project Dictator.xcodeproj -scheme Dictator -configuration Release -derivedDataPath "$derived_data" CODE_SIGNING_ALLOWED=NO build ${version_settings[@]+"${version_settings[@]}"} ${extra_build_settings[@]+"${extra_build_settings[@]}"}
app_path="$derived_data/Build/Products/Release/Dictator.app"
mkdir -p "$project_root/dist"
stage_dir="$(mktemp -d "$project_root/dist/.Dictator-stage.XXXXXX")"
staged_app="$stage_dir/Dictator.app"
ditto "$app_path" "$staged_app"
resources="$staged_app/Contents/Resources"
mkdir -p "$resources"
cp "$project_root/docs/LOCAL_MODEL_EVALUATION.md" "$resources/"
cp "$project_root/NOTICE.md" "$resources/"
cp "$project_root/LICENSE" "$resources/"
cp "$project_root/docs/licenses/ARGMAX-MIT-LICENSE.txt" "$resources/"
cp "$project_root/docs/licenses/ARGMAX-NOTICES.txt" "$resources/"
cp "$project_root/docs/licenses/FLUIDAUDIO-APACHE-LICENSE.txt" "$resources/"
cp "$project_root/docs/licenses/FLUIDAUDIO-FASTCLUSTER-LICENSE.md" "$resources/"
cp "$project_root/docs/licenses/LLAMA-CPP-MIT-LICENSE.txt" "$resources/"
# macOS ties Accessibility to the signing certificate. An ad-hoc build has none, so every
# rebuild loses Accessibility (fn key and typing into apps) even when microphone and Speech
# survive. Sign with the local identity from Scripts/make-signing-identity.sh when it exists.
# Distribution builds should use a real Developer ID. DICTATOR_AD_HOC=1 skips the local identity
# (used by make-dmg.sh so a shared build never depends on this Mac's certificate).
identity="$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Dictator Local Signing"/ { print $2; exit }')"
# An identity that exists but cannot sign (keychain prompt refused, or nobody there to answer it)
# stops the build. Falling back to ad-hoc would install an app macOS no longer trusts.
sign_with() {
  codesign --force --deep --sign "$1" --timestamp=none "$staged_app" && return 0
  echo "Signing failed, so nothing was changed. Unlock the Mac, run this again, and choose Always Allow if macOS asks about the signing key." >&2
  exit 1
}
signed=0
if [[ -n "${DICTATOR_SIGNING_IDENTITY:-}" ]]; then
  sign_with "$DICTATOR_SIGNING_IDENTITY"
  signed=1
elif [[ -n "$identity" && -z "${DICTATOR_AD_HOC:-}" ]]; then
  sign_with "$identity"
  signed=1
fi

if [[ "$signed" -eq 0 ]]; then
  # Deep-sign nested frameworks with their own identifiers, then give only the app its stable
  # requirement. Passing the app requirement to `--deep` incorrectly stamps it onto frameworks.
  codesign --force --deep --sign - --timestamp=none "$staged_app"
  codesign --force --sign - --timestamp=none \
    -r='designated => identifier "com.ruddvz.dictator"' "$staged_app"
fi
destination="$project_root/dist/Dictator.app"
if [[ -e "$destination" ]]; then
  backup_dir="$(mktemp -d "$project_root/dist/.Dictator-backup.XXXXXX")"
  backup_path="$backup_dir/Dictator.app"
  mv "$destination" "$backup_path"
fi
mv "$staged_app" "$destination"
if [[ -n "$backup_path" ]]; then
  rm -rf "$backup_dir"
  backup_dir=""
  backup_path=""
fi
rmdir "$stage_dir"
stage_dir=""
plist="$project_root/dist/Dictator.app/Contents/Info.plist"
read_plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }
echo "Built Dictator $(read_plist CFBundleShortVersionString) (build $(read_plist CFBundleVersion), $(read_plist DictatorCommit)) at $project_root/dist/Dictator.app"
