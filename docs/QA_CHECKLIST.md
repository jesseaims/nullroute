# Manual QA checklist (on-device)

Run on the iPhone with the latest CI `.ipa`. Tick each item, note the build (`v<version> (<sha>)`
shown in the app) and the date. Items marked *(Phase N)* apply once that phase has landed.

## Phase 0: walking skeleton

Run 2026-12-09 on the owner's iPhone (iOS 27.2.1), build `v0.1.0 (71bc9f15)`: all items passed.

- [x] The `.ipa` installs via Sideloadly; the app launches.
- [x] Home screen shows the correct name (NULLROUTE) and the expected app icon.
- [x] Portrait only: rotating the phone does not rotate the app.
- [x] Tapping EXECUTE increments the counter.
- [x] Kill the app from the app switcher, relaunch: the counter keeps its value.
- [x] The version label shows `v0.1.0 (<sha>)` matching the CI run.
- [x] Files app → On My iPhone → NULLROUTE folder is visible.
- [x] Nothing is hidden behind the Dynamic Island or home indicator (layout is centered; the full
      safe-area work is in Phase 3).

## Phase 2: saves and offline progress

The skeleton screen now shows hashes, the rate and a "BUY LAPTOP" button (no Welcome Back screen
yet: offline gains just appear in the counter). A temporary diagnostics panel below the version
shows the load result, the last save and a lifecycle log (`saves/diag.log`).

Run 2026-12-09 on the owner's iPhone (iOS 27.2.1), build `v0.1.0 (4f2425a8)`. The first Phase 2
builds failed: every save was rejected on load with "checksum mismatch" (floats did not read back
bit for bit on iOS); fixed by hashing the re-parsed state rounded to 12 significant digits.

- [x] First launch after updating over the Phase 0 build: the old tap count shows up as hashes.
- [x] Buy a few laptops: the rate goes up and the hashes grow on their own.
- [x] Wait 15 s, kill the app from the app switcher, relaunch: hashes and laptops are kept.
- [x] Note the hashes and rate, go to the home screen for 2 min, come back: hashes grew by about
      rate × 120 × 0.5.
- [x] Same with the app killed instead of backgrounded (relaunch after ~2 min): similar gain.
- [x] Cap without waiting: background the app, turn off automatic time and move the clock forward
      6 h, reopen: gain is about rate × 4 h × 3600 × 0.5 (capped). Restore automatic time.
- [x] Clock rollback: move the clock back 1 h (not more: a free-Apple-ID signature only a few
      hours old may not be valid yet), reopen: no crash, hashes never go down. Restore automatic
      time. (Long gaps, the 7-day clamp and rollback math are covered by unit tests.)
- [x] Files app → NULLROUTE → `saves/` holds `save.json` and `save.bak1..3`.

## Phase 3: core UI

On Windows (`& $env:GODOT --path .`, portrait window) and then on the iPhone.

Run 2026-12-09 by the owner on Windows and on the iPhone (iOS 27.2.1), first build from the
public repository: all items passed.

- [x] First launch (no save): the boot sequence types out; a tap skips it; it never comes back.
- [x] Only TERMINAL at start; RIGS appears at 15 hashes, UPGRADES after the first rig, each with a
      toast and a console line.
- [x] Holding EXECUTE auto-taps (about 6 per second); the hint about holding disappears after.
- [x] Next goal line and quick-buy button make sense; quick buy buys what it says.
- [x] Rigs: x1/x10/x100/MAX change quantity and price; milestone bar fills; "best value" row is
      highlighted; only one `???` row below the last revealed rig.
- [x] Upgrades: filters work, the tab shows how many are affordable, long-press opens the details.
- [x] Scrolling the Rigs and Upgrades lists by dragging does not buy anything by accident.
- [x] Tapping the top bar shows lifetime hashes, tap value and play time.
- [x] iPhone in Italian: all text in Italian, numbers with a comma (`4,35K`); nothing clipped.
- [x] iPhone: nothing under the Dynamic Island or the home indicator; buttons easy to hit.
- [x] The first hour feels right: nothing important takes much longer than the "Next" estimate.

## Full checklist (from the brief, section 14)

- [x] Install from the CI IPA via Sideloadly; app launches; correct icon and name; portrait lock. (2026-12-09)
- [x] Safe areas correct (Dynamic Island, home indicator); nothing is clipped. (2026-12-09)
- [ ] Touch: tap, hold-to-auto-tap, long-press, scrolling lists, pan/zoom of the Exploit Tree.
      *(Phases 3-4)*
- [ ] Audio: sounds play; silent switch and other-audio behavior acceptable; sliders work. *(Phase 6)*
- [ ] Haptics: feel right, off switch works. *(Phase 6)*
- [x] Kill the app mid-session → relaunch → progress intact (within the autosave window). (2026-12-09)
- [ ] Background for 5 min / 1 h / overnight → Welcome Back screen correct; operations completed.
      *(Phases 4-5)*
- [x] Change the device clock backwards/forwards → no crash, no negative gain. (2026-12-09)
- [ ] Export save → reinstall app (same Apple ID) → data present; else import works. *(Phase 4)*
- [ ] 7-day expiry: backup reminder appears; re-sign and install over the old one keeps data.
- [ ] Performance: smooth 60 FPS with default effects; battery/thermal sane after 15 min; Battery
      Saver works. *(Phase 6)*
- [x] Languages: EN/IT complete, no clipped or missing strings; number formats correct. (2026-12-09)
- [ ] Accessibility: Reduce Motion, High Contrast, text size. *(Phase 6)*
- [ ] Diagnostics screen copies useful info. *(Phase 4)*
