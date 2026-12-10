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

## Phase 4: meta systems

On Windows first, then on the iPhone. Debug builds (Windows editor runs) have a "Debug tools"
section at the bottom of MORE → DIAG (+1 h of production, 1 h time warp, make prestige
available, trigger an event, unlock tabs); the release IPA does not.

Run 2026-12-09 by the owner on Windows and on the iPhone, after two touch-scrolling fixes in the
More tab: all items passed except the backup banner, which cannot appear yet. The prestige cycle and the Exploit Tree (pan, pinch, install,
persistence) were checked on Windows only; on the iPhone they wait for a natural first prestige.

- [x] Overclock: tapping fills the meter; at 100% the button pulses (not with Reduce Motion);
      activating gives x3 (rate in the top bar), then a cooldown countdown.
- [x] Intrusion events: first one about 90 s after starting (not during the boot sequence or
      with a dialog open); it disappears after about 12 s; tapping it gives a reward (toast and
      console line).
- [x] MORE appears after the first rig; STATS update live; BADGES shows progress bars and `???`
      for secrets; each new badge shows a toast without interrupting tapping.
- [x] EXPLOITS appears when the first Zero-Day is reachable; the preview shows gain, new total and *(Windows only)*
      multiplier; holding WIPE & REINSTALL for 1.5 s resets the run (releasing early cancels).
- [x] After the reset: hashes, rigs and upgrades are gone; badges, Zero-Days and tabs remain. *(Windows only)*
- [x] Exploit Tree: drag to pan, pinch (iPhone) or +/- to zoom, tap a node for details, INSTALL *(Windows only)*
      spends Zero-Days and the bonus explanation updates.
- [x] Kill and relaunch after a prestige and an exploit purchase: everything is still there. *(Windows only)*
- [x] Welcome Back: background the app (or close it) for more than a minute; the screen shows time
      away, the gain counting up (tap skips it) and the cap/efficiency explanation.
- [x] Settings: language EN/IT/Auto, number notation, text size, High Contrast, Reduce Motion,
      Battery Saver all apply immediately and survive a relaunch.
- [x] Export copies a NR1 string (toast) and writes `nullroute_export.txt` in Files; Import → PASTE
      or FROM FILE → CHECK shows the preview; REPLACE restores it.
- [x] Reset save: RESET SAVE, then hold 3 s; a new game starts; the old files are in an
      `unreadable_<time>` folder in Files.
- [x] Diagnostics: values update; COPY DIAGNOSTICS puts useful text in the clipboard.
- [ ] Backup banner (only if the last export is older than 5 days): EXPORT / LATER / DISMISS work.
      *(Not seen yet: it appears only 5 days after the last export.)*

## Phase 5: Operations, Black Market, story

On Windows first, then on the iPhone. DIAG debug tools add "+500 credits" and the 1 h time warp
also moves running operations forward; they exist only in debug builds (running from the editor
or `--path .` on Windows) and in the debug IPA (see docs/IOS_BUILD.md), never in the release
IPA. With the release IPA, Credits come from real operations (the cheapest theme costs 150 CR:
e.g. one 8 h operation on the first target).

Run 2026-12-10 by the owner: all items passed. Theme persistence first failed (a TRY preview
looked kept after backgrounding); after the fix it was re-checked on the iPhone with the debug
IPA, including a kill from the app switcher.

- [x] OPS appears at 1M lifetime hashes (toast); the top bar shows Credits and Zero-Days.
- [x] Pick a target and a duration: cost, reward, time and loot chance update; LAUNCH pays the
      hashes and the slot shows a progress bar and the time left. With all slots busy the button
      says so.
- [x] Start a 5-minute operation, **close the app completely** (swipe it away) and reopen after
      more than 5 minutes: Welcome Back says "1 operations finished", the console and a toast
      announce it, the OPS tab shows a badge, and COLLECT (pulsing) pays the Credits.
- [x] Start a 30-minute operation, background the app (no kill) for a while, come back: the time
      left has gone down by the real time away.
- [x] Kill and relaunch with an operation still running: it is still there with the right time
      left.
- [x] MORE → MARKET: Credits shown; TRY shows a theme for a few seconds and goes back; BUY spends
      Credits and switches to the theme; USE switches between owned themes; the theme survives a
      relaunch, even right after the purchase and with the app killed from the app switcher.
      TRY is only a preview (a toast says so): leaving the app ends it. Check that each theme
      (Paper especially) is readable everywhere.
- [x] Spare Botnet adds a slot; Rented Botnet is locked until Spare Botnet is owned; Time Capsule
      adds about 1 h of production (console line).
