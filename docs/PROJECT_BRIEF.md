# NULLROUTE — Project brief for Claude Code

> Working title: **NULLROUTE** (a placeholder codename, easy to rename later).
> A hacker-themed idle/incremental game for iPhone, built with **Godot 4 + GDScript**, developed entirely on **Windows** (no Mac), in a **public GitHub repo**, with a **zero-cost toolchain**.

You are my pair-programmer for this whole project. Read this entire brief before writing any code. It contains every decision already made, so do not re-litigate them. Where something is marked **VERIFY**, check the official documentation of the pinned Godot version before relying on it.

---

## 0. How we work together

1. **Talk to me in Italian. Write all code, comments, commit messages, docs and identifiers in English.** The README gets an Italian translation as well (`README.it.md`).
2. **Ask first, then build.** Before Phase 0, ask me the questions in section 13 in a single message. Do not guess my GitHub username, license, bundle ID or app name.
3. **Work phase by phase** (section 12). At the end of each phase: run all tests, summarize what exists, list what I must verify by hand, and **stop for my review** before starting the next phase. Exception: Phase 1 may start while I verify the Phase 0 iOS build on my phone.
4. **Small, conventional commits** (`feat:`, `fix:`, `test:`, `docs:`, `chore:`, `ci:`). Never force-push, never rewrite history, never commit directly secrets, certificates, Apple IDs or large binaries. Run tests before every commit.
5. **You cannot run the game on an iPhone.** Never claim that something works on-device unless I confirmed it. For anything device-specific, add an item to the manual QA checklist (section 14) instead of asserting it works.
6. **No third-party addons** except one test framework (GdUnit4 or GUT: pick the one with an official release compatible with the pinned Godot version, **VERIFY**). Ask me before adding anything else, and check licenses.
7. **Windows-friendly tooling.** My shell may be PowerShell or Git Bash. Write tooling as Godot headless scripts (`godot --headless -s tools/<name>.gd`) so no extra runtime (Python, Node) is required. If you add helper scripts, provide `.ps1` and `.sh` variants. Use LF line endings in the repo.
8. **Create a concise `CLAUDE.md`** at the repo root early on (project overview, commands to test/lint/run, architecture rules, coding standards, "never do" list) and keep it updated.
9. If a requirement here is ambiguous or contradicts what you find in the docs, **stop and ask** rather than improvising.

---

## 1. Product vision

**Premise.** You are an unnamed process that woke up on a forgotten server. You absorb hardware, crack fictional corporate vaults, and grow from a single burner laptop into a rogue AI core that consumes orbital compute. The tone is dry, witty, terminal-noir. Story beats appear as console log lines, never as cutscenes.

**Pillars.**
1. **Satisfying numbers**: smooth, readable, juicy. Every purchase and milestone must *feel* good (sound, haptics, animation).
2. **Respect the player's time**: short sessions (30 s to 3 min) must feel rewarding; leaving the game for hours must feel rewarding too.
3. **Depth without clutter**: systems unlock progressively; the first screen is almost empty.
4. **Zero hostility**: no ads, no in-app purchases, no network, no tracking, no energy timers, no dark patterns. It is a personal game that happens to be open source.
5. **Premium terminal aesthetic**: phosphor-green CRT look, monospace type, crisp pixel-perfect UI, tasteful effects with an off switch for each.

**Content safety.** Everything is fictional flavor. No real exploit code, no real commands that could harm anything, no real company or brand names, no real IP addresses (use the documentation ranges `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` for fake addresses).

---

## 2. Hard constraints and tech stack (already decided)

