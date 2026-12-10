#!/usr/bin/env bash
# Builds the NullrouteNative GDExtension (native/src) on macOS for the iOS export and registers
# it with the project. CI only; needs Xcode and $GODOT (the pinned editor).
#
#   native/bin/NullrouteNative.dylib          iOS arm64, UserNotifications backend (exported)
#   native/bin/NullrouteNative.macos.dylib    macOS stub backend, so the editor that exports can
#                                             load the extension (never exported to iOS)
#   native/nullroute_native.gdextension       generated here: never committed, so desktop
#                                             development and the test runs never load it
#   .godot/extension_list.cfg                 written before the first import: a Godot 4.7.2
#                                             editor that discovers a new extension during
#                                             a headless import crashes on exit, while one
#                                             listed here is loaded at startup and works.
#
# The C header comes from the pinned engine itself (--dump-gdextension-interface): the
# extension has no third-party dependency.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
src="${root}/native/src"
out="${root}/native/bin"
work="${root}/build/native"
min_ios="$(sed -n 's/^application\/min_ios_version="\(.*\)"$/\1/p' "${root}/export_presets.cfg")"
if [[ -z "${GODOT:-}" ]]; then
	echo "GODOT is not set" >&2
	exit 1
fi
if [[ -z "$min_ios" ]]; then
	echo "application/min_ios_version not found in export_presets.cfg" >&2
	exit 1
fi

rm -rf "$work" "$out"
mkdir -p "$work" "$out"
(cd "$work" && "$GODOT" --headless --dump-gdextension-interface > /dev/null)
test -f "${work}/gdextension_interface.h"

# GDExtension hands out every interface function as a generic pointer to be cast to its real
# type, which is exactly what -Wcast-function-type-mismatch reports.
common=(-std=c11 -O2 -Wall -Wextra -Werror -Wno-cast-function-type-mismatch
	-fvisibility=hidden -I"$work" -I"$src")

xcrun --sdk iphoneos clang "${common[@]}" -fobjc-arc \
	-arch arm64 -miphoneos-version-min="$min_ios" -dynamiclib \
	-framework Foundation -framework UIKit -framework UserNotifications \
	-o "${out}/NullrouteNative.dylib" \
	"${src}/nullroute_native.c" "${src}/backend_ios.m"

xcrun --sdk macosx clang "${common[@]}" \
	-arch x86_64 -arch arm64 -dynamiclib \
	-o "${out}/NullrouteNative.macos.dylib" \
	"${src}/nullroute_native.c" "${src}/backend_stub.c"

cat > "${root}/native/nullroute_native.gdextension" << 'EOF'
[configuration]

entry_symbol = "nullroute_native_init"
compatibility_minimum = "4.7"
reloadable = false

[libraries]

macos = "res://native/bin/NullrouteNative.macos.dylib"
ios = "res://native/bin/NullrouteNative.dylib"
EOF

mkdir -p "${root}/.godot"
echo "res://native/nullroute_native.gdextension" > "${root}/.godot/extension_list.cfg"

file "${out}/NullrouteNative.dylib" "${out}/NullrouteNative.macos.dylib"
nm -gU "${out}/NullrouteNative.dylib" | grep -q "_nullroute_native_init"
echo "NullrouteNative built (iOS ${min_ios}+)."