- [x] Wipe & Reinstall with a running operation: the preview warns that it will be cancelled;
      Credits, themes and Black Market items remain.
- [x] Story lines appear (blue-ish) as milestones are reached, typed out letter by letter; a tap
      on the console shows the whole line; Reduce Motion shows them at once.
- [x] Where Credits go: the first COLLECT adds a console line pointing to MORE > MARKET; the
      bottom of OPS explains the Black Market and OPEN BLACK MARKET opens it; tapping "CR · ZD"
      in the top bar opens it too (tapping elsewhere on the top bar still shows the details).
- [x] Italian: OPS, MARKET and the story lines are translated.

- [x] Exploit Tree on the iPhone: while pinching, moving both fingers also moves the view
      (zoom and pan together); one finger still pans; a tap still selects a node. (2026-12-10)

## Phase 6: polish (sound, haptics, effects, performance)

On Windows first, then on the iPhone (release or debug IPA). Settings are in MORE > SETTINGS.

- [x] Launch: the launch screen shows the ">_" glyph and NULLROUTE on the dark green background,
      with no white flash, then the game.
- [x] Sound: taps click (also while holding EXECUTE), purchases, upgrades, badges, intrusion events
      (appear, catch, miss), overclock and the reset each have their own sound; nothing is harsh
      or too loud; Cron jobs purchases are silent.
- [x] Music: a soft drone with occasional notes; Music at 0% or Mute stops it; the -/+ rows change
      the master, sound effects and music volumes in 10% steps.
- [x] iPhone: with the silent switch on, the game is silent; music from another app (e.g. a podcast)
      keeps playing while the game makes sounds.
- [x] Haptics (iPhone): a light tick on each EXECUTE tap (not while holding), a tap on purchases,
      a stronger one on overclock, milestones and the reset; Low is weaker; Off has none.
- [x] CRT at 50% (default): scanlines, slightly curved edges, darker corners, a faint flicker;
      text stays readable everywhere, also with the Paper theme and with High Contrast. 100% is
      stronger but readable; 0% removes everything (taps still land where expected).
- [x] Each effect switch works on its own: scanlines, curvature, chromatic aberration, flicker,
      glitch, code rain (visible in the gaps between panels).
- [x] Glitch flash when an intrusion event appears and on Wipe & Reinstall.
- [x] Screen shake when a rig reaches a milestone (e.g. 25 owned) and when buying 100+ at once.
- [x] "+N" numbers float up from EXECUTE; buttons squash and flash when pressed; the hashes in
      the top bar roll up after a big gain (Time Capsule, a caught lump sum).
- [x] Wipe & Reinstall: a ~3.5 s sequence of fake commands, then the fresh run; the first time it
      cannot be skipped, later a tap skips it. (2026-12-10, debug IPA)
- [x] Reduce Motion: no flicker, glitch, rain, shake, floating numbers or squash.
- [x] Battery Saver: no flicker or rain, 30 FPS (DIAG shows max_fps=30 low_cpu=true).
- [x] Performance (iPhone, DIAG): about 60 FPS while tapping with all effects on; note the frame
      time, memory and startup values and report them; the phone does not get warm in 10 minutes.
      (2026-12-10, release IPA: 60 FPS, frame max 14.1 ms, tick 0.05 ms, startup 637 ms; memory is
      not tracked in release builds, DIAG now shows "n/a (release)".)

## Phase 7: release candidate (before tagging v0.1.0)

Use the **release** IPA (not debug) built from the commit to be tagged, installed over the build
you play with. (2026-12-10: checked on `999ef88b`, tagged `v0.1.0`.)

- [x] Install over the current build: the save is kept; MORE > SETTINGS shows `v0.1.0 (<sha>)`
      with the sha of the workflow run; DIAG has no debug tools.
- [x] MORE > SETTINGS > OPEN-SOURCE LICENSES opens, scrolls with a finger to the end, CLOSE
      returns to Settings; the text is readable (also in Italian and with text size L).
- [x] Volume rows step by 10% (0%, 10%, ... 100%); CRT still steps by 20%.
- [x] A normal 15-minute session (tapping, buying, an operation, an intrusion event): no crash,
      no stuck screen, nothing unexpected.
- [ ] The unchecked items of the full checklist below: 7-day expiry (can be checked at the next
      re-sign). Touch and background for 5 min / 1 h / overnight: done (2026-12-10).

## Phase 8.1: prestige layer 2 (Singularity)

Debug IPA: MORE > DIAG > "DEBUG: make the Singularity available" (also unlocks the KERNEL view).
Export your save first if you want to keep it clean. Verified by the owner on device 2026-12-10.

