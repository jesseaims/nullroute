#!/usr/bin/env bash
# CI only: prints the GitHub Release notes for <version>: that version's CHANGELOG.md section
# followed by install notes. Fails when CHANGELOG.md has no "## [<version>]" section, so a tag
# cannot be released without its changelog entry.
# Usage: tools/ci/release_notes.sh <version> [changelog]
set -euo pipefail

version="${1:?version required, e.g. 0.1.0}"
changelog="${2:-CHANGELOG.md}"

section="$(awk -v header="## [${version}]" '
  index($0, header) == 1 { found = 1; next }
  found && /^## \[/ { exit }
  found && /^\[[^]]+\]: / { exit }
  found { print }
' "$changelog")"

if [[ -z "${section//[[:space:]]/}" ]]; then
  echo "CHANGELOG.md has no section for ${version}" >&2
  exit 1
fi

printf '%s\n' "$section" | sed -e '/./,$!d'
cat <<'NOTES'

---

**Install:** the `.ipa` is unsigned. Sideload it with a free Apple ID (Sideloadly or SideStore)
as described in `docs/IOS_BUILD.md`, and re-sign it every 7 days. Check the download against the
`.sha256` file. Back up your save (MORE > SETTINGS > EXPORT) before installing over an older build.
NOTES
