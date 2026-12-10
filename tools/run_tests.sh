#!/usr/bin/env bash
# Imports the project, validates data and runs the full GUT suite headless.
# Fails on any test failure and on any engine/script error or warning in the output.
# Usage: GODOT=/path/to/godot tools/run_tests.sh
set -uo pipefail

if [[ -z "${GODOT:-}" ]]; then
  echo "GODOT is not set. Point it to the Godot $(cat "$(dirname "$0")/../.godot-version") console executable." >&2
  exit 2
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
log_dir="$root/build/test-logs"
# Isolated save directory: tests and tools never touch the real save.
export NULLROUTE_SAVE_DIR="$root/build/test-saves"
rm -rf "$NULLROUTE_SAVE_DIR"
mkdir -p "$log_dir"
status=0

"$root/tools/install_gut.sh" || exit 1

# Returns non-zero when the log contains errors or warnings.
check_log() {
  if grep -E "^(SCRIPT ERROR|ERROR|WARNING|USER ERROR|USER WARNING|SCRIPT WARNING):" "$1"; then
    echo "::error::Errors or warnings found in $(basename "$1")" >&2
    return 1
  fi
}

run_step() {
  local name="$1"
  shift
  echo "=== $name ==="
  "$GODOT" "$@" 2>&1 | tee "$log_dir/$name.log"
  local code=${PIPESTATUS[0]}
  if [[ $code -ne 0 ]]; then
    echo "::error::$name exited with code $code" >&2
    status=1
  fi
  check_log "$log_dir/$name.log" || status=1
}

# On a fresh checkout the translations registered in project.godot do not exist until the CSV
# is imported, so the first import logs "Cannot open file" errors: run it once unchecked.
if [[ ! -f "$root/i18n/strings.en.translation" ]]; then
  echo "=== import (bootstrap) ==="
  "$GODOT" --headless --path "$root" --import > "$log_dir/import_bootstrap.log" 2>&1
fi
run_step import --headless --path "$root" --import
run_step validate_data --headless --path "$root" -s res://tools/validate_data.gd
run_step tests --headless --path "$root" -s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
# Pacing targets (data/balance.json -> pacing) must hold for both player models.
run_step balance_active --headless --path "$root" -s res://tools/balance_sim.gd -- --strategy=active --hours=3 --prestige --assert
run_step balance_idle --headless --path "$root" -s res://tools/balance_sim.gd -- --strategy=idle_checker --hours=80 --assert
run_step balance_campaign --headless --path "$root" -s res://tools/balance_sim.gd -- --strategy=active --hours=5 --campaign --assert

if [[ $status -eq 0 ]]; then
  echo "All checks passed."
fi
exit $status
