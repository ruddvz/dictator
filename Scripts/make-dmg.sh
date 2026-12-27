#!/usr/bin/env bash
# Builds dist/Dictator-<version>.dmg: an ad-hoc signed app (not tied to this Mac's local
# certificate) plus an Applications shortcut and short install notes, in a branded window.
#
# Finder arranges the window, so macOS may ask once whether your terminal may control Finder.
# Without that permission the disk image still works; it just opens as a plain window.
#
# This is NOT notarized. macOS Gatekeeper blocks it on first open until the user allows it in
# System Settings → Privacy & Security → "Open Anyway" (see the notes inside the DMG).
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

DICTATOR_AD_HOC=1 ./Scripts/package-app.sh
app="dist/Dictator.app"
[[ -d "$app" ]] || { echo "Build failed: $app is missing." >&2; exit 1; }
codesign --verify --deep --strict "$app"

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
dmg="dist/Dictator-$version.dmg"
volume="Dictator $version"
work="$(mktemp -d)"
stage="$work/stage"
mkdir "$stage"
mount_point=""
cleanup() {
  if [[ -n "$mount_point" ]]; then hdiutil detach -quiet -force "$mount_point" || true; fi
  rm -rf "$work"
}
trap cleanup EXIT

ditto "$app" "$stage/Dictator.app"
ln -s /Applications "$stage/Applications"
cat > "$stage/READ ME FIRST.txt" <<'NOTES'
Install Dictator
1. Drag Dictator onto Applications.
2. Open Dictator from Applications. macOS will say it can't verify the app (it isn't notarized).
   Click Done, then open System Settings → Privacy & Security, scroll down, click "Open Anyway"
   next to Dictator, and confirm. You only do this once per downloaded version.
   (Terminal alternative: xattr -dr com.apple.quarantine /Applications/Dictator.app)
3. Allow Microphone and Speech Recognition when asked.
4. System Settings → Privacy & Security → Accessibility → switch Dictator on.
5. Hold fn, speak, release. For the best accuracy choose Parakeet in Settings → Dictation.

After an update you may need to switch Dictator off and on again under Accessibility.
Nothing leaves your Mac. Source and notices: https://github.com/ruddvz/dictator
NOTES

# The window's background (both resolutions in one TIFF) and the volume's icon.
icons="Dictator/Assets.xcassets/AppIcon.appiconset"
mkdir "$stage/.background" "$work/Dictator.iconset"
tiffutil -cathidpicheck Scripts/brand/dmg-background.png "Scripts/brand/dmg-background@2x.png" \
  -out "$stage/.background/background.tiff"
cp "$icons"/icon_*.png "$work/Dictator.iconset/"
iconutil -c icns "$work/Dictator.iconset" -o "$stage/.VolumeIcon.icns"

hdiutil create -quiet -volname "$volume" -srcfolder "$stage" -fs HFS+ -format UDRW -ov "$work/layout.dmg"
mount_point="$(hdiutil attach -readwrite -noverify -noautoopen "$work/layout.dmg" | awk -F'\t' '/\/Volumes\// { print $NF; exit }')"
[[ -d "$mount_point" ]] || { echo "Could not mount the disk image." >&2; exit 1; }
if command -v SetFile >/dev/null 2>&1; then SetFile -a C "$mount_point" || true; fi

# Positions match the arrow and the words in Scripts/brand/build.mjs. The window is 28 pt taller
# than the picture for its title bar.
if ! osascript - "$(basename "$mount_point")" >/dev/null <<'LAYOUT'
on run argv
  with timeout of 60 seconds
    tell application "Finder"
      tell disk (item 1 of argv)
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {240, 160, 900, 668}
        set options to icon view options of container window
        set arrangement of options to not arranged
        set icon size of options to 112
        set text size of options to 13
        set background picture of options to file ".background:background.tiff"
        set position of item "Dictator.app" of container window to {170, 206}
        set position of item "Applications" of container window to {490, 206}
        set position of item "READ ME FIRST.txt" of container window to {330, 392}
        update without registering applications
        delay 2
        close
      end tell
    end tell
  end timeout
end run
LAYOUT
then
  echo "Note: Finder didn't arrange the window, so the disk image opens as a plain one." >&2
fi
rm -rf "$mount_point/.fseventsd" "$mount_point/.Trashes"
sync
for attempt in 1 2 3 4 5; do
  if hdiutil detach -quiet "$mount_point"; then mount_point=""; break; fi
  sleep "$attempt"
done
[[ -z "$mount_point" ]] || { echo "The disk image is still in use; close anything that has it open." >&2; exit 1; }

rm -f "$dmg"
hdiutil convert -quiet "$work/layout.dmg" -format UDZO -imagekey zlib-level=9 -o "$dmg"
echo "Built $dmg ($(du -h "$dmg" | cut -f1))"
shasum -a 256 "$dmg"
