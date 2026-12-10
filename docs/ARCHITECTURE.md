# Architecture

Living document. The target design is in `docs/PROJECT_BRIEF.md`, section 6; this file records
what actually exists.

## Layers

```
data/*.json ──► ContentDB (validated, immutable at runtime)
src/core/      pure logic: state + rules, injected time (dt) and randomness
src/autoload/  thin glue singletons (Events, GameService, SaveManager, Audio, Haptics)
src/ui/        scenes that render state and call GameService
```

`src/core/` never touches `Node`, `SceneTree`, autoloads, `Input`, `OS` or `DisplayServer`
(it may read files through `FileAccess`, only in `ContentDB.load_from_dir`).

## Core (`src/core/`)

| File | Class | Role |
|---|---|---|
| `bignum.gd` | `BigNum` | Non-negative mantissa/exponent number; `*_in_place` ops for hot paths. |
| `number_format.gd` | `NumberFormat` | Short / scientific / engineering display, 3 significant digits. |
| `content/generator_def.gd`, `content/upgrade_def.gd` | `GeneratorDef`, `UpgradeDef` | Parsed content records. |
| `content/balance.gd` | `Balance` | Dotted-path access to `balance.json` + required-key validation. |
| `content_db.gd` | `ContentDB` | Loads, parses and validates content (ids, references, sanity). |
| `effects.gd`, `effect_totals.gd` | `Effects`, `EffectTotals` | Effect registry, validation and aggregation. |
| `conditions.gd` | `Conditions` | The one evaluator for `requires` / `condition` (+ progress, validation). |
| `economy.gd` | `Economy` | Cost formulas, bulk buy, `max_affordable`, milestones. |
| `game_state.gd`, `buff.gd` | `GameState`, `Buff` | All mutable data; temporary multipliers. |
| `overclock.gd` | `Overclock` | Meter, decay, activation, cooldown. |
| `simulation.gd` | `Simulation` | Production/tap math with cached totals, tick, taps, purchases, reveals, upgrade status, previews. |
| `offline.gd` | `Offline` | Offline progress (cap, efficiency, clock rollback): closed form, or stepwise with Cron jobs buying rigs. |
| `fixed_step.gd` | `FixedStep` | Frame delta → whole logic steps, with a catch-up cap. |
| `save/save_codec.gd` | `SaveCodec` | GameState ⇄ versioned, checksummed JSON; export strings. |
| `save/migrations.gd` | `Migrations` | Schema migration chain; Phase 0 skeleton save import. |
| `save/save_store.gd` | `SaveStore` | Atomic writes, 3 rotating backups, ordered recovery. |
| `save/backup_reminder.gd` | `BackupReminder` | When to nag about exporting (7-day sideload expiry). |
| `disclosure.gd` | `Disclosure` | Tab unlocks, one-time hints and the boot flag (stored in `GameState.flags`). |
| `advisor.gd` | `Advisor` | Payback times, best-payback rig, quick buy, next goal and its ETA, upgrade badge count. |
| `console_log.gd` | `ConsoleLog` | 50-line Terminal log of translation keys + arguments. |
| `content/achievement_def.gd`, `content/exploit_def.gd`, `content/events_def.gd` | `AchievementDef`, `ExploitDef`, `EventsDef` | Parsed badges, Exploit Tree nodes and intrusion event tuning. |
| `achievements.gd` | `Achievements` | Badge unlock checks, progress, the +1% additive bonus per badge. |
| `secret_badges.gd` | `SecretBadges` | Predicates for `custom` conditions (registered on `Simulation.custom_conditions`). |
| `prestige.gd` | `Prestige` | Zero-Day gain, preview, readiness, the reset (what resets and what stays). |
| `event_director.gd` | `EventDirector` | Intrusion events with an injected RNG: timing, one at a time, weighted rewards. |
| `auto_buy.gd` | `AutoBuy` | Cron jobs from `auto_buy` effects: one round per interval in play, batched rounds offline. |
| `game_settings.gd` | `GameSettings` | Player preferences with validation (stored apart from the save). |
| `content/operation_def.gd`, `content/market_item_def.gd`, `content/story_beat_def.gd` | `OperationDef`, `MarketItemDef`, `StoryBeatDef` | Parsed Operation targets, Black Market items and story beats. |
| `operations.gd` | `Operations` | Slots, cost, reward, wall-clock progress, collect with loot (injected RNG), offline count, prestige handling. |
| `black_market.gd` | `BlackMarket` | Item status and purchase, theme ownership/equip, loot fragments, Time Capsule. |
| `story.gd` | `Story` | One-time story beats (seen ids in `GameState.flags`). |
| `audio_levels.gd` | `AudioLevels` | Bus names; settings level → decibels (squared curve); every bus volume. |
| `rate_limiter.gd` | `RateLimiter` | At most N actions per second, with the time passed in (sound and haptic throttling). |
| `haptic_patterns.gd` | `HapticPatterns` | Haptic presets (duration, amplitude, rate) and the low/off levels. |
| `count_up.gd` | `CountUp` | Displayed number that counts up to big jumps (log-space interpolation, cubic ease-out). |
| `singularity.gd` | `Singularity` | Prestige layer 2: availability, Kernel Fragment gain, preview, reset, backfill for older saves. |
| `reminders.gd` | `Reminders` | Local notifications to schedule when the app goes to the background (offline cap, operations, comeback). |
| `content/season_def.gd`, `seasons.gd` | `SeasonDef`, `Seasons` | Seasonal events: the season running on an injected date (windows may wrap the year), the next one, the production multiplier, token awards, the season's shop. |
| `license_notices.gd` | `LicenseNotices` | Third-party notice blocks and license texts from the engine's data (passed in); reflows hard-wrapped text. |

