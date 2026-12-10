---
version: 1
slug: "src-ui-main-tscn"
primary_target: "src/ui/main.tscn"
related_targets: []
---

# Surface: game UI (all tabs)

Mode: Operate (the player completes short tasks: tap, buy, unlock), inside a game.
Audience and job: one-handed iPhone player, 30 s to 3 min sessions, portrait.
Constraints: owner-pinned monospace (JetBrains Mono), CRT effects, ASCII rig glyphs, palette-swap
themes; EN/IT; text size S/M/L; Godot Containers and one Theme per palette.
Owner's complaints: everything looks the same (bordered green boxes), poor readability, not
enough game feel. Goal: more premium and polished.

## Direction contract

THESIS: A premium terminal where hierarchy comes from surfaces and weight, not from a border
around everything. Refuses the category default of a green outline on every element.
OWN-WORLD: Phosphor palette (and every theme) on three surface levels: ground, sunken panel
without border, raised control with tinted fill. Accent fill marks the one action to take; borders
only for focus, selection and danger. JetBrains Mono with a real scale (display, title, body,
caption) and tabular numerals. CRT layer kept on top, tuned subtler by default.
STORY: The player sees at a glance how much they have, how fast it grows, and the one best thing
to do next; buying feels like a command that ran.
FIRST VIEWPORT: Terminal tab: tmux-style status line on top (hashes large, rate with trend,
CR and ZD as labelled segments); console log as the body; quick-buy row with filled price; the
overclock meter labelled; EXECUTE as the largest element above the tab bar; tab bar with a filled
selected tab.
FORM: seed: none (pinned) "Icone ASCII dei rig, Effetti CRT, Font monospace" plus "Più premium e
curato". Signature move: the tmux status line as the top bar, and purchases echoed as a command
line that flashes in place.
FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