| Topic | Decision |
|---|---|
| Engine | **Godot 4.x, latest stable at project start.** Pin the exact version in `.godot-version` (plain text, e.g. `4.x.y`) and use that file as the single source of truth for CI. |
| Language | **GDScript with static typing everywhere** (typed variables, parameters, return types, typed arrays/dictionaries where the pinned version supports them). No C#, no GDExtension, no Rust in v1. |
| Renderer | **Compatibility** (OpenGL-based). 2D only. |
| Target | iPhone 16 (6.1", 1179x2556 px, 60 Hz), iOS 18 or newer. **Portrait only.** Must also degrade gracefully on other iPhone aspect ratios. |
| Dev OS | Windows 10/11. All gameplay is developed and tested on Windows with a portrait window. |
| Build | **GitHub Actions macOS runner** exports the Xcode project and produces an **unsigned `.ipa`**. I sign/install it on my phone with Sideloadly (or SideStore) using a **free Apple ID**. |
| Cost | **Zero.** No paid Apple Developer account, no paid services. The repo is public, so standard GitHub-hosted runners (including macOS) are free. |
| Network | **None.** No HTTP, no analytics, no crash reporter, no remote config. |
| Data | Game content (generators, upgrades, achievements, etc.) lives in **JSON files**, not hard-coded. |
| Big numbers | Custom `BigNum` (mantissa + exponent). Plain floats overflow around 1e308, and idle games exceed that. |
| Localization | English + Italian from day one, all user-facing strings via `tr()`. |
| License | Ask me (section 13). Code license and asset licenses must be documented in `LICENSE`, `CREDITS.md`. |

**Free-Apple-ID realities you must design around** (not fix):
- The signed app **expires after 7 days** and must be re-signed and reinstalled. Reinstalling with the same Apple ID and bundle ID normally keeps the app's data, but this is not guaranteed. Therefore the game needs **robust manual export/import of the save** (section 7) and the save folder must be reachable from the Files app (**VERIFY** the iOS export options `user_data/accessible_from_files_app` and `user_data/accessible_from_itunes_sharing` in the pinned version).
- No paid capabilities: no push notifications, no iCloud, no in-app purchases, no Sign in with Apple. Do not use them. (Local notifications are **out of scope for v1**, see stretch backlog.)
- The bundle ID may be rewritten by the signing tool. Never hard-code logic that depends on the bundle ID.

---

## 3. Repository layout

```
nullroute/
├─ .github/
│  └─ workflows/
│     ├─ ci.yml                  # lint + data validation + tests + balance smoke (ubuntu)
│     └─ ios-unsigned.yml        # export unsigned IPA (macOS), manual dispatch + tags
├─ .godot-version                # pinned engine version
├─ .gitattributes                # * text=auto eol=lf
├─ .editorconfig
├─ .gitignore                    # Godot template (.godot/, exports, etc.)
├─ CLAUDE.md
├─ README.md / README.it.md
├─ LICENSE
├─ CREDITS.md                    # every third-party asset with license
├─ CHANGELOG.md
├─ docs/
│  ├─ DESIGN.md                  # game design: loops, formulas, tables (living doc)
│  ├─ ARCHITECTURE.md
│  ├─ BALANCE.md                 # pacing targets + how to run the simulator
│  ├─ IOS_BUILD.md               # CI pipeline + sideloading on Windows + SideStore option
│  └─ QA_CHECKLIST.md            # manual on-device checklist
├─ project.godot
├─ assets/
│  ├─ fonts/                     # JetBrains Mono (OFL) + license file
│  ├─ audio/                     # generated SFX (+ optional CC0 music), licenses
│  ├─ shaders/                   # crt.gdshader, glitch.gdshader, digital_rain.gdshader, ...
│  ├─ icons/                     # app icon source + generated sizes
│  └─ themes/                    # Godot Theme resources (one per color scheme)
├─ data/                         # JSON content (validated in CI)
│  ├─ generators.json
│  ├─ upgrades.json
│  ├─ achievements.json
│  ├─ exploits.json              # prestige tree
│  ├─ operations.json            # targets (fictional corps) + tiers
│  ├─ black_market.json
│  ├─ events.json
│  ├─ story.json                 # console log lines keyed to milestones
│  └─ balance.json               # global tunables (formulas' constants)
├─ i18n/
│  └─ strings.csv                # keys, en, it  → imported as translations
├─ src/
│  ├─ core/                      # PURE logic: no Node, no UI, no autoload access
│  │  ├─ bignum.gd
│  │  ├─ number_format.gd
│  │  ├─ game_state.gd
│  │  ├─ simulation.gd
│  │  ├─ effects.gd              # effect aggregation pipeline
│  │  ├─ economy.gd              # costs, bulk buy, milestones
│  │  ├─ prestige.gd
│  │  ├─ operations.gd
│  │  ├─ events_director.gd
│  │  ├─ achievements.gd
│  │  ├─ offline.gd
│  │  ├─ content_db.gd           # loads + validates data/*.json
│  │  └─ save/
│  │     ├─ save_codec.gd        # serialize, checksum, export string
│  │     ├─ save_store.gd        # atomic write, rotating backups
│  │     └─ migrations.gd
│  ├─ autoload/                  # thin glue singletons
│  │  ├─ game_service.gd         # owns GameState, runs tick, exposes API to UI
│  │  ├─ events.gd               # signal bus
│  │  ├─ save_manager.gd
│  │  ├─ audio_manager.gd
│  │  ├─ haptics.gd
│  │  ├─ settings.gd
│  │  └─ log.gd
│  ├─ ui/
│  │  ├─ main.tscn / main.gd
│  │  ├─ components/             # reusable: resource_bar, buy_button, tab_bar, toast, modal...
│  │  ├─ screens/                # terminal, rigs, upgrades, operations, exploits, stats, settings, diagnostics
│  │  └─ fx/                     # crt_overlay, floating_text, screen_shake, glitch, rain
│  └─ debug/                     # debug overlay + cheat console (debug builds only)
├─ tools/                        # headless scripts (godot --headless -s ...)
│  ├─ validate_data.gd
│  ├─ balance_sim.gd
│  ├─ gen_sfx.gd
│  ├─ gen_icons.gd
│  └─ run_tests.(ps1|sh)
├─ test/                         # unit + integration tests
└─ export_presets.cfg            # iOS preset with placeholders, NO secrets
```

---

## 4. Game design

### 4.1 Currencies

| Currency | Symbol | Role | Resets on prestige? |
|---|---|---|---|
| **Hashes** | `H` | Main soft currency. Produced by rigs and taps. | Yes |
| **Credits** | `¢` | Mid-game currency from Operations. Spent in the Black Market. | **No** |
| **Zero-Days** | `ZD` | Prestige currency (layer 1). | **No** |
| **Kernel Fragments** | `KF` | Prestige layer 2 (stretch, but reserve data model). | No |

### 4.2 Core loop

1. **Tap** the terminal ("EXECUTE") to produce Hashes manually.
2. Spend Hashes on **Rigs** (generators), which produce Hashes per second.
3. Buy **Upgrades** that multiply production or improve taps.
4. Hit **milestones** (owned counts) that double a rig's output.
5. Use the **Overclock** meter and catch **Intrusion events** for active bursts.
6. Start **Operations** (timed jobs) to earn Credits; spend Credits in the **Black Market**.
7. When ready, **Wipe & Reinstall** (prestige) to gain **Zero-Days**, spend them in the **Exploit Tree**, and restart faster.

### 4.3 Rigs (generators)

Ten tiers. These are **initial values only**; the balance simulator (section 10.3) must tune them to hit the pacing targets in 4.12. Numbers are stored as strings in JSON and parsed to `BigNum`.

| # | id | Name | base_cost | base_prod / s | growth |
|---|---|---|---|---|---|
| 1 | `burner_laptop` | Burner Laptop | 15 | 0.1 | 1.15 |
| 2 | `pi_cluster` | Raspberry Pi Cluster | 120 | 1 | 1.15 |
| 3 | `rack_server` | Rack Server | 1.4e3 | 9 | 1.15 |
| 4 | `gpu_rig` | GPU Mining Rig | 1.6e4 | 70 | 1.15 |
| 5 | `fpga_array` | FPGA Array | 2.0e5 | 560 | 1.15 |
| 6 | `datacenter_pod` | Datacenter Pod | 2.6e6 | 4.5e3 | 1.15 |
| 7 | `quantum_annealer` | Quantum Annealer | 3.5e7 | 3.8e4 | 1.15 |
| 8 | `neural_cracker` | Neural Cracker | 5.0e8 | 3.4e5 | 1.15 |
| 9 | `orbital_swarm` | Orbital Compute Swarm | 7.5e9 | 3.2e6 | 1.15 |
| 10 | `rogue_ai_core` | Rogue AI Core | 1.2e11 | 3.2e7 | 1.15 |

Each rig has an ASCII/pixel glyph, a flavor description (en/it), and an unlock rule: it becomes **visible** (as `???`) when the player has reached 50% of its cost once, and **buyable** when affordable.

**Cost formulas** (cost multipliers from upgrades/exploits apply to the *cost*, never to the player's budget):

```
cost_one(owned)      = base_cost * growth^owned * cost_mult
cost_k(owned, k)     = base_cost * growth^owned * (growth^k - 1) / (growth - 1) * cost_mult
max_affordable(owned, budget) = floor( ln( budget*(growth-1) / (base_cost*growth^owned*cost_mult) + 1 ) / ln(growth) )
```

Buy modes: **x1, x10, x100, MAX**. In MAX mode the button shows the exact count and total price. All math must be done in `BigNum` and unit-tested against a brute-force loop for small cases.

**Milestones** (per rig): at owned counts `[25, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500]` the rig's production is **x2** (cumulative). The Rigs screen shows a progress bar toward the next milestone and what it gives.

### 4.4 Production math (single source of truth)

```
prod_g          = owned_g * base_prod_g * milestone_mult_g * upgrade_mult_g
base_rate       = sum(prod_g)
additive_pool   = 1 + badge_bonus + (unspent_zero_days * zd_unit_bonus) + exploit_additive
multiplicative  = product(global upgrade multipliers)
                * product(exploit global multipliers)
                * product(active temporary buff multipliers)   # overclock, frenzy, ...
rate_per_second = base_rate * additive_pool * multiplicative
```

Constants: `zd_unit_bonus = 0.01` (each unspent Zero-Day gives +1%), each achievement badge gives `+1%` additive (per-badge value in data). All constants live in `data/balance.json`.

**Tap value:**

```
tap = ((1 + sum(tap_add)) * product(tap_mult) + sum(tap_rate_pct) * base_rate) * tap_buff_mult
```

Holding a finger on the EXECUTE button auto-taps at 6 taps/s (cap, configurable). Haptics and sound on each tap, throttled so they never become noise.

### 4.5 Effects system

All upgrades, exploits, black-market items and badges are lists of **effects** processed by one aggregator (`effects.gd`). Effect `type` registry (extendable only via code + tests):

| type | params | meaning |
|---|---|---|
| `gen_mult` | target (rig id), factor | multiply that rig's production |
| `global_mult` | factor | multiply total production |
| `global_add` | amount | add to `additive_pool` |
| `tap_add` | amount | flat tap bonus |
| `tap_mult` | factor | multiply tap |
| `tap_rate_pct` | pct | tap also grants pct of base rate |
| `cost_mult` | target (rig id or `all`), factor | reduce rig costs (factor < 1) |
| `offline_cap_hours` | hours | raise offline cap |
| `offline_efficiency` | add | raise offline efficiency |
| `event_interval_mult` | factor | change intrusion frequency |
| `event_reward_mult` | factor | change intrusion rewards |
| `overclock_power` | add | raise the overclock multiplier |
| `overclock_duration` | seconds | extend overclock |
| `overclock_cooldown_mult` | factor | shorten cooldown |
| `auto_buy` | target (rig id) | enable a "cron job" auto-buyer for that rig |
| `op_slots` | add | extra Operation slot |
| `op_reward_mult` | factor | more Credits from Operations |
| `unlock` | feature id | unlock a feature/tab |

The aggregator **caches** the result and recomputes only when something relevant changes (dirty flag). The per-tick path must not loop over upgrades.

### 4.6 Upgrades

- **Per-rig upgrades** (`gen_mult` x2): tiers unlock when owning `1, 10, 25, 50, 100` of that rig; cost = `base_cost_of_rig * [10, 50, 500, 5000, 50000]`. Generate these programmatically with a tool (`tools/gen_upgrades.gd`) into `data/upgrades.json`, then hand-edit names/flavor. 10 rigs x 5 = 50 upgrades.
- **Tap upgrades** (about 10): keyboard/macro themed (`tap_add`, `tap_mult`, `tap_rate_pct`).
- **Global upgrades** (about 12): "Firmware Overclock I..V" (`global_mult`), "Better Cooling", "Cron Daemon" etc.
- **Synergy upgrades** (about 6): e.g. "+1% to Rack Servers per Burner Laptop owned" (add a `synergy` effect type if needed, with tests).
- Upgrades have `requires` conditions (rig owned counts, lifetime hashes, other upgrades) and are shown as: **available** (affordable/not), **locked** (hidden until teased at 50% of the requirement), **owned** (collapsed).

### 4.7 Overclock (active skill)

- A meter 0-100. Each tap adds `+2`; after 2 s without taps it decays at `-5/s`.
- At 100 the **OVERCLOCK** button pulses. Activating it gives **x3 production for 20 s**, then a **120 s cooldown**. Upgrades modify power/duration/cooldown.
- Temporary buffs only tick while the app is active (they are paused while the app is closed; store remaining time).

### 4.8 Intrusion events (random bursts)

- While the app is in the foreground, an icon ("TRACE DETECTED", "OPEN PORT", "DATA LEAK") appears at a random safe position at a random interval `U(180, 420)` s (first one around 90 s), lasting **12 s**. Tapping it grants one reward chosen by weight:

| Reward | Weight | Effect |
|---|---|---|
| Lump sum | 45% | random 60-300 s worth of current production (min 20 taps) |
| Production frenzy | 30% | x7 production for 30 s |
| Tap frenzy | 15% | x20 tap value for 15 s |
| Free rig | 5% | +1 of a random owned rig (tier 2+) |
| Data cache | 5% | 1-3 Credits (if Operations unlocked, else lump sum) |

- Events must be **fair and not annoying**: they never overlap, never spawn during the boot sequence or while a modal is open, and are fully skippable. Track `events_seen / events_caught` for stats and badges.
- Weights and ranges live in `data/events.json`. The director takes an injected `RandomNumberGenerator` so tests are deterministic.

### 4.9 Operations (timed jobs) and Credits

- Unlock when lifetime hashes reach `1e6`. Slots: starts at 1, up to 4 (via Black Market and exploits).
- An **Operation** targets a fictional corporation (8 targets, invent names; make sure none is a real brand). Each target has 4 duration tiers: **5 min, 30 min, 2 h, 8 h**.
- **Cost** (paid in Hashes at start) is self-scaling: `cost = rate_snapshot * cost_rate_seconds` (e.g. 120 s of current production for the 5-minute tier). **Reward** is Credits (fixed per target/tier, scaled by `op_reward_mult`), plus a small chance of a cosmetic loot drop (theme unlock fragment).
- Operations **keep running while the app is closed** (they use wall-clock time) and are reported in the welcome-back screen. A finished operation waits to be collected (no auto-collect) so the player gets the satisfying tap.

### 4.10 Black Market (Credits)

Items (data-driven): cosmetic **terminal themes** (Amber CRT, Ice Blue, Magenta Synthwave, High-contrast Paper), permanent QoL (extra Operation slot, "Overclock Coolant"), one-use **Time Capsule** (instantly grants 1 hour of production), cosmetic app icon variants (**VERIFY** alternate icons need no paid capability; if not feasible, skip). Prices scale to feel meaningful but never gate core progress.

### 4.11 Prestige: "Wipe & Reinstall" → Zero-Days

- **Available** when the formula below yields at least 1 Zero-Day.

```
zd_gain = floor( (run_hashes / prestige_base) ^ prestige_exponent )
prestige_base = 1e12      # tunable in balance.json
prestige_exponent = 0.5   # tunable
```

- **Preview** before confirming: shows `zd_gain`, new total, and the production multiplier change. Confirm via **press-and-hold (1.5 s)** to avoid accidents.
- **Resets**: Hashes, rigs, normal upgrades, milestone counters, operation progress, temporary buffs, overclock state, event timers.
- **Keeps**: Credits, Zero-Days, Exploit Tree purchases, badges, stats, settings, themes, Black Market purchases.
- **Unspent Zero-Days give +1% production each** (additive pool). Spending them in the Exploit Tree makes them stop counting for that bonus, which is an intentional trade-off the UI must explain.
- **Exploit Tree** (`exploits.json`): about 30 nodes in 3 branches, drawn as a pannable/zoomable graph (Controls + lines, not a heavy node editor):
  - **Brute Force** (production): `global_mult`, `gen_mult`, `cost_mult`, milestone boosts.
  - **Social Engineering** (active play): event frequency/rewards, tap multipliers, overclock power/duration/cooldown.
  - **Persistence** (idle/QoL): offline cap (4 h base → up to 24 h), offline efficiency (50% base → 100%), `auto_buy` cron jobs per rig, extra operation slots, `unlock` for bulk-buy MAX default.
- Provide at least these 12 sample nodes, then expand to about 30 with consistent cost scaling (`1, 2, 3, 5, 8, 13...` Zero-Days): `bf_01` x1.10 global; `bf_02` Burner Laptop x3; `bf_03` all rigs -5% cost; `se_01` events 15% more frequent; `se_02` tap +5% of rate; `se_03` overclock x3→x4; `ps_01` offline cap 4→8 h; `ps_02` offline efficiency 50%→75%; `ps_03` cron job on tier 1-3 rigs; `ps_04` +1 operation slot; `ps_05` offline cap →12 h; `ps_06` offline efficiency →100%.
- **Layer 2 (stretch)**: "Singularity" resets Zero-Days and the tree, awards Kernel Fragments. Design `GameState` with a list of prestige layers so adding layer 2 requires no save-format break.

### 4.12 Pacing targets (active player, first run)

The balance simulator must tune numbers so these hold within +/-25%:

| Milestone | Target time |
|---|---|
| First tap → first rig | under 20 s |
| 3 rigs owned | about 2 min |
| Tier 3 unlocked | about 5 min |
| Tier 4-5 | about 15 min |
| Tier 6 | about 30 min |
| First prestige available | 60-90 min |
| Second run reaching the same point | about 50% of the first |
| First prestige for a **mostly-idle** player (opening the app a few times per day) | 1-3 days |

### 4.13 Achievements ("Badges")

About 60, data-driven, with progress bars and a small additive production bonus each (+1%). Categories: rig counts (1, 10, 25, 50, 100, 250, 500 per rig), lifetime hashes (1e3 ... 1e33), taps, events caught, operations completed, prestige count, play time, offline hours, plus about 8 **secret** badges (examples: "Touch Grass": return after 24 h away; "Sleepless": open the app at 4 AM local time; "Panic Button": prestige within 2 minutes of becoming available). A toast announces unlocks; never interrupt the tap flow with a modal.

### 4.14 Onboarding and progressive disclosure

- First launch: a ~20 s **boot sequence** (typewriter console lines), then only the Terminal tab exists.
- Tabs appear progressively: **Rigs** after the first 15 hashes; **Upgrades** after the first rig; **Operations** at lifetime `1e6`; **Exploits** when the first prestige becomes available; **Stats/Badges** after the first badge. Each unlock plays a short effect and a console log line.
- Contextual one-line hints (dismissable, shown once): "Hold to auto-tap", "Overclock ready", "Long-press an upgrade for details".

### 4.15 Story beats

About 40 console log lines in `data/story.json` triggered by milestones (first rig, first 1e3 hashes, tier unlocks, first event, first operation, first prestige, etc.). Short, funny, atmospheric, in en and it. Console shows the last 50 lines, scrolling, typewriter effect (skippable by tap, disabled by Reduce Motion).

---

## 5. Data schemas (JSON)

Numbers that can exceed float range are **strings** parsed to `BigNum` (`"1.2e11"`). Every user-facing text is a **translation key**, never a literal. `tools/validate_data.gd` must enforce: unique IDs, all references resolve, all keys exist in `strings.csv` for both languages, numeric sanity (costs positive, growth > 1, factors > 0), no orphan upgrades, monotonically increasing rig costs/production. CI fails on any violation.

```json
// data/generators.json (entry)
{
  "id": "burner_laptop",
  "tier": 1,
  "name_key": "GEN_BURNER_LAPTOP_NAME",
  "desc_key": "GEN_BURNER_LAPTOP_DESC",
  "base_cost": "15",
  "base_prod": "0.1",
  "growth": 1.15,
  "glyph": "laptop",
  "milestones": [25, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500]
}
```

```json
// data/upgrades.json (entry)
{
  "id": "burner_laptop_t1",
  "name_key": "UPG_BURNER_LAPTOP_T1_NAME",
  "desc_key": "UPG_BURNER_LAPTOP_T1_DESC",
  "cost": { "currency": "hashes", "amount": "150" },
  "requires": [{ "type": "gen_owned", "id": "burner_laptop", "min": 1 }],
  "effects": [{ "type": "gen_mult", "target": "burner_laptop", "factor": 2 }]
}
```

```json
// data/achievements.json (entry)
{
  "id": "rigs_10_burner",
  "name_key": "ACH_RIGS_10_BURNER_NAME",
  "desc_key": "ACH_RIGS_10_BURNER_DESC",
  "condition": { "type": "gen_owned", "id": "burner_laptop", "min": 10 },
  "secret": false,
  "bonus_pct": 1
}
```

```json
// data/exploits.json (entry)
{
  "id": "bf_01",
  "branch": "brute_force",
  "pos": [0, 0],
  "cost": 1,
  "requires": [],
  "name_key": "EXP_BF_01_NAME",
  "desc_key": "EXP_BF_01_DESC",
  "effects": [{ "type": "global_mult", "factor": 1.10 }]
}
```

```json
// data/operations.json (entry)
{
  "id": "helix_biolabs",
  "name_key": "OPS_HELIX_BIOLABS_NAME",
  "unlock_lifetime_hashes": "1e6",
  "tiers": [
    { "duration_s": 300,   "cost_rate_seconds": 120, "reward_credits": 5 },
    { "duration_s": 1800,  "cost_rate_seconds": 600, "reward_credits": 30 },
    { "duration_s": 7200,  "cost_rate_seconds": 2400, "reward_credits": 140 },
    { "duration_s": 28800, "cost_rate_seconds": 9000, "reward_credits": 600 }
  ]
}
```

Condition types to support in `requires`/`condition`: `gen_owned`, `lifetime_hashes`, `upgrade_owned`, `exploit_owned`, `taps_total`, `events_caught`, `operations_done`, `prestiges`, `playtime_s`, `offline_hours_max`, `custom` (named code predicate, for secret badges). Keep the evaluator in one place with tests.

---

## 6. Architecture and code standards

### 6.1 Layering (strict)

```
data/*.json ──► ContentDB (validated, immutable at runtime)
                    │
src/core/ (PURE)    ▼
  GameState (data) ◄─ Simulation (functions that mutate GameState) ◄─ Effects/Economy/Prestige/...
                    │
src/autoload/       ▼
  GameService: owns GameState, runs the tick, exposes commands (buy, tap, prestige...) → emits signals via Events
                    │
src/ui/             ▼
  Screens only render state and call GameService commands. No game math in UI scripts.
```

- `src/core/` never references `Node`, `SceneTree`, autoloads, `Input`, `OS` or `DisplayServer`. Time and randomness are **injected** (clock callable, `RandomNumberGenerator`). This is what makes the logic unit-testable and the balance simulator possible.
- UI communicates **down via GameService method calls** and **up via signals on the `Events` bus**. No `get_node("../../...")` paths: use `%UniqueName`, exported node references, and signals.
- Each scene has one script that matches its filename; scenes stay small and composed.
- Hidden tabs must disable processing (`process_mode = PROCESS_MODE_DISABLED` when not visible) to save battery.

### 6.2 Game loop

- The simulation advances in **fixed logical steps of 0.1 s** driven by `_process(delta)` with an accumulator and a maximum catch-up of 1 s per frame (anything longer is handled by the offline path).
- Production is applied **analytically**: `hashes += rate * dt`. Do not iterate over rigs each tick; use the **cached `rate`** recomputed when state changes.
- UI numbers refresh at a throttled **10 Hz**, with a smooth displayed-value tween (display value follows the real value; never the other way around).
- Use **object pooling** for floating "+N" texts and particles. No per-frame allocations in hot paths (no new arrays/dictionaries/strings every frame).

### 6.3 BigNum

`BigNum` (RefCounted) with normalized mantissa in `[1, 10)` and integer exponent. Required API: constructors (`from_float`, `from_string`, `from_parts`), `add`, `sub` (saturating at zero for currencies), `mul`, `div`, `pow_float`, `cmp`/`lt`/`le`/`gt`/`ge`/`eq`, `log10`, `floor`, `is_zero`, `to_float` (clamped), serialization `to_dict`/`from_dict`. Add a **fast path** when exponents are small. Tests: edge cases (zero, tiny, huge, subtraction cancellation, mixed exponents), property-style comparison against floats in the safe range.

### 6.4 Number formatting

`number_format.gd`: three modes selectable in Settings: **Short** (`1.23K, 4.56M, 7.89B, T, Qa, Qi, Sx, Sp, Oc, No, Dc`, then switch to scientific), **Scientific** (`1.23e45`), **Engineering** (`123.4e42`). Always 3 significant digits; never show `1000K`; handle rounding carry (`999.9K → 1.00M`). Rates show `/s`. Unit-tested thoroughly. Locale decimal separator follows language (comma for Italian, point for English).

### 6.5 GDScript standards

- Static typing everywhere; `class_name` for reusable classes; typed signals; `##` doc comments on public APIs.
- `snake_case` for files/functions/variables, `PascalCase` for classes, `UPPER_SNAKE` for constants and enum members.
- No magic numbers: tunables go to `data/balance.json` or named constants.
- No `await get_tree().create_timer(...)` for **game logic** (UI animation is fine). Game time is the simulation's.
- Never compare floats with `==`; use `BigNum` comparisons or tolerances.
- Lint and format with **gdtoolkit** (`gdlint`, `gdformat --check`) **only if** you can run it without adding a heavy dependency for me; otherwise implement a minimal style check in CI and tell me. Ask me before choosing (it requires Python in CI only, which is fine on GitHub runners).
- Each public function in `core/` has unit tests.

---

## 7. Save system, offline progress, backups

### 7.1 Save format

JSON, versioned, human-diffable:

```json
{
  "schema_version": 1,
  "app_version": "0.1.0",
  "saved_at_unix": 1765300000,
  "playtime_s": 5231.4,
  "state": {
    "currencies": { "hashes": ["m","e"], "credits": 0, "zero_days": 0, "kernel_fragments": 0 },
    "run": { "hashes_total": ["m","e"], "taps": 0, "started_at_unix": 1765290000 },
    "generators": { "burner_laptop": { "owned": 12 } },
    "upgrades": ["burner_laptop_t1"],
    "exploits": [],
    "achievements": { "unlocked": ["rigs_10_burner"], "progress": {} },
    "operations": { "slots": [ { "target": "helix_biolabs", "tier": 0, "ends_at_unix": 1765300300, "collected": false } ] },
    "buffs": [ { "id": "overclock", "remaining_s": 12.0, "factor": 3.0 } ],
    "overclock": { "meter": 40.0, "cooldown_remaining_s": 0.0 },
    "events": { "seen": 3, "caught": 2, "next_in_s": 211.0 },
    "stats": { "lifetime_hashes": ["m","e"], "prestiges": 0 },
    "flags": { "tutorial_done": true, "tabs_unlocked": ["terminal","rigs","upgrades"] },
    "black_market": { "themes": ["default"], "items": [] },
    "prestige_layers": [ { "id": "zero_day", "count": 0 } ]
  },
  "checksum": "sha256-of-canonical-state-json"
}
```

(The `"m","e"` placeholders mean `BigNum.to_dict()` output.)

### 7.2 Reliability

- **Atomic writes**: write to `save.tmp`, verify by reading back and re-parsing, then rename over `save.json`. Keep **3 rotating backups** (`save.bak1..3`). On load failure (parse error or checksum mismatch), try backups in order; if everything fails, **never silently delete anything**: show a clear modal with options (retry, import from string, start fresh after explicit confirmation).
- **Autosave** every 10 s while active, plus on: app paused/background, tab change, prestige, purchase of expensive items, and quit. Use the lifecycle notifications `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_RESUMED`, `NOTIFICATION_APPLICATION_FOCUS_IN/OUT` (**VERIFY** names/behavior on iOS in the pinned version). iOS can kill the app while in background; assume any pause may be the last moment alive.
- **Migrations**: `migrations.gd` holds a chain `migrate_vN_to_vN+1`; every schema change must add a migration plus a test with a fixture of the old format (`test/fixtures/save_v1.json`, ...). Unknown **newer** schema versions must refuse to load with a clear message (never downgrade-corrupt).
- Checksums detect corruption and accidental edits; they are **not** anti-cheat (single-player game, cheating is allowed).

### 7.3 Manual backup (critical because of the 7-day sideload expiry)

- **Export**: Settings → "Export save" produces a string `NR1:<base64(gzip(json))>:<crc>` copied to the clipboard (`DisplayServer.clipboard_set`) and also written to a file in the Files-visible user folder (**VERIFY** accessibility options). Show a size and a "copied" toast.
- **Import**: paste from clipboard or pick the file; validate checksum and schema; show a **preview** (lifetime hashes, prestiges, playtime, saved-at date) and ask for confirmation; **auto-backup the current save before overwriting**.
- **Reminder**: if the last export is older than 5 days, show a gentle one-time banner on app start ("Your sideloaded app expires soon, back up your save"), dismissable and snoozable. This is specific to the free-Apple-ID distribution and must be easy to remove later (feature flag in `balance.json`).

### 7.4 Offline progress

```
elapsed   = clamp(now - saved_at_unix, 0, 7 days)       # negative → 0 (clock moved backwards)
effective = min(elapsed, offline_cap_hours * 3600)       # base cap 4 h
gain      = rate_per_second * effective * offline_efficiency   # base 50%
```

- Offline gain uses the **closed form** with the production rate at the time of saving (no stepwise simulation in v1). `auto_buy` cron jobs do **not** act offline in v1 (document this limitation in `DESIGN.md`). *(Phase 8: with Cron jobs owned the offline gain is simulated in steps and the jobs keep buying; see the decision log, 2026-12-10.)*
- **Operations** complete based on wall-clock regardless of the cap. **Temporary buffs and overclock are paused** while closed (their remaining time is preserved).
- On return, show a **Welcome Back** screen: time away, hashes gained (with the cap/efficiency explained), operations finished, buffs paused. One tap to dismiss. Add a short count-up animation (skippable).
- Pure function in `core/offline.gd` plus tests (cap, efficiency, negative delta, huge delta, operations finishing mid-absence).

---

## 8. UI/UX spec

### 8.1 Layout and safe areas

- Base viewport **1179x2556** (iPhone 16 native), stretch mode `canvas_items`, aspect `expand`. All screens use `Container`-based layouts (no absolute pixel positions) so other aspect ratios work.
- Respect the **safe area** (Dynamic Island, home indicator) using `DisplayServer.get_display_safe_area()` (**VERIFY**) wrapped in a `SafeAreaContainer`. Hide the status bar and set the home indicator to auto-hide if supported (**VERIFY** iOS export options).
- Touch targets at least 44 pt (about 132 px at 3x); generous spacing; no accidental double actions (debounce).
- Portrait only; lock orientation in project settings and in the iOS export preset.

### 8.2 Navigation

Bottom tab bar (custom component) with up to 6 tabs: **TERMINAL, RIGS, UPGRADES, OPS, EXPLOITS, MORE** (MORE = Stats & Badges, Black Market, Settings, Diagnostics). Tabs appear progressively (4.14). A persistent **top bar** shows Hashes (big), rate per second, and secondary currencies when unlocked. Tapping the top bar toggles detailed stats.

### 8.3 Screens

- **Terminal**: scrolling console log (last 50 lines), a big **EXECUTE** tap area (hold = auto-tap), the Overclock meter and button, a thin "next goal" line (e.g., "Next: Rack Server in 00:42"), a quick-buy strip showing the best affordable purchase, and the intrusion event overlay.
- **Rigs**: list of 10 rows (glyph, name, owned, production, next-milestone bar, buy button with current mode price). Buy-mode toggle (x1/x10/x100/MAX) pinned at top. Highlight the **best payback** rig (lowest `cost / delta_rate`) subtly. Locked rows show `???`.
- **Upgrades**: filter chips (Available / All / Owned). Compact cards; long-press opens details (effect, cost, requirement). Sorted by cost. A badge on the tab shows the count of affordable new upgrades.
- **Ops**: slot cards with target, tier selector, cost, ETA, progress bar, and Collect button. Finished operations pulse.
- **Exploits**: pannable/zoomable tree; node states (locked/available/owned); unspent ZD counter with the "+X% while unspent" explanation; Prestige button with preview and hold-to-confirm.
- **Stats & Badges**: lifetime stats, run stats, badges grid with progress bars, secret badges as `???`.
- **Black Market**: items, prices in Credits, themes preview before purchase.
- **Settings**: language (EN/IT/Auto), number format, audio (master/SFX/music sliders + mute), haptics (off/low/normal), CRT intensity (0-100%) and individual effect toggles (scanlines, curvature, chromatic aberration, flicker, glitch, rain), **Reduce Motion**, **High Contrast**, **Battery Saver** (caps FPS to 30, disables animated shaders, enables low-processor mode), text size (S/M/L), export/import save, reset save (double confirmation, hold-to-confirm), version/build info, credits, link to the repo.
- **Diagnostics** (also in release): FPS, frame time, memory, tick time, last 200 log lines, device/OS info, save size, last save/backup times, and a **Copy diagnostics** button. This is how I report bugs from the phone without Xcode.

### 8.4 Visual identity

- Palette (default theme "Phosphor"): background `#050A06`, panel `#0A140D`, border `#14301C`, text `#B8F5C8`, dim text `#4A6B55`, accent `#39FF6A`, warning/amber `#FFB000`, danger `#FF3B5C`, info `#4FC3F7`.
- Font: **JetBrains Mono** (OFL), include the license in `assets/fonts/` and `CREDITS.md`. Optionally VT323 for headings (OFL). All text rendered crisp; use a single `Theme` resource per color scheme with StyleBoxes (no per-node overrides scattered around).
- Glyphs for rigs: pixel-art/ASCII drawn procedurally or as small original sprites made by you in code (no copyrighted art). Keep the style consistent (2-color phosphor).
- Themes unlockable via Black Market reuse the same Theme structure with different palettes.
- Contrast: all themes must meet WCAG AA for body text; **High Contrast** mode must meet AAA. Never rely on color alone to convey state (use icons/labels too).

### 8.5 Localization

`i18n/strings.csv` (`key,en,it`), imported as translations. All strings through `tr()`; plural and number-aware phrases handled explicitly. Auto-detect language from `OS.get_locale_language()` on first launch; override in Settings. Add a `tools/validate_data.gd` check that every key has both languages and no unused keys remain.

---

## 9. Effects, audio, haptics, performance

### 9.1 Visual effects (all optional, all with intensity controls)

- **CRT overlay**: a full-screen `ColorRect` with a canvas-item shader reading the screen texture (`hint_screen_texture`; **VERIFY** it works in the Compatibility renderer): scanlines, subtle barrel curvature (toggle), vignette, chromatic aberration, slow flicker, light noise. Intensity slider 0-100%; at 0% the overlay node is removed from the tree (zero cost).
- **Digital rain**: a cheap shader-based background (no thousands of nodes), very low contrast behind panels. Disabled by Reduce Motion/Battery Saver.
- **Juice**: number count-up tweens; floating "+N" on taps (pooled); subtle screen shake on milestones and purchases of 100+ units (max 6 px, 150 ms, disabled by Reduce Motion); glitch flash on prestige and event spawn; button press feedback (scale + flash); typewriter text.
- **Prestige sequence**: a 3-4 s "wipe" animation (fake `rm -rf` console lines, glitch, fade) that is skippable after the first time.

### 9.2 Audio

- Buses: `Master`, `SFX`, `Music`, `UI`. Volume sliders map perceptually (dB curve), with mute.
- **SFX are synthesized by `tools/gen_sfx.gd`** (square/noise blips, clicks, success arpeggios, error buzz, boot sounds) and the resulting WAV files committed. This avoids any third-party license issue. Optional ambient music: only CC0/own-made, documented in `CREDITS.md`.
- Pool `AudioStreamPlayer`s; throttle high-frequency sounds (tap: max 12/s) and add slight pitch variation.
- Respect the iOS silent switch and other audio apps (**VERIFY** `audio/general/ios/session_category` or the equivalent setting in the pinned version).

### 9.3 Haptics

A `Haptics` autoload wraps `Input.vibrate_handheld` (**VERIFY** iOS behavior and any amplitude/duration parameters in the pinned version). Presets: `tick` (tap), `success` (purchase), `heavy` (milestone/prestige), `warning`. Respect Settings (off/low/normal) and throttle. It must degrade silently where unsupported.

### 9.4 Performance and battery budget (iPhone 16, 60 Hz)

- Steady 60 FPS during normal play with all effects at default; script time under 2 ms per frame average; memory under about 150 MB; cold start under about 2 s to interactive; save file under 50 KB.
- Cap `Engine.max_fps` at 60 (30 in Battery Saver). Use low-processor mode when nothing animates (**VERIFY** `application/run/low_processor_mode`). Pause simulation rendering work (not the simulation itself) when the app is not visible.
- Export preset uses Compatibility renderer settings suitable for mobile; keep texture sizes small; no unnecessary 3D/physics modules in the export features (**VERIFY** the option to strip unused engine modules is not required for v1; do not attempt custom engine builds).

---

## 10. Tooling, tests, balance, CI

### 10.1 Tests

Cover at minimum:
- `BigNum` (ops, comparison, normalization, serialization, extreme values).
- `NumberFormat` (all modes, rounding carry, boundaries, locale).
- Economy: single and bulk cost formulas vs brute force; `max_affordable`; cost multipliers; milestones.
- Effects aggregation: each effect type; stacking order; cache invalidation.
- Production and tap math (golden values worked out by hand in the test).
- Upgrades/requirements/achievement conditions evaluator.
- Prestige: gain formula monotonicity; reset vs keep sets; unspent-ZD bonus; exploit purchase rules.
- Operations: start/complete/collect; offline completion; slot limits.
- Events director with seeded RNG (distribution sanity, no overlap, timing).
- Offline: cap, efficiency, negative delta, giant delta, buff pause behavior.
- Save codec: round-trip, checksum failure, atomic write recovery from a half-written file, backup fallback, migration from every fixture version, export/import string round-trip, "newer schema" refusal.
- Content validation: the real `data/*.json` files pass `validate_data.gd`.
- UI smoke: every scene instantiates headless without errors or warnings.

### 10.2 Debug tools (debug builds only: guard with `OS.is_debug_build()` and strip from release)

- Debug overlay: FPS, tick time, rate, state counters.
- Cheat console (hidden gesture or settings toggle in debug): add resources, **time warp** (skip N minutes/hours through the real offline path), unlock all tabs, trigger event/operation completion, force prestige availability, load fixture saves.

### 10.3 Balance simulator (`tools/balance_sim.gd`, headless)

Simulates a **policy-driven player** on the pure core, with a virtual clock (no real waiting): strategies `greedy_payback` (always buys the best `cost/delta_rate`), `idle_checker` (acts only at configured intervals, e.g., 4 times per day), and `active` (taps at a configurable rate). Outputs a CSV/Markdown report: time to each rig tier, time to each pacing milestone (table 4.12), time to first/second prestige, hashes at checkpoints, upgrade purchase order. A `--assert` mode **fails CI** if any pacing milestone drifts beyond the +/-25% tolerance. Document tuning workflow in `docs/BALANCE.md` (what constants to change, how to read the report). **Use the simulator to tune the initial numbers in section 4 before finishing Phase 3.**

### 10.4 CI (`.github/workflows/ci.yml`, runs on every push and PR, ubuntu)

1. Checkout; read `.godot-version`; install that Godot (official release, verify checksum) and export templates not needed here.
2. Import project headless (`--import`) to generate resources.
3. Lint/format check (if adopted).
4. `validate_data.gd`.
5. Run the full test suite headless; fail on any error or warning.
6. `balance_sim.gd --assert` (smoke, short horizon).

Security hygiene for a public repo: pin third-party actions **by full commit SHA**, set `permissions:` to the minimum (`contents: read`; `contents: write` only in the release job), no secrets needed anywhere, no `pull_request_target`.

---

## 11. iOS build pipeline (unsigned IPA) and sideloading

### 11.1 Workflow `ios-unsigned.yml` (macOS runner; `workflow_dispatch` + tags `v*`)

1. Checkout; install the pinned Godot **and its export templates** (official release, verify checksums).
2. Generate the app icon set and launch assets (`tools/gen_icons.gd`; the iOS exporter requires icons, **VERIFY** the exact required set for the pinned version).
3. Export the **Xcode project** with `godot --headless --export-release "iOS" <out>` using a preset with `export_project_only` enabled (**VERIFY** option name). The exporter requires non-empty Team ID and bundle identifier fields: use placeholders (a dummy 10-character team ID and my bundle ID); the signing tool will re-sign anyway.
4. Build with `xcodebuild archive` (generic iOS device destination) with `CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO`, then **package `Payload/<App>.app` into a `.ipa`** (zip). Use a known-good open workflow for Godot unsigned IPAs as a reference (several exist on GitHub); adapt, do not blindly copy, and understand every line.
5. Upload the `.ipa` as a workflow artifact; on tags, attach it to a GitHub Release with the checksum. Inject `app_version` and the short git SHA into the build (shown in Settings).
6. No secrets, no Apple credentials, no signing material anywhere in the repo or workflow.

### 11.2 Documentation (`docs/IOS_BUILD.md`)

Step-by-step for me on Windows: download the artifact; install Sideloadly (and Apple's iTunes/iCloud prerequisites as currently documented by Sideloadly); connect the iPhone; **enable Developer Mode** (Settings → Privacy & Security); sign with a free Apple ID; trust the developer profile; re-sign every 7 days; the 3-app limit; backup-before-refresh warning; the **SideStore** alternative for on-device auto-refresh (mention its VPN-based mechanism and fragility); troubleshooting section. Link to the official docs of each tool instead of copying volatile details, and write "last verified: <date>".

### 11.3 Walking skeleton first

In Phase 0 the game is a **trivial scene** (a tap counter that persists) exported through this entire pipeline, so we discover pipeline problems before building features. I will install it on my iPhone and confirm.

---

## 12. Roadmap (phases, with acceptance criteria)

**Phase 0 — Foundations and walking skeleton**
- Repo scaffold, licenses, `.gitignore`/`.gitattributes`/`.editorconfig`, `CLAUDE.md`, pinned Godot, portrait Compatibility project, "hello" scene with a persistent tap counter.
- `ci.yml` green. `ios-unsigned.yml` green and producing an `.ipa` artifact. `docs/IOS_BUILD.md` written.
- **Done when**: CI is green and I confirm the skeleton installs and runs on my iPhone.

**Phase 1 — Core simulation (no UI)**
- `BigNum`, `NumberFormat`, `GameState`, `Economy`, `Effects`, `Simulation`, `ContentDB` + validator, rigs, taps, upgrades, milestones, overclock logic.
- Full tests for all of it. First version of `balance_sim.gd`.
- **Done when**: tests pass; the simulator runs the first hour of the game and prints the pacing report.

**Phase 2 — Persistence**
- Save codec, atomic store, backups, migrations (with fixtures), autosave, lifecycle hooks, offline calculation, export/import strings.
- **Done when**: round-trip, corruption-recovery, migration and offline tests pass.

**Phase 3 — Core UI and theme**
- Main scene, bottom tabs, top bar, Terminal, Rigs, Upgrades; Phosphor theme; font; safe-area handling; number formatting; i18n infrastructure with en + it; boot sequence; progressive disclosure; toasts.
- **Done when**: the first hour is fully playable on Windows in a portrait window; I can play and review it; the simulator is used to tune the numbers.

**Phase 4 — Meta systems**
- Intrusion events, Overclock UI, achievements/badges, stats, prestige with preview and hold-to-confirm, Exploit Tree UI, Welcome Back screen, Settings (all options), export/import UI, backup reminder, Diagnostics.
- **Done when**: a full prestige cycle works end to end and persists across restarts.

**Phase 5 — Operations, Credits, Black Market, themes**
- Operations (timers, offline completion), Credits, Black Market, 4 extra themes, story beats.
- **Done when**: operations survive app restarts and offline periods in tests and in a manual run.

**Phase 6 — Polish**
- CRT/glitch/rain shaders with intensity controls, juice (count-ups, pooled floaters, shake, glitch), synthesized SFX + optional music, haptics, Reduce Motion, High Contrast, Battery Saver, performance pass against the budget in 9.4, icon and launch assets.
- **Done when**: effects look great at default, every effect can be disabled, and performance budgets are met on Windows profiling (device numbers come from my QA).

**Phase 7 — Release hardening**
- Final balance pass with the simulator, full QA checklist run by me, docs complete (EN + IT README), `CHANGELOG.md`, tag `v0.1.0`, GitHub Release with the unsigned IPA.

**Phase 8 — Stretch backlog (do not start without asking)**
- Prestige layer 2 (Singularity, Kernel Fragments); offline-capable auto-buy simulation; local notifications via a native iOS plugin (**VERIFY** feasibility without paid capabilities and without a Mac); home-screen alternate icons; seasonal events; additional languages; screenshots/video capture mode.

---

## 13. Questions to ask me before Phase 0 (one message, then proceed)

1. My **GitHub username** and the repo name (default `nullroute`).
2. **License** for code (suggest MIT or GPL-3.0; I may prefer GPL-3.0 to match my other projects) and for assets (generated content: CC0 or same as code).
3. Final **app name** and **bundle identifier** (suggest `io.github.<username>.nullroute`).
4. Which **Godot version** is current stable and whether I have it installed (give me install steps for Windows and the `GODOT` environment variable convention you will use in scripts).
5. My **iPhone's iOS version** (to set the minimum deployment target sensibly).
6. Confirm that I have: a free Apple ID dedicated to sideloading (recommended), Sideloadly installed (or I will install it), and Developer Mode available on my phone.
7. Anything in this brief I want changed before you start.

---

## 14. Manual QA checklist (I run it on my iPhone; you maintain `docs/QA_CHECKLIST.md`)

- Install from the CI IPA via Sideloadly; app launches; correct icon and name; portrait lock.
- Safe areas correct (Dynamic Island, home indicator); nothing is clipped on my device.
- Touch: tap, hold-to-auto-tap, long-press, scrolling lists, pan/zoom of the Exploit Tree.
- Audio: sounds play; silent switch and other-audio behavior is acceptable; sliders work.
- Haptics: feel right, off switch works.
- Kill the app from the app switcher mid-session → relaunch → progress is intact (within the autosave window).
- Background the app for 5 min / 1 h / overnight → Welcome Back screen is correct; operations completed.
- Change the device clock backwards/forwards → no crash, no negative gain.
- Export save → reinstall app (same Apple ID) → data present; else import works.
- 7-day expiry handling: backup reminder appears; re-sign and install over the old one keeps data.
- Performance: smooth 60 FPS with default effects; battery/thermal sanity after 15 min; Battery Saver mode works.
- Languages: EN/IT complete, no clipped or missing strings; number formats correct.
- Accessibility: Reduce Motion, High Contrast, text size.
- Diagnostics screen copies useful info.

---

## 15. "Never do" list

- Never add network access, analytics, ads, IAP, or account systems.
- Never commit secrets, signing material, Apple credentials, or large binaries.
- Never put game math in UI scripts; never let `core/` touch the scene tree or autoloads.
- Never hard-code user-facing strings, numbers that belong in data, or the bundle ID.
- Never use real brand names, real IPs, or real exploit techniques in content.
- Never claim on-device behavior is verified when it is not.
- Never skip tests to "go faster"; never leave failing CI.
- Never start a later phase without my review of the previous one (except as allowed in section 0).

Begin by asking the questions in section 13.

---

## Amendments (decisions changed after the brief was written)

| Date | Change | Reason |
|---|---|---|
| 2026-12-09 | The repository is **private**, not public. | The owner wants a personal app icon that must not be published. Consequences: GitHub Actions minutes are metered (2,000/month on GitHub Free, macOS runners count 10x, so about 200 macOS minutes/month) and artifact storage is limited (500 MB). The iOS workflow therefore runs only on manual dispatch and `v*` tags, and artifacts are kept 14 days. All other rules (no secrets, SHA-pinned actions, minimal permissions) still apply. |
| 2026-12-09 | The app icon may come from an owner-supplied image in `assets/icons/source/`. | `tools/gen_icons.gd` converts it to an opaque 1024x1024 icon; without it, the procedural placeholder is used. |
| 2026-12-09 | The project moves to a **new public repository** `jesseaims/nullroute` with a fresh history; the private repository is kept, renamed, as an archive. The app icon is the generated original. | The owner prefers free, unlimited Actions builds. The previous history contained an owner-supplied third-party image, and history is never rewritten, so the public repository starts from a clean import of the Phase 3 tree. This supersedes the two amendments above about privacy and the custom icon (the local icon option remains, git-ignored, for personal builds only). |
| 2026-12-09 | Pacing target "3 rigs owned: about 2 min" (4.12) becomes an upper bound: **3 rigs within 2 min**. | It cannot hold together with "first rig under 20 s" for an active player (rigs 2 and 3 cost only ~17 and ~20 hashes). The early game stays fast; tier 3 is tuned to about 5 min instead. |
| 2026-12-10 | Phase 8 items chosen by the owner, in this order: prestige layer 2, offline cron jobs, local notifications, alternate icons, seasonal events (not: more languages, capture mode). Layer 2 design: a Singularity is available after 300 Zero-Days earned since the last one and grants `floor(3 * sqrt(zd / 300))` Kernel Fragments; it resets Zero-Days and the Exploit Tree; 13 Kernel modules bought with fragments are permanent; unspent fragments give +10% each as a separate multiplier. New pacing targets: first Singularity ~3 h of active play, next cycle ~50%. | The brief only names the layer. The simulator shows the Exploit Tree is complete after about 3 h of active play and progress then flattens, so layer 2 starts there. Details in `docs/DESIGN.md`. |
| 2026-12-10 | Offline cron jobs (Phase 8 item 2): with Cron jobs owned, offline progress is simulated in steps of `offline.cron_step_s` (120 s, at most `offline.cron_max_steps` = 360 steps); each step earns `idle_rate * step * efficiency`, then the jobs buy with the usual 25% rule, one round per `auto_buy.interval_s`. Without Cron jobs the closed form is unchanged. Welcome Back reports the rigs bought. | Section 7.4 left this for later. Steps keep the catch-up under the 250 ms budget measured by `tools/perf_probe.gd` while staying close to what the jobs would buy in play. |
| 2026-12-10 | Local notifications (Phase 8 item 3): feasible without paid capabilities (local notifications need no entitlement) and without a Mac (the macOS runner compiles the native code). Built as our own GDExtension in C/Objective-C against the interface header dumped from the pinned engine, with no third-party dependency; the same extension will serve alternate icons. Notifications chosen by the owner: offline buffer full, operations finished, a comeback reminder after a day; opt-in in Settings. | Godot has no notification API, so native code is required. The owner chose our own module over godot-cpp and over a third-party plugin (bound to Godot 4.6). |
| 2026-12-10 | Alternate icons (Phase 8 item 4): feasible without paid capabilities (`setAlternateIconName` needs no entitlement), through the same native extension. Chosen by the owner: six icons sold as Black Market items (four in the theme colors at 100/120/150/180 Credits, owning the theme not required; Zero-Day after the first prestige, 250; Singularity after the first Singularity, 500), chosen in Settings. The icons are procedural; CI adds them and their Info.plist entries to the exported app bundle. | Supersedes the Phase 5 note that skipped icon variants (no native code then). Adding files to the bundle after `xcodebuild` avoids editing the generated Xcode project; the signing tool signs them with the rest. |
| 2026-12-10 | Seasonal events (Phase 8 item 5), chosen by the owner: four yearly seasons on the local date (Halloween "Ghost in the Shell Script" Oct 24 – Nov 2, "Year-End Freeze" Dec 15 – Jan 6, "Glitch Day" Apr 1–3, "Heatwave" Jul 15 – Aug 15). During a season intrusion events get seasonal names and also give seasonal tokens, and production gets +10%. Tokens buy the season's exclusive terminal theme and app icon in a season shop at the top of the Black Market; rewards are kept forever and a missed one can be bought the next year. | No network: the calendar is local, so changing the device date also changes the season (accepted, as for offline progress). Details in `docs/DESIGN.md`. |
| 2026-12-10 | Alternate icons in Dark and Tinted home-screen modes: chosen by the owner, each icon keeps its own look in Dark mode (the dark variant is the same image) and gets a monochrome variant for Tinted mode. The icons now go into the exported asset catalog as app icon sets (Xcode compiles and declares them) instead of loose files plus hand-written Info.plist entries. | On device, iOS darkened the light Paper icon in Dark mode until it looked like a greyed default icon. Appearance variants exist only in asset catalogs. |
