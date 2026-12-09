#!/usr/bin/env bash
# Downloads the pinned GUT release into addons/gut (git-ignored) and verifies its checksum.
# Usage: tools/install_gut.sh
set -euo pipefail

GUT_VERSION="9.7.1"
GUT_SHA256="6da99c4e9228d9bec3fb4bd1730a487770a989f0f511dac82a2897a964613385"
URL="https://github.com/bitwes/Gut/archive/refs/tags/v${GUT_VERSION}.tar.gz"

root="$(cd "$(dirname "$0")/.." && pwd)"
marker="$root/addons/gut/.nullroute-gut-version"
if [[ -f "$marker" && "$(cat "$marker")" == "$GUT_VERSION" ]]; then
  echo "GUT $GUT_VERSION already installed."
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/gut.tar.gz" "$URL"
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "$tmp/gut.tar.gz" | cut -d" " -f1)"
else
  actual="$(shasum -a 256 "$tmp/gut.tar.gz" | cut -d" " -f1)"
fi
if [[ "$actual" != "$GUT_SHA256" ]]; then
  echo "Checksum mismatch for GUT $GUT_VERSION: $actual" >&2
  exit 1
fi
tar -xzf "$tmp/gut.tar.gz" -C "$tmp"
rm -rf "$root/addons/gut"
mkdir -p "$root/addons"
cp -R "$tmp/Gut-${GUT_VERSION}/addons/gut" "$root/addons/gut"
echo "$GUT_VERSION" > "$marker"
echo "Installed GUT $GUT_VERSION."
