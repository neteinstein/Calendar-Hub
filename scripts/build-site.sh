#!/usr/bin/env bash
# Builds the landing page into build/site (or the folder given as the first argument): the
# files in site/, plus the icon, screenshots, install pictures and demo video from docs/, so
# the page always shows the README's current images. The version comes from Support/Info.plist.
# The Pages workflow runs it and publishes the result; SITE_URL is the address it's served at.
#
# To look at it locally:
#   scripts/build-site.sh && python3 -m http.server -d build/site 8000
set -euo pipefail

cd "$(dirname "$0")/.."
OUT="${1:-build/site}"
SITE_URL="${SITE_URL:-https://neteinstein.github.io/Calendar-Hub}"
SITE_URL="${SITE_URL%/}"

VERSION="$(sed -n '/<key>CFBundleShortVersionString<\/key>/{n;s:.*<string>\(.*\)</string>.*:\1:p;}' Support/Info.plist)"
[[ -n "$VERSION" ]] || { echo "No CFBundleShortVersionString in Support/Info.plist" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$OUT/screenshots" "$OUT/download"

cp site/favicon.png site/apple-touch-icon.png "$OUT/"
cp docs/icon.png docs/poster.jpg docs/calendar-hub.mp4 "$OUT/"
cp docs/screenshots/*.webp "$OUT/screenshots/"
cp docs/download/*.webp "$OUT/download/"

sed -e "s|__VERSION__|$VERSION|g" -e "s|__SITE_URL__|$SITE_URL|g" site/index.html > "$OUT/index.html"

echo "Built $OUT for Calendar Hub $VERSION ($SITE_URL)"
