#!/usr/bin/env bash
# Replaces the README's pictures with the real app, drawn by the snapshot tests with sample data, so
# nobody's own words end up in public. Look at every picture before committing it.
#
#   ./Scripts/readme-shots.sh
set -euo pipefail
cd "$(cd "$(dirname "$0")/.." && pwd)"
shots="$(mktemp -d "${TMPDIR:-/tmp}/dictator-shots.XXXXXX")"
xcodegen generate -q
TEST_RUNNER_DICTATOR_SNAPSHOT_DIR="$shots" xcodebuild -quiet -project Dictator.xcodeproj -scheme Dictator \
  -derivedDataPath .build CODE_SIGNING_ALLOWED=NO test -only-testing:DictatorTests/HubSnapshotTests

# page title in the app, state, name in the README
while IFS='|' read -r page state name; do
  for theme in light dark; do
    from="$shots/hub-$page-$state-$theme.png"
    [[ -f "$from" ]] || { echo "Missing: $from" >&2; exit 1; }
    sips -s format jpeg -s formatOptions 88 --resampleWidth 1800 "$from" \
      --out "docs/assets/screens/$name-$theme.jpg" >/dev/null
  done
done <<'PAGES'
Home|full|home
Insights|full|insights
Style|full|style
Transforms|full|transforms
Transcribe files|full|files
Meeting notes|full|meetings
Vocabulary|full|vocabulary
Settings|full-appearance|pill-styles
PAGES
echo "New pictures are in docs/assets/screens. The originals, with every page empty and small, are in $shots."
