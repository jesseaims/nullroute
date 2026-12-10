# NULLROUTE

[![CI](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml/badge.svg)](https://github.com/jesseaims/nullroute/actions/workflows/ci.yml)

*English: [README.md](README.md)*

Un gioco idle/incrementale a tema hacker per iPhone. Sei un processo senza nome che si è svegliato
su un server dimenticato: assorbi hardware, forzi i caveau di corporation immaginarie e passi da
un portatile usa-e-getta a un'IA ribelle. Estetica terminal-noir verde fosforo, niente pubblicità,
niente acquisti, niente rete, niente tracciamento.

> **Stato:** sviluppo iniziale (Fasi 0-6: fondamenta, simulazione, salvataggi, interfaccia, sistemi meta, Operazioni e Black Market, rifinitura). Tutto nel gioco è inventato.

## Tecnologia

- [Godot](https://godotengine.org) 4 (versione esatta in `.godot-version`), GDScript con tipi
  statici, renderer Compatibility, solo verticale.
- Sviluppato su Windows. GitHub Actions compila su macOS un `.ipa` **non firmato**, che si installa
  in sideload con un Apple ID gratuito. Vedi [docs/IOS_BUILD.md](docs/IOS_BUILD.md) (in inglese).

## Primi passi (Windows)

1. Scarica la versione di Godot indicata in `.godot-version` (Standard, non .NET) da
   <https://godotengine.org/download/archive/> ed estraila.
2. Imposta la variabile d'ambiente utente `GODOT` sull'eseguibile **console**, ad esempio in
   PowerShell:
   `[Environment]::SetEnvironmentVariable("GODOT", "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe", "User")`
   poi riavvia terminale/editor.
3. Esegui i test: `powershell -ExecutionPolicy Bypass -File tools/run_tests.ps1`
   (Git Bash: `tools/run_tests.sh`). Il primo avvio scarica il framework di test GUT.
4. Avvia il gioco: `& $env:GODOT --path .` oppure apri `project.godot` nell'editor di Godot.

## Documentazione

La documentazione tecnica è in inglese: [docs/PROJECT_BRIEF.md](docs/PROJECT_BRIEF.md),
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/IOS_BUILD.md](docs/IOS_BUILD.md),
[docs/QA_CHECKLIST.md](docs/QA_CHECKLIST.md), [CLAUDE.md](CLAUDE.md).

## Licenza

Codice: [GPL-3.0](LICENSE). Asset generati: CC0 1.0. Dettagli in [CREDITS.md](CREDITS.md).
