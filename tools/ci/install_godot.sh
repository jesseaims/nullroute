#!/usr/bin/env bash
# CI only: downloads the official Godot release pinned in .godot-version, verifies it against
# the release's SHA512-SUMS.txt, and exports GODOT=<binary> to $GITHUB_ENV (or prints it).
# Usage: tools/ci/install_godot.sh <linux|macos> [--with-ios-templates]
set -euo pipefail

platform="${1:?platform required: linux or macos}"
with_templates="${2:-}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
version="$(tr -d '[:space:]' < "$root/.godot-version")"
tag="${version}-stable"
base="https://github.com/godotengine/godot/releases/download/${tag}"
dest="${RUNNER_TEMP:-/tmp}/godot-${version}"
mkdir -p "$dest"
cd "$dest"

case "$platform" in
  linux) asset="Godot_v${tag}_linux.x86_64.zip" ;;
  macos) asset="Godot_v${tag}_macos.universal.zip" ;;
  *) echo "Unknown platform: $platform" >&2; exit 2 ;;
esac

if command -v sha512sum >/dev/null 2>&1; then
  sha512() { sha512sum "$@"; }
else
  sha512() { shasum -a 512 "$@"; }
fi

fetch_verified() {
  local name="$1"
  curl -fsSL --retry 3 -o "$name" "$base/$name"
  local expected
  expected="$(grep -E "  ${name}\$" SHA512-SUMS.txt | cut -d' ' -f1)"
  if [[ -z "$expected" ]]; then
    echo "No checksum listed for $name" >&2
    exit 1
  fi
  local actual
  actual="$(sha512 "$name" | cut -d' ' -f1)"
  if [[ "$actual" != "$expected" ]]; then
    echo "Checksum mismatch for $name" >&2
    exit 1
  fi
  echo "Verified $name"
}

curl -fsSL --retry 3 -o SHA512-SUMS.txt "$base/SHA512-SUMS.txt"
fetch_verified "$asset"
unzip -q -o "$asset"

if [[ "$platform" == "linux" ]]; then
  godot_bin="$dest/Godot_v${tag}_linux.x86_64"
  templates_dir="$HOME/.local/share/godot/export_templates/${version}.stable"
else
  godot_bin="$dest/Godot.app/Contents/MacOS/Godot"
  templates_dir="$HOME/Library/Application Support/Godot/export_templates/${version}.stable"
fi
chmod +x "$godot_bin"

if [[ "$with_templates" == "--with-ios-templates" ]]; then
  tpz="Godot_v${tag}_export_templates.tpz"
  fetch_verified "$tpz"
  # Only the iOS template is needed; extract it instead of the whole archive.
  unzip -q -o "$tpz" "templates/ios.zip" "templates/version.txt"
  mkdir -p "$templates_dir"
  mv templates/ios.zip templates/version.txt "$templates_dir/"
  rm -f "$tpz"
  echo "Installed iOS export template into $templates_dir"
fi

"$godot_bin" --version
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "GODOT=$godot_bin" >> "$GITHUB_ENV"
else
  echo "GODOT=$godot_bin"
fi