### Caching and the tick

`Simulation` caches `EffectTotals`, base rate, rate, tap value and reveal thresholds. They are
rebuilt only after `mark_dirty()` (purchases, buffs starting/ending). `tick(dt)` uses the cached
rate (`hashes += rate * dt` via `add_scaled_in_place`), never loops over upgrades and allocates
nothing. Exploits and badges are folded into the totals with upgrades. GameService feeds it fixed 0.1 s steps through `FixedStep` (1 s catch-up cap; longer
gaps go through the offline path).

## Autoloads (`src/autoload/`)

| Singleton | Role |
|---|---|
| `Events` | Signal bus (state replaced, taps, purchases, saves, offline report, load failures, badges, prestige, intrusion events, settings). |
| `GameService` | Owns `ContentDB`, `GameState`, `Simulation`, `EventDirector` and `GameSettings`; runs the fixed-step tick (events and cron jobs included) and the 4 Hz discovery check (badges, prestige readiness, tabs, reveals, the season from the local date); UI commands; debug helpers. |
| `SaveManager` | Load on start, autosave, lifecycle saves (also on prestige and exploit buys), offline progress, export/import, `settings.json`. |
| `DiagLogger` (`diag_logger.gd`) | `Logger` registered with `OS.add_logger`: last 200 engine/script log lines for Diagnostics. |
| `Audio` | Buses, pooled and throttled sound effects mapped to Events, the ambient music, volumes from the settings. |
| `Haptics` | Presets mapped to Events (manual taps come from the Terminal), throttled; vibrates on mobile only. |
| `Notifier` | Local notifications through the `NullrouteNative` extension: on pause, schedules `Reminders.plan` when the setting is on and removes by id only the reminders that left the plan (the system runs removals and additions in no guaranteed order); cancels everything on resume; permission; a no-op without the extension. |
| `AppIcons` | Alternate home-screen icons through the same extension: lists nothing and changes nothing unless the system supports them; switches only to owned icon items and keeps the choice in `GameSettings.app_icon`. |

## Native extension (`native/`)

`NullrouteNative` is a small GDExtension in C and Objective-C, written against the plain C
interface (`gdextension_interface.h`), which `tools/ci/build_native.sh` dumps from the pinned
engine (`--dump-gdextension-interface`): there is no third-party native code. It registers one
abstract class with static methods only (`backend_kind`; notifications:
`request_notification_permission`, `notification_permission`, `schedule_notification`,
`cancel_notification`, `cancel_notifications`, `scheduled_count`, `pending_count`,
`failed_count`; icons: `app_icons_supported`, `set_app_icon`, `app_icon_failures`); GDScript
reaches them with `ClassDB.class_call_static`, so nothing breaks where the class does not exist.
The platform work is a backend behind `native/src/backend.h`: `backend_ios.m`
(UserNotifications and `setAlternateIconName`; neither needs an entitlement, so a free Apple ID
is enough) and `backend_stub.c` (records calls; used by the macOS editor in CI and for desktop
tests of the bindings). The autoloads route their native calls through a replaceable callable,
so integration tests drive them with a fake iOS backend.

The alternate icons enter the app through the exported Xcode project: `tools/ci/add_alt_icons.sh`
adds one app icon set per icon to its asset catalog (the 1024 px icon from `build/icons/alt/`,
the same image for the Dark appearance so iOS does not darken it, and a white-on-black one for
the Tinted appearance), and `xcodebuild` gets their names in
`ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`, so Xcode compiles them and declares them under
`CFBundleIcons > CFBundleAlternateIcons`. The script checks the archived `Info.plist` afterwards.

