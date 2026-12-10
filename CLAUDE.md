# CLAUDE.md

NULLROUTE: a hacker-themed idle/incremental game for iPhone. Godot 4 (version in
`.godot-version`), GDScript with static typing, Compatibility renderer, 2D, portrait only.
Developed on Windows; the unsigned `.ipa` is built by GitHub Actions on macOS and sideloaded.
The repo is **public** (Actions minutes on standard runners are free; the iOS workflow still runs
only on manual dispatch and `v*` tags). Never commit third-party images: the app icon is generated.
Full spec and every decision already taken: `docs/PROJECT_BRIEF.md` (read it; do not re-litigate).

## Working agreement

- Talk to the owner in **Italian**. Code, comments, identifiers, commits and docs in **English**
  (README also in Italian: `README.it.md`).
- Work phase by phase (brief section 12). At the end of a phase: run all tests, summarize, list
  manual checks, **stop for review**.
- Small conventional commits (`feat:`, `fix:`, `test:`, `docs:`, `chore:`, `ci:`). Run tests
  before every commit. Never force-push or rewrite history.
- Never claim something works on the iPhone unless the owner confirmed it. Add an item to
  `docs/QA_CHECKLIST.md` instead.
- If the brief is ambiguous or contradicts the docs of the pinned Godot version: stop and ask.

## Commands

The `GODOT` environment variable must point to the Godot **console** executable of the pinned
version (Windows: `Godot_v<version>-stable_win64_console.exe`).

| Task | PowerShell | Git Bash / CI |
|---|---|---|
| Install test framework (GUT, pinned + checksum) | `tools/install_gut.ps1` | `tools/install_gut.sh` |
| Import + validate data + all tests | `tools/run_tests.ps1` | `tools/run_tests.sh` |
| Validate data only | `& $env:GODOT --headless -s res://tools/validate_data.gd` | `"$GODOT" --headless -s res://tools/validate_data.gd` |
| Regenerate app icon (uses `assets/icons/source/icon_source.*` if present) | `& $env:GODOT --headless -s res://tools/gen_icons.gd` | same with `"$GODOT"` |
| Regenerate per-rig upgrades | `& $env:GODOT --headless -s res://tools/gen_upgrades.gd` | same with `"$GODOT"` |
| Regenerate sound effects and music | `& $env:GODOT --headless -s res://tools/gen_sfx.gd` | same with `"$GODOT"` |
| Performance check (needs a window) | `& $env:GODOT --path . -s res://tools/perf_probe.gd` | same with `"$GODOT"` |
| Balance report (see docs/BALANCE.md) | `& $env:GODOT --headless -s res://tools/balance_sim.gd -- --strategy=active --hours=1.5` | same with `"$GODOT"` |
| Lint / format (needs Python + `pip install gdtoolkit==4.5.0`) | `gdlint src tools test`; `gdformat src tools test` | same |
| Run the game | `& $env:GODOT --path .` | `"$GODOT" --path .` |

The test runners fail on any test failure **and** on any `ERROR:`/`WARNING:` line in Godot's
output. Logs go to `build/test-logs/`.

## Architecture rules (brief section 6)

- `src/core/`: **pure** logic. Never references `Node`, `SceneTree`, autoloads, `Input`, `OS`,
  `DisplayServer`. Time and randomness are injected. Every public function has unit tests.
- `src/autoload/`: thin glue (GameService owns state and the tick; Events is the signal bus).
- `src/ui/`: renders state and calls GameService. **No game math in UI.** No `get_node("../..")`;
  use `%UniqueName`, exported refs and signals. One script per scene, same name.
- Content lives in `data/*.json`, validated by `tools/validate_data.gd` in CI.
- Big numbers use `BigNum` (Phase 1), never raw floats for currencies.
- Tools are Godot headless scripts (`godot --headless -s tools/<name>.gd`); helper shell scripts
  come in `.ps1` + `.sh` pairs. `tools/ci/` scripts are CI-only (bash).

## Coding standards

- Static typing everywhere (`untyped_declaration` is an error in `project.godot`).
- `snake_case` files/functions/vars, `PascalCase` classes, `UPPER_SNAKE` constants.
- `##` doc comments on public APIs. No magic numbers (use `data/balance.json` or constants).
- Never compare floats with `==`. No `await get_tree().create_timer()` for game logic.
- Format with `gdformat`, lint with `gdlint` (config: `gdlintrc`). CI enforces both.
- LF line endings everywhere.
- User-facing strings go through `tr()` (i18n lands in Phase 3; the Phase 0 skeleton is exempt).

## Never do

- Network access, analytics, ads, IAP, accounts, push notifications, iCloud.
- Commit secrets, signing material, Apple IDs, or large binaries. `addons/gut/` is downloaded,
  not committed.
- Hard-code the bundle ID in logic, user-facing strings, or data-worthy numbers.
- Real brand names, real IPs (use 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24), real exploits.
- Add third-party addons/actions without asking. Actions are pinned by full commit SHA.
- Skip tests or leave CI red. Start a new phase without the owner's review.

## Status

- Phase 0 (foundations + walking skeleton): done, verified on device 2026-12-09.
- Phase 1 (core simulation, no UI): done.
- Phase 2 (saves, offline progress): done, verified on device 2026-12-09.
- Phase 3 (core UI, theme, i18n, tuning): done, verified on Windows and device 2026-12-09.
- Phase 4 (meta systems): done, verified on Windows and device 2026-12-09 (prestige cycle and
  Exploit Tree on Windows only; on-device check pending a natural first prestige).
- Phase 5 (Operations, Credits, Black Market, themes, story beats): done, verified by the owner
  2026-12-10 (iPhone checks with the debug IPA, see `docs/IOS_BUILD.md`).
- Phase 6 (polish: sound, music, haptics, CRT and other effects, launch screen, performance):
  done, verified by the owner on device 2026-12-10.
- Phase 7 (release hardening: final balance pass, licenses screen, docs, release workflow):
  done, verified by the owner 2026-12-10; `v0.1.0` released (tag on `999ef88b`).
- Phase 8 (stretch backlog), items chosen by the owner 2026-12-10, one at a time with a review
  after each: (1) prestige layer 2: done, verified by the owner 2026-12-10; (2) offline cron
  jobs: done, verified by the owner 2026-12-10; (3) local notifications: done, verified
  by the owner 2026-12-10 (native extension in `native/`, built by the iOS workflow); (4) alternate
  icons: done, verified by the owner 2026-12-10 (icon sets added to the exported asset catalog
  by `tools/ci/add_alt_icons.sh`);
  (5) seasonal events: done, verified by the owner 2026-12-10. Not chosen: more languages,
  capture mode.
- UI rebrand ("premium terminal", `PRODUCT.md`): done, verified by the owner on device
  2026-12-10. `v0.2.0` released.