- [x] After updating, the existing save loads; EXPLOITS shows no KERNEL chip until 300 Zero-Days
      have been earned (or the debug button is used).
- [x] When the Singularity becomes available: a toast and a console line; EXPLOITS gets the
      EXPLOITS / KERNEL chips; the top bar shows "· N KF".
- [x] KERNEL view: Kernel Fragments and bonus, the preview text (gain, total, next threshold,
      what resets), the 3 s hold button, the 13-module tree (pan, pinch, select, install with KF).
- [x] Holding SINGULARITY: the terminal sequence, glitch, sound, strong haptic; afterwards
      Zero-Days are 0, the Exploit Tree is empty, rigs and upgrades are reset, Credits, Black
      Market, badges and Kernel modules are kept; a new run starts.
- [x] Kernel modules work: Root Shell doubles production, Init Daemon buys tier 1-3 rigs on its
      own right after the reset, Zero-Day Broker raises the Wipe & Reinstall preview.
- [x] Kill and reopen the app: Kernel Fragments, modules and the Singularity count (STATS) stay.

## Phase 8.2: offline cron jobs

Debug IPA: MORE > DIAG > "DEBUG: time warp 1 h (offline path)" goes through the real offline path
(it shows a toast, not Welcome Back, but the rig counts and the rate change the same way).
Verified by the owner on device 2026-12-10.

- [x] With Cron jobs owned (Exploit Tree persistence branch or Kernel modules), send the app to
      the background for a few minutes: Welcome Back says "Cron jobs bought N rigs", the RIGS
      counts went up and the rate is higher than before closing.
- [x] Without Cron jobs Welcome Back looks as before (no Cron jobs line).
- [x] Reopening after a long absence (hours) with Cron jobs shows no noticeable freeze before
      Welcome Back.

## Phase 8.3: local notifications

Debug IPA. MORE > DIAG shows a "notifications:" line; "unavailable" means the native extension
did not load (report it).

- [x] DIAG line reads "notifications: off  permission 0 ..." (not "unavailable"). (2026-12-10)
- [x] MORE > SETTINGS has a Notifications section; turning it on shows the iOS permission prompt
      once. Allow it. (2026-12-10)
- [x] DIAG > "DEBUG: test notification in 10 s", then go to the home screen: the test
      notification arrives with sound. (2026-12-10)
- If a notification does not arrive: schedule it again, leave DIAG and reopen it before it is
  due. The "notifications:" line should read "pending 1" (or more) and "refused 0"; report the
  line (COPY) either way.
- [x] With rigs producing and an operation running, go to the home screen: when the operation
      ends, "Operation complete" arrives. (The offline-buffer one arrives after the offline cap,
      4 h or more; the comeback one after 24 h.) (2026-12-10)
- [x] Reopen the app before they fire: nothing arrives later (they are cancelled). (2026-12-10)
- [x] Turn the setting off and go to the home screen: no notification arrives. (2026-12-10)
- [x] Deny the permission (iOS Settings > Notifications > NULLROUTE, or reinstall and refuse):
      the game Settings shows the "Blocked by iOS" hint. (2026-12-10)

## Phase 8.4: alternate icons

Debug IPA. MORE > DIAG shows an "app icon:" line; "unavailable" means the native extension did
not load or iOS does not support alternate icons (report it). Get Credits with DIAG > DEBUG
buttons if needed.

- [x] DIAG line reads "app icon: default  refused 0" (not "unavailable"). (2026-12-10)
- [x] MORE > MARKET has a HOME ICONS section with four icons and their previews; Zero-Day and
      Singularity are not listed yet (on a save with no prestige / no Singularity). (2026-12-10)
- [x] Buy one icon: MORE > SETTINGS > App icon lists "Phosphor (default)" and the bought icon,
      with previews; the default reads "(in use)". (2026-12-10)
- [x] Tap the bought icon: iOS shows its "You have changed the icon" alert, the home screen shows
      the new icon, and Settings marks it "(in use)". DIAG shows its id and "refused 0". (2026-12-10)
- [x] Back to the default icon: the original icon returns. (2026-12-10)
- [x] Paper with the home screen in Dark mode (long press > Edit > Customize > Dark): it stays
      light, as in Light mode. (2026-12-10)
- [x] In Tinted mode: the glyph in the chosen tint. (2026-12-10)
- [x] After DIAG > DEBUG prestige (and Singularity), Zero-Day (and Singularity) appear in the
      Market; buy and use them. (2026-12-10)
- [x] Kill and relaunch the app: the chosen icon stays, Settings still marks it. (2026-12-10)

## Phase 8.5: seasonal events

