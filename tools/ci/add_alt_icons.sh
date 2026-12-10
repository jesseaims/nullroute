#!/usr/bin/env bash
# Adds the alternate home-screen icons (Phase 8.4) to an exported iOS app bundle. CI only (macOS:
# sips and PlistBuddy). Run on the unsigned .app before it is zipped into the IPA; Sideloadly
# signs the added files with the rest of the bundle.
#
#   tools/ci/add_alt_icons.sh path/to/nullroute.app
#
# For every assets/icons/alt/<id>.png (180x180, written by tools/gen_icons.gd) it copies
# AppIcon-<id>@3x.png and a 120x120 AppIcon-<id>@2x.png into the bundle and declares
# CFBundleIcons > CFBundleAlternateIcons > <id> in Info.plist, so that
# UIApplication.setAlternateIconName("<id>") works (native/src/backend_ios.m).
set -euo pipefail

app="${1:?usage: add_alt_icons.sh path/to/App.app}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
alt_dir="${root}/assets/icons/alt"
plist="${app}/Info.plist"
buddy=/usr/libexec/PlistBuddy

test -f "$plist"
shopt -s nullglob
icons=("${alt_dir}"/*.png)
if [[ ${#icons[@]} -eq 0 ]]; then
	echo "No alternate icons in ${alt_dir}" >&2
	exit 1
fi

"$buddy" -c "Print :CFBundleIcons" "$plist" > /dev/null 2>&1 || "$buddy" -c "Add :CFBundleIcons dict" "$plist"
"$buddy" -c "Delete :CFBundleIcons:CFBundleAlternateIcons" "$plist" > /dev/null 2>&1 || true
"$buddy" -c "Add :CFBundleIcons:CFBundleAlternateIcons dict" "$plist"

for png in "${icons[@]}"; do
	id="$(basename "$png" .png)"
	if [[ ! "$id" =~ ^[a-z][a-z0-9_]*$ ]]; then
		echo "Bad icon id: ${id}" >&2
		exit 1
	fi
	size="$(sips -g pixelWidth "$png" | awk '/pixelWidth/ {print $2}')"
	if [[ "$size" != "180" ]]; then
		echo "${png} is ${size}px wide, expected 180" >&2
		exit 1
	fi
	cp "$png" "${app}/AppIcon-${id}@3x.png"
	sips -z 120 120 "$png" --out "${app}/AppIcon-${id}@2x.png" > /dev/null
	key=":CFBundleIcons:CFBundleAlternateIcons:${id}"
	"$buddy" -c "Add ${key} dict" "$plist"
	"$buddy" -c "Add ${key}:CFBundleIconFiles array" "$plist"
	"$buddy" -c "Add ${key}:CFBundleIconFiles:0 string AppIcon-${id}" "$plist"
	"$buddy" -c "Add ${key}:UIPrerenderedIcon bool false" "$plist"
	echo "Alternate icon: ${id}"
done

"$buddy" -c "Print :CFBundleIcons" "$plist"