Only the iOS workflow builds it, on the macOS runner, before the import: an arm64 iOS
`NullrouteNative.dylib` (the exporter turns it into an embedded `NullrouteNative.framework`) and a
universal macOS stub so the exporting editor can load the extension. The `.gdextension` file is
generated there and git-ignored, so desktop development and the test runs never load native
code. The script also writes `.godot/extension_list.cfg` before the first import: a Godot 4.7.2
editor that discovers a new extension during a headless import crashes on exit (an empty
extension does not; one that registers a class does), while an extension listed there is loaded
at startup and works. The bindings were tested on Windows with an MSVC build of the stub.

Intrusion events spawn only while `GameService.can_spawn_events()`: app running, boot finished
and no modal open (each modal registers a blocker while visible).

## UI (`src/ui/`)

One script per scene, same name; nodes are reached with `%UniqueName`. Screens refresh from
GameService on a timer while visible (10 Hz; advice that previews many purchases at 2 Hz) and
when they become visible. Buttons call GameService; nothing in the UI computes game values.

| Scene / script | Role |
|---|---|
| `main.tscn` | Root: theme, language, safe area, top bar, screens, tab bar, toasts, boot overlay. |
| `top_bar.tscn` | Hashes and rate; tap for lifetime, tap value, play time. |
| `nav_bar.tscn` | Bottom tabs, added as `Disclosure` unlocks them; badge on Upgrades. |
| `screens/terminal_screen.tscn` | Console, next goal, quick buy, EXECUTE (hold = auto-tap at `tap.auto_tap_rate`). |
| `screens/rigs_screen.tscn` + `rig_row.tscn` | Buy modes x1/x10/x100/MAX, rows with milestone bar, best payback highlighted, only the next locked rig shown as `???`. |
| `screens/upgrades_screen.tscn` + `upgrade_card.tscn` | Filters, cards sorted by cost, long-press details with requirements. |
| `toast_layer.tscn`, `boot_sequence.tscn` | Non-blocking notifications; first-launch typewriter boot (tap to skip). |
| `theme/theme_builder.gd` | Builds the `Theme` from `data/themes.json` + JetBrains Mono; type variations (`DimLabel`, `HighlightPanel`, `ExecuteButton`, ...). |
| `components/safe_area_container.gd` | Margins from `DisplayServer.get_display_safe_area()` on mobile. |
| `screens/terminal_screen.tscn` (Phase 4) | Adds the Overclock meter, status and pulsing button. |
| `event_overlay.gd` | Intrusion event button at a random position over the screens, with a lifetime bar. |
| `screens/exploits_screen.tscn` | Zero-Day counter and explanation, prestige preview, `HoldButton` (1.5 s), Exploit Tree, node details and purchase. |
| `components/exploit_tree.gd` | Tree canvas: node labels + requirement lines; drag to pan, pinch / wheel / +- to zoom; taps hit-tested by the control. |
| `screens/more_screen.tscn` + `screens/more/*.gd` | Chips for Stats, Badges, Settings, Diagnostics panes (built in code). |
| `dialogs/*.gd` (`ModalBase`) | Welcome Back (count-up), load failed (retry / import / start fresh), import (paste or file, preview, confirm), open-source licenses (built on open, freed on close). |
| `backup_banner.gd` | Backup reminder: export, later (snooze), dismiss. |
| `components/hold_button.gd`, `ui_build.gd` | Hold-to-confirm button; small widget factories for code-built UI. |
| `ui_format.gd`, `glyphs.gd` | Locale-aware numbers/durations, console line and upgrade texts; ASCII rig glyphs. |
| `fx/fx_director.gd` | Created by `main.gd`: adds or removes the CRT overlay, shows the rain, plays glitch flashes and screen shakes from Events. |
| `fx/crt_overlay.gd` + `crt.gdshader`, `fx/rain.gdshader` | CRT post effect over everything (screen texture); procedural code rain behind the layout (`%Rain`). |
| `fx/floater_pool.gd`, `fx/press_fx.gd` | Pooled "+N" labels over EXECUTE; squash-and-flash press feedback for buttons. |
| `fx/wipe_sequence.gd` | The Wipe & Reinstall sequence (blocks input and intrusion events while it plays). |

