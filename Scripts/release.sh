#!/usr/bin/env bash
# Makes a release of the version in project.yml: tests, builds the disk image, tags the commit and
# uploads a DRAFT release to GitHub. Nothing is public until you press Publish there.
#
#   ./Scripts/release.sh           # the whole thing
#   ./Scripts/release.sh --check   # only say whether this commit could be released
set -euo pipefail
cd "$(cd "$(dirname "$0")/.." && pwd)"
fail() { printf 'Not released: %s\n' "$1" >&2; exit 1; }

version="$(perl -ne 'print $1 if /^\s+MARKETING_VERSION: "([^"]*)"/' project.yml)"
name="$(perl -ne 'print $1 if /^\s+DICTATOR_RELEASE_NAME: "([^"]*)"/' project.yml)"
tag="v$version"
notes="$(VERSION="$version" perl -ne '
  if (/^## (\S+)/) { $on = ($1 eq $ENV{VERSION}); next }
  print if $on' CHANGELOG.md)"

git fetch -q origin main --tags
[[ "$(git branch --show-current)" == "main" ]] || fail "releases are made from main."
[[ -z "$(git status --porcelain)" ]] || fail "there are changes that aren't committed."
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || fail "main is not in step with GitHub. Pull or push first."
! git rev-parse -q --verify "refs/tags/$tag" >/dev/null || fail "$tag already exists. Run ./Scripts/version.sh with a new number."
[[ -n "${notes//[[:space:]]/}" ]] || fail "CHANGELOG.md has nothing under $version."
[[ "$notes" != *"What changed, in plain words."* ]] || fail "the $version section of CHANGELOG.md is still the placeholder."
! grep -q "^## $version .*(unreleased)" CHANGELOG.md || fail "put today's date in place of (unreleased) in CHANGELOG.md."
command -v gh >/dev/null 2>&1 || fail "the GitHub command line tool is missing. Run: brew install gh && gh auth login"
echo "Ready: Dictator $version $name, build $(git rev-list --count HEAD)."
[[ "${1:-}" != "--check" ]] || exit 0

./Scripts/test.sh
./Scripts/make-dmg.sh
dmg="dist/Dictator-$version.dmg"
[[ -f "$dmg" ]] || fail "$dmg was not built."
git tag -a "$tag" -m "Dictator $version $name"
git push origin "$tag"
gh release create "$tag" "$dmg" --draft --verify-tag --title "Dictator $version $name" --notes "$notes

This build is not notarized. The first time you open it, macOS asks you to allow it in System Settings, under Privacy & Security.

SHA-256: \`$(shasum -a 256 "$dmg" | cut -d' ' -f1)\`"
echo "A draft of $tag is on GitHub. Look it over there and press Publish."
