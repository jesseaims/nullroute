# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

One owner-player (the developer) and anyone who sideloads the open-source build: an iPhone player
in short sessions (30 s to 3 min, one hand, portrait) who also leaves the game for hours and comes
back. The job: tap, buy, unlock the next system, and feel the numbers grow.

## Product Purpose

NULLROUTE is a hacker-themed idle/incremental game. You are a process that woke up on a forgotten
server and grows from a burner laptop to orbital compute. Success: every purchase and milestone
feels good, short sessions are rewarding, and returning after hours is rewarding too.

## Positioning

A personal, zero-hostility idle game: no ads, no purchases, no network, no tracking, no timers
that nag. Its tone is dry, witty terminal-noir; story beats are console log lines, never
cutscenes.

## Operating Context

Godot 4 app, portrait only, built as an unsigned IPA by CI and sideloaded. One-handed play: the
main action (EXECUTE) and the tab bar sit in the thumb zone. Sessions are interrupted often (the
app goes to the background, offline progress is computed on return).

## Capabilities and Constraints

- Six tabs unlocked progressively: TERMINAL, RIGS, UPGRADES, OPS, EXPLOITS, MORE (Stats, Badges,
  Black Market, Settings, Diagnostics).
- Every color comes from a palette: themes (Phosphor default, Amber CRT, Ice Blue, Magenta
  Synthwave, Paper, four seasonal ones) are Black Market content and must keep working as palette
  swaps of one UI. High Contrast mode overrides them.
- English and Italian; every string through translations, so layouts must fit both.
- Settings: text size S/M/L, Reduce Motion, High Contrast, Battery Saver, each CRT effect
  switchable.

## Brand Commitments

Confirmed by the owner (2026-12-10) to survive the UI rebrand:
- the name NULLROUTE and the hacker fiction;
- monospace type everywhere (JetBrains Mono, OFL, bundled);
- the CRT effects (curvature, scanlines, rain, glitch, flicker), each with an off switch;
- the ASCII rig glyphs;
- the purchasable terminal themes (palette swaps).

## Evidence on Hand

All content is fictional and authored in `data/*.json` and `i18n/strings.csv`. No real brands,
exploits or IPs. No testimonials, store listing or press exist; none may be invented.

## Product Principles

1. Satisfying numbers: readable, juicy, every gain visible.
2. Respect the player's time: rewarding in 30 seconds and after 8 hours away.
3. Depth without clutter: systems appear as they unlock; the first screen is almost empty.
4. Zero hostility: no dark patterns.
5. Premium terminal: crisp, deliberate, tasteful effects with an off switch for each.

## Accessibility & Inclusion

Body text meets WCAG AA in every theme, High Contrast meets AAA; state is never conveyed by color
alone; touch targets at least 44 pt; Reduce Motion honored.