Settings (`GameSettings`) are applied by `main.gd`: language (Auto = the device language if it is
`en` or `it`, otherwise English), number notation (`UiFormat.mode`), text size and High Contrast
(the theme is rebuilt with `ThemeBuilder.build(palette, scale)`), the frame cap and low-processor
mode (`GameSettings.target_fps`, `low_processor_mode`). Audio applies the volumes, FxDirector the
CRT and rain; animated widgets ask `GameSettings.motion_enabled()` / `effect_active()`.
All text goes through translation keys in `i18n/strings.csv`; keys are never built
dynamically, so `validate_data.gd` can check that every key used in `src/` exists and that
none is unused.

## Saves (brief section 7)

Files live in `user://saves/` (visible in the iOS Files app):

- `save.json`: `{schema_version, app_version, saved_at_unix, checksum, state}`. The checksum is
  SHA-256 of a canonical JSON of the state as parsed back from text (sorted keys, every number
  rounded to 12 significant digits), so hand edits or truncation are detected while last-bit
  float parsing differences between platforms (seen on iOS) are not.
- `save.tmp`: written first, read back and parsed, then renamed over `save.json` after rotating
  `save.json` → `save.bak1` → `save.bak2` → `save.bak3`. A crash at any point leaves a valid file.
- Load order: `save.json`, `save.tmp`, `save.bak1..3`; the first valid one wins and a recovery is
  reported. Loading never deletes or rewrites anything. If files exist but none is valid,
  autosave is blocked until the player retries, imports, or confirms a fresh start (which first
  copies the unreadable files into `unreadable_<timestamp>/`).
- `save.pre_import.json`: copy of the save taken before an import overwrites it.
- `nullroute_export.txt`: the last export string `NR1:<base64 gzip JSON>:<crc32>`.

Saves happen every `save.autosave_interval_s` (10 s), after each upgrade purchase, and on
`APPLICATION_PAUSED` (iOS gives about 5 s), focus out and quit. Migrations: one function per
schema step in `Migrations.steps()`, each covered by a frozen fixture in `test/fixtures/`.
The Phase 0 `user://skeleton_save.json` is migrated once (taps → hashes) when no save exists.

Headless runs (tests, tools) never touch the real save: SaveManager is disabled unless
`NULLROUTE_SAVE_DIR` is set, and the test runners point it at `build/test-saves/`.

## Tools (`tools/`, headless `SceneTree` scripts)

| Script | Role |
|---|---|
| `validate_data.gd` | Content + translation validation (CI). |
| `gen_upgrades.gd` | Regenerates the 50 per-rig upgrades in `data/upgrades.json`. |
| `balance_sim.gd` | Policy-driven player on a virtual clock; pacing report and `--assert`. |
| `gen_icons.gd` | App icon from `assets/icons/source/` or a procedural placeholder; the launch image; the alternate icons, always procedural, one per icon item of the Black Market: 180 px previews in `assets/icons/alt/` (committed) and 1024 px normal and tinted icons in `build/icons/alt/` (for CI). |
| `gen_sfx.gd` | Synthesizes the sound effects and music layers into `assets/audio/` (deterministic). |
| `perf_probe.gd` | Needs a window: late-game run with every effect on; checks the brief 9.4 budget. |
| `ci/build_native.sh` | CI only (macOS): builds and registers the `NullrouteNative` extension (see Native extension). |
| `ci/add_alt_icons.sh` | CI only (macOS): adds the alternate icons to the exported asset catalog, then checks the archived `Info.plist` (see Native extension). |

## Translations

`i18n/strings.csv` (`keys,en,it`). Content references keys only. Placeholders such as `{rig}`
are filled by the UI with `String.format`.

## Tests (`test/`)

GUT. `unit/` covers every core module (golden values computed by hand in comments),
`integration/` drives SaveManager + GameService on a scratch folder, `smoke/` instantiates every
scene. `fixtures/` holds frozen save files (never regenerate an existing one). `helpers/test_content.gd` is a small hand-made content set.

## Performance (brief 9.4)

`tools/perf_probe.gd` measures script time per frame between two marker nodes (first and last
process priority). `Performance.TIME_PROCESS` is not an average: the engine reports the worst
frame of the last second, so it is printed separately. On the development PC (Windows,
Compatibility renderer, late-game state, every effect on, 10 taps/s, a tab change every 2 s):
script time 0.36 ms per frame on average, 2.5 ms at the 95th percentile, 60 FPS, 66 MB static
memory, an 8 KB late-game save. Device numbers come from MORE > DIAG on the iPhone (FPS, frame
and tick time, memory, startup time).

## Build info

`project.godot` has `nullroute/build/commit="dev"`. The iOS workflow rewrites it to the short git
SHA before export; the app reads it with `ProjectSettings.get_setting()`.
