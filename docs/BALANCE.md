# Balance

## Pacing targets

Defined in `data/balance.json` → `pacing` (from brief table 4.12), with a +/-25% tolerance:

| Milestone | Strategy | Target |
|---|---|---|
| First rig | active | under 20 s |
| 3 rigs owned | active | under 2 min (amended: an upper bound) |
| Tier 3 rig bought | active | ~5 min |
| Tier 5 rig bought | active | ~15 min |
| Tier 6 rig bought | active | ~30 min |
| First prestige available (run hashes >= `prestige.base`) | active | 60-90 min |
| First prestige available | idle_checker | 1-3 days |
| Second run to the same point | active (`--prestige`) | ~50% of the first |

## Running the simulator

```powershell
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=active --hours=1.5
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=idle_checker --hours=96
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=active --hours=2 --assert --out=build/balance.md
```

Options: `--strategy` (`active`, `greedy_payback`, `idle_checker`), `--hours`, `--tap-rate`
(active, default 5 taps/s), `--check-every-h` (idle, default 6), `--out` (write the Markdown
report), `--prestige` (active: play a full prestige cycle, see below), `--assert` (exit 1 when
a target of that strategy is missed).

Strategies run on the pure core with a virtual clock (1 s steps, no real waiting):

- **greedy_payback**: never taps; picks the candidate (next rig or available upgrade) with the
  lowest `time to afford + cost / income gain`, re-evaluated every 5 s or after each purchase.
- **active**: the same, plus tapping at `--tap-rate` and activating overclock whenever ready.
- **active --prestige**: plays the first run until a reset grants `pacing.prestige_at_zd` (20)
  Zero-Days, resets, installs exploits by best production gain per Zero-Day (net of the unspent
  bonus they remove), then times the second run to the first-prestige threshold.
- Badges unlock during simulation as in the game (+1% each); intrusion events are not simulated
  (a conservative choice: real active players get extra lump sums and frenzies).
- **idle_checker**: 60 s sessions every `--check-every-h` hours (buys greedily, no taps); time
  away earns `rate * min(away, offline.cap_hours) * offline.efficiency`.

## Reading the report

- **Pacing targets**: actual time vs target with a verdict (`ok`, `too early`, `too late`).
- **Rig tiers**: first purchase time of each tier.
- **Checkpoints**: run hashes and rate every 10 minutes (every session for idle).
- **Purchases**: the order the policy bought things in.

## Tuning workflow

1. Run the active and idle reports.
2. Change constants: rig `base_cost` / `base_prod` / `growth` in `data/generators.json`, upgrade
   costs and factors in `data/upgrades.json` (regenerate per-rig ones with
   `tools/gen_upgrades.gd`), global constants in `data/balance.json`.
3. Re-run until every target is `ok`, then commit data and report numbers together.

## Final pass (Phase 7, release 0.1.0)

No content constant changed since Phase 4, and every target still passes:

| Run | Result |
|---|---|
| active, 5 taps/s, `--prestige` | first rig 0:03, 3 rigs 0:17, tier 3 4:55, tier 5 17:29, tier 6 25:03, first prestige 58:40, second run 28:12 (ratio 0.48) |
| active, 2 taps/s | tier 6 29:04, first prestige 1:02:46 |
| active, 8 taps/s | tier 6 23:36, first prestige 56:25 |
| idle_checker, every 3 / 6 / 8 / 12 h | first prestige at 1d 00h / 1d 18h / 2d 08h / 3d 12h |

The targets hold for slow and fast tappers. An idle player who opens the app only twice a day is
just inside the +25% tolerance of the 1-3 day target. `greedy_payback` never taps, so from a
fresh save (0 hashes) it never buys anything: it is useful only to compare purchase orders from
a seeded state, and has no pacing targets.

## Phase 5 note

The simulator does not run Operations or the Black Market. Operations cost a fixed number of
seconds of production and pay Credits, which buy only cosmetics, two extra slots, a smaller
overclock cooldown and Time Capsules (one hour of idle production each). None of them change the
hash pacing targets enough to matter, so the Phase 4 numbers below still stand.

## Current status (Phase 4)

Active, 5 taps/s, with badges: first rig 0:03, 3 rigs 0:17, tier 3 4:55, tier 5 17:29, tier 6
25:03, first prestige 58:40. Prestiging at 20 Zero-Days (about 1:12 into the first run) and
installing bf_01, bf_02, bf_04, bf_06, bf_03, bf_05, the second run reaches the same point in
28:12 (ratio 0.48, target 0.5). No content constant changed. The runners use
`--strategy=active --hours=3 --prestige --assert`.

## Phase 3 status

Active, 5 taps/s: first rig 0:03, 3 rigs 0:17, tier 3 4:58, tier 5 18:31, tier 6 26:32, first
prestige 1:04:10. Idle (every 6 h): first prestige at 1d 18h. Every target passes; the only change
from the Phase 1 values is the Rack Server base cost (1.4e3 → 2.6e3). The test runners (and so CI)
run both strategies with `--assert`.
