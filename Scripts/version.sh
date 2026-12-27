#!/usr/bin/env bash
# Shows or changes Dictator's version.
#
#   ./Scripts/version.sh                  # 2.0.0 Silk, build 212 (755c6dc)
#   ./Scripts/version.sh 2.1.0            # a new version that keeps its release name
#   ./Scripts/version.sh 3.0.0 "Velvet"   # a new version with a new name
#
# Versions are MAJOR.MINOR.PATCH: a redesign or a break in saved data is major, a new feature is
# minor, a fix is patch. The build number is never typed: it is the number of commits.
set -euo pipefail
cd "$(cd "$(dirname "$0")/.." && pwd)"

setting() { perl -ne 'print $1 if /^\s+'"$1"': "([^"]*)"/' project.yml; }
number="$(setting MARKETING_VERSION)"
name="$(setting DICTATOR_RELEASE_NAME)"

if [[ $# -eq 0 ]]; then
  echo "$number $name, build $(git rev-list --count HEAD) ($(git rev-parse --short=7 HEAD))"
  exit 0
fi

new="$1"
new_name="${2:-$name}"
[[ "$new" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "A version looks like 2.1.0, not \"$new\"." >&2; exit 1; }
[[ "$new_name" =~ ^[A-Za-z0-9\ ]+$ ]] || { echo "A release name is letters, digits and spaces." >&2; exit 1; }
if git rev-parse -q --verify "refs/tags/v$new" >/dev/null; then
  echo "v$new is already released. Choose a higher number." >&2; exit 1
fi

NEW="$new" NAME="$new_name" perl -pi -e '
  s/^(\s+MARKETING_VERSION: )"[^"]*"/$1"$ENV{NEW}"/;
  s/^(\s+DICTATOR_RELEASE_NAME: )"[^"]*"/$1"$ENV{NAME}"/;' project.yml
if ! grep -q "^## $new " CHANGELOG.md; then
  NEW="$new" NAME="$new_name" TODAY="$(date +%Y-%m-%d)" perl -0pi -e '
    s/^(## \d)/## $ENV{NEW} $ENV{NAME} ($ENV{TODAY})\n\n- What changed, in plain words.\n\n$1/m' CHANGELOG.md
  echo "Added a section to CHANGELOG.md. Fill it in before releasing."
fi
echo "Dictator is now $new $new_name."
