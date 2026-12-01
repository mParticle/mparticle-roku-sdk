#!/bin/sh
# Writes a release version into every file that carries it. Run from the repository root:
#
#   scripts/bump-version.sh <version> [patch|minor|major]
#
# The release tooling runs it, then updates CHANGELOG.md and opens the release pull request. The bump type is
# accepted for a common interface and not needed here. Works with GNU and BSD sed, without Node.
set -eu

usage() {
  echo "usage: $0 <version> [patch|minor|major], where <version> is like 1.2.3" >&2
  exit 2
}

VERSION="${1:-}"
# Anything but digits and dots (a newline included) is refused before any file is touched.
case "$VERSION" in
  "" | *[!0-9.]*) usage ;;
esac
printf '%s' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || usage

# sed -i differs between GNU and BSD sed, so each file is rewritten through a temporary copy, removed if sed fails.
replace() {
  file="$1"
  shift
  tmp="$file.bump.$$"
  if ! sed "$@" "$file" > "$tmp"; then
    rm -f "$tmp"
    exit 1
  fi
  mv "$tmp" "$file"
}

fail() {
  echo "$0: $1" >&2
  exit 1
}

replace mParticleCore.brs \
  -e "s/^    SDK_VERSION = \"[0-9][0-9.]*\"\$/    SDK_VERSION = \"${VERSION}\"/"
grep -q "^    SDK_VERSION = \"${VERSION}\"\$" mParticleCore.brs || fail "could not set SDK_VERSION in mParticleCore.brs"

# The package's own version is the only two-space-indented "version" key in package.json and package-lock.json.
replace package.json \
  -e "s/^  \"version\": \"[^\"]*\",\$/  \"version\": \"${VERSION}\",/"
grep -q "^  \"version\": \"${VERSION}\",\$" package.json || fail "could not set the version in package.json"

# package-lock.json also carries it in the root package's entry, "" under "packages". Dependencies keep theirs.
replace package-lock.json \
  -e "s/^  \"version\": \"[^\"]*\",\$/  \"version\": \"${VERSION}\",/" \
  -e "/^    \"\": {\$/,/^    }/s/^      \"version\": \"[^\"]*\",\$/      \"version\": \"${VERSION}\",/"
grep -q "^  \"version\": \"${VERSION}\",\$" package-lock.json || fail "could not set the version in package-lock.json"
sed -n "/^    \"\": {\$/,/^    }/p" package-lock.json | grep -q "^      \"version\": \"${VERSION}\",\$" \
  || fail "could not set the root package's version in package-lock.json"

# VERSION last: it is the file that starts a release, so it changes only once everything else has.
printf '%s\n' "$VERSION" > VERSION
