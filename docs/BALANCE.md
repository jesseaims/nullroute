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
| Second run to the same point | active | ~50% of the first (needs prestige, Phase 4) |

## Running the simulator

```powershell
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=active --hours=1.5
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=idle_checker --hours=96
& $env:GODOT --headless --path . -s res://tools/balance_sim.gd -- --strategy=active --hours=2 --assert --out=build/balance.md
```

Options: `--strategy` (`active`, `greedy_payback`, `idle_checker`), `--hours`, `--tap-rate`
(active, default 5 taps/s), `--check-every-h` (idle, default 6), `--out` (write the Markdown
report), `--assert` (exit 1 when a target of that strategy is missed).

Strategies run on the pure core with a virtual clock (1 s steps, no real waiting):

- **greedy_payback**: never taps; picks the candidate (next rig or available upgrade) with the
  lowest `time to afford + cost / income gain`, re-evaluated every 5 s or after each purchase.
- **active**: the same, plus tapping at `--tap-rate` and activating overclock whenever ready.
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

## Current status (Phase 3)

Active, 5 taps/s: first rig 0:03, 3 rigs 0:17, tier 3 4:58, tier 5 18:31, tier 6 26:32, first
prestige 1:04:10. Idle (every 6 h): first prestige at 1d 18h. Every target passes; the only change
from the Phase 1 values is the Rack Server base cost (1.4e3 → 2.6e3). The test runners (and so CI)
run both strategies with `--assert`.
