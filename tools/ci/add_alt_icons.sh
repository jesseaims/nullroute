#!/usr/bin/env bash
# Alternate home-screen icons (Phase 8.4) for the iOS build. CI only (macOS).
#
#   tools/ci/add_alt_icons.sh catalog path/to/exported/xcode/project/dir
#       Adds one app icon set per icon written by tools/gen_icons.gd (build/icons/alt) to the
#       project's asset catalog: the icon, the same icon for the Dark appearance (so iOS does not
#       darken it) and a monochrome one for the Tinted appearance. Prints the icon names, space
#       separated, for xcodebuild's ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES: with it, Xcode
#       compiles the sets and declares them under CFBundleIcons > CFBundleAlternateIcons.
#
#   tools/ci/add_alt_icons.sh check path/to/App.app name...
#       Fails unless the built app's Info.plist declares every given alternate icon.
#
# UIApplication.setAlternateIconName("<id>") (native/src/backend_ios.m) then finds them.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
full_dir="${root}/build/icons/alt"
buddy=/usr/libexec/PlistBuddy

catalog() {
	local project_dir="$1"
	local catalogs
	catalogs="$(find "$project_dir" -maxdepth 3 -type d -name '*.xcassets')"
	if [[ -z "$catalogs" || "$(echo "$catalogs" | wc -l | tr -d ' ')" != "1" ]]; then
		echo "Expected exactly one asset catalog in ${project_dir}, found: ${catalogs:-none}" >&2
		exit 1
	fi
	shopt -s nullglob
	local icons=("${full_dir}"/*_tinted.png)
	if [[ ${#icons[@]} -eq 0 ]]; then
		echo "No alternate icons in ${full_dir} (run tools/gen_icons.gd)" >&2
		exit 1
	fi
	local names=()
	for tinted in "${icons[@]}"; do
		local id
		id="$(basename "$tinted" _tinted.png)"
		if [[ ! "$id" =~ ^[a-z][a-z0-9_]*$ ]]; then
			echo "Bad icon id: ${id}" >&2
			exit 1
		fi
		local set_dir="${catalogs}/${id}.appiconset"
		mkdir -p "$set_dir"
		cp "${full_dir}/${id}.png" "${set_dir}/${id}.png"
		cp "${full_dir}/${id}.png" "${set_dir}/${id}_dark.png"
		cp "$tinted" "${set_dir}/${id}_tinted.png"
		cat > "${set_dir}/Contents.json" << EOF
{
  "images" : [
    {
      "filename" : "${id}.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      "filename" : "${id}_dark.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ],
      "filename" : "${id}_tinted.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
EOF
		echo "Alternate icon set: ${set_dir}" >&2
		names+=("$id")
	done
	echo "${names[*]}"
}

check() {
	local plist="$1/Info.plist"
	shift
	test -f "$plist"
	"$buddy" -c "Print :CFBundleIcons:CFBundleAlternateIcons" "$plist"
	for id in "$@"; do
		if ! "$buddy" -c "Print :CFBundleIcons:CFBundleAlternateIcons:${id}" "$plist" > /dev/null 2>&1; then
			echo "Info.plist does not declare the alternate icon ${id}" >&2
			exit 1
		fi
	done
	echo "Info.plist declares the alternate icons: $*" >&2
}

case "${1:-}" in
	catalog) catalog "${2:?project directory}" ;;
	check) check "${2:?app bundle}" "${@:3}" ;;
	*)
		echo "usage: add_alt_icons.sh catalog <project dir> | check <app> <name>..." >&2
		exit 2
		;;
esac
