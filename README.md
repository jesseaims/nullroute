# NULLROUTE

[![CI](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml/badge.svg)](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml)

*Italiano: [README.it.md](README.it.md)*

A hacker-themed idle/incremental game for iPhone. You are an unnamed process that woke up on a
forgotten server: absorb hardware, crack fictional corporate vaults, and grow from a burner laptop
into a rogue AI core. Terminal-noir, phosphor-green, no ads, no purchases, no network, no tracking.

> **Status:** early development (Phases 0-6: foundations, core simulation, saves, core UI, meta systems, Operations and Black Market, polish). Everything in the game is fictional.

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
- [docs/IOS_BUILD.md](docs/IOS_BUILD.md): CI build and sideloading.
- [docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md): manual on-device checks.
- [CLAUDE.md](CLAUDE.md): commands and rules for contributors (human or AI).

## License

Code: [GPL-3.0](LICENSE). Generated assets: CC0 1.0. Details in [CREDITS.md](CREDITS.md).