Debug IPA. No season runs on the test date (Dec 10); MORE > DIAG shows a "season:" line and a
"DEBUG: next season" button that cycles Halloween, Year-End Freeze, Glitch Day, Heatwave, none,
then back to the date. The new icons need the build to add them: use this IPA.

- [x] DIAG line reads "season: none (date)"; the Market starts with "Next season: Year-End
      Freeze, from Dec 15." (Italian: "dal 15 dic"). (2026-12-10)
- [x] DEBUG: next season → the console says the season is live; the Market opens with its
      header, description, "Until Nov 2. Production +10%...", the token count and the
      Pumpkin Terminal theme and icon. (2026-12-10)
- [x] Production rate goes up by 10% while the season runs (Terminal rate before/after). (2026-12-10)
- [x] Intrusion events (DEBUG event) show the seasonal names; catching one logs
      "seasonal loot · +N ghost packets" and the token count in the Market grows. (2026-12-10)
- [x] With enough tokens, buy the theme (equipped at once) and the icon (listed in Settings →
      App icon, usable on the home screen). (2026-12-10)
- [x] Cycle to another season: the previous rewards stay in the regular theme and icon lists;
      the new season shows its own shop. Check Frostbyte and Overheat icons (ring style) in
      Light, Dark and Tinted home-screen modes. (2026-12-10)
- [x] On a save without Operations unlocked, the MARKET chip appears during a season and hides
      again after it. (2026-12-10)
- [x] Kill and relaunch during a debug season: the season follows the date again (none), owned
      rewards and tokens are kept. (2026-12-10)

## UI rebrand (premium terminal)

Direction: `PRODUCT.md` and `.impeccable/surfaces/src-ui-main-tscn.md`. Checked on Windows with
screenshots; the owner checked every item on the iPhone (2026-12-10, debug build `378b18a2`).

- [x] Overall: surfaces read as layers (sunken console, raised cards); you like it better than the
      old bordered boxes. Try Phosphor, Amber, Paper and High Contrast.
- [x] Top bar: hashes big and left-aligned, rate under it, CR / ZD (and KF after the first
      Singularity) as segments; tapping the segments opens the Black Market, elsewhere toggles
      details.
- [x] Tab bar: only the current tab is highlighted, also after OPEN BLACK MARKET and the top bar
      shortcut. Rigs: only one of x1 / x10 / x100 / MAX is lit.
- [x] Terminal: quick buy is the filled button; OVERCLOCK fills only when ready; purchases show
      in the log with a "$" prompt.
- [x] Rigs: the best-value rig has the BEST tag, an outline and the filled buy button.
- [x] Exploits: the prestige preview is a table with readable numbers (no 16-digit values).
- [x] MORE: a menu (Stats, Badges with count, Black Market with credits, Settings, Diagnostics);
      "‹ MORE" and tapping the MORE tab again go back to it.
- [x] Settings: name on the left, value on the right; ON values in the accent color; - / + dim at
      the limits.
- [x] Black Market: dark swatches visible (outlined); IN USE outlined; TRY is a ghost button.
- [x] Text size L and XL: nothing clipped in the new rows (top bar segments, rig rows, menu).

## Full checklist (from the brief, section 14)

- [x] Install from the CI IPA via Sideloadly; app launches; correct icon and name; portrait lock. (2026-12-09)
- [x] Safe areas correct (Dynamic Island, home indicator); nothing is clipped. (2026-12-09)
- [x] Touch: tap, hold-to-auto-tap, long-press, scrolling lists, pan/zoom of the Exploit Tree.
      (2026-12-10)
- [x] Audio: sounds play; silent switch and other-audio behavior acceptable; volume rows work.
      (2026-12-10)
- [x] Haptics: feel right, off switch works. (2026-12-10)
- [x] Kill the app mid-session → relaunch → progress intact (within the autosave window). (2026-12-09)
- [x] Background for 5 min / 1 h / overnight → Welcome Back screen correct; operations completed.
      (2026-12-10)
- [x] Change the device clock backwards/forwards → no crash, no negative gain. (2026-12-09)
- [x] Export save → import works (paste and file). (2026-12-09)
- [ ] 7-day expiry: backup reminder appears; re-sign and install over the old one keeps data.
- [x] Performance: smooth 60 FPS with default effects; battery/thermal sane after 15 min; Battery
      Saver works. (2026-12-10)
- [x] Languages: EN/IT complete, no clipped or missing strings; number formats correct. (2026-12-09)
- [x] Accessibility: Reduce Motion, High Contrast, text size. (2026-12-10)
- [x] Diagnostics screen copies useful info. (2026-12-09)
