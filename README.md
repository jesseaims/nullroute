# NULLROUTE

[![CI](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml/badge.svg)](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml)

*Italiano: [README.it.md](README.it.md)*

A hacker-themed idle/incremental game for iPhone. You are an unnamed process that woke up on a
forgotten server: absorb hardware, crack fictional corporate vaults, and grow from a burner laptop
into a rogue AI core. Terminal-noir, phosphor-green, no ads, no purchases, no network, no tracking.

> **Status:** version 0.2.0 (the Singularity, offline cron jobs, notifications, alternate icons,
> seasonal events and a new interface on top of the first complete release). Everything in the
> game is fictional: names, companies, addresses and "exploits" are invented.

## Features

- Tap EXECUTE, buy 10 tiers of rigs and 78 upgrades; production keeps going while the app is
  closed.
- Wipe & Reinstall prestige for Zero-Days, spent in a 30-node Exploit Tree.
- Operations against fictional targets that run in real time and pay Credits for the Black
  Market (terminal themes, extra slots, Time Capsules).
- 68 badges, intrusion events, overclock, cron jobs that buy rigs for you, story beats.
- Synthesized sound and music, haptics, CRT and code-rain effects, all adjustable; Reduce Motion,
  High Contrast, text size, Battery Saver.
- English and Italian. Local saves with automatic backups, export and import.

## Install on iPhone

NULLROUTE is not on the App Store. Download the `.ipa` from the
[Releases](https://github.com/jesseaims/nullroute/releases) page and sideload it with a free
Apple ID (Sideloadly or SideStore); the app must be re-signed every 7 days. Step-by-step guide:
[docs/IOS_BUILD.md](docs/IOS_BUILD.md).

## Tech

- [Godot](https://godotengine.org) 4 (exact version in `.godot-version`), GDScript with static
  typing, Compatibility renderer, portrait only.
- Developed on Windows. GitHub Actions builds an **unsigned** `.ipa` on macOS; it is installed by
  sideloading with a free Apple ID. See [docs/IOS_BUILD.md](docs/IOS_BUILD.md).

## Getting started (Windows)

1. Download the Godot version listed in `.godot-version` (Standard, not .NET) from
   <https://godotengine.org/download/archive/> and extract it.
2. Set the `GODOT` user environment variable to the **console** executable, e.g. in PowerShell:
   `[Environment]::SetEnvironmentVariable("GODOT", "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe", "User")`
   then restart your terminal/editor.
3. Run the tests: `powershell -ExecutionPolicy Bypass -File tools/run_tests.ps1`
   (Git Bash: `tools/run_tests.sh`). The first run downloads the GUT test framework.
4. Run the game: `& $env:GODOT --path .` or open `project.godot` in the Godot editor.

## Project docs

- [docs/PROJECT_BRIEF.md](docs/PROJECT_BRIEF.md): full design and technical brief.
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): code structure.
- [docs/DESIGN.md](docs/DESIGN.md): game design as built (numbers, systems, settings).
- [docs/BALANCE.md](docs/BALANCE.md): pacing targets and the balance simulator.
- [docs/IOS_BUILD.md](docs/IOS_BUILD.md): CI build, releases and sideloading.
- [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md): manual on-device checks.
- [CHANGELOG.md](CHANGELOG.md): what changed in each version.
- [CLAUDE.md](CLAUDE.md): commands and rules for contributors (human or AI).

## License

Code: [GPL-3.0](LICENSE). Generated assets: CC0 1.0. Details in [CREDITS.md](CREDITS.md); the
app lists every license under MORE > SETTINGS > OPEN-SOURCE LICENSES.
