class_name BadgesPane
extends VBoxContainer
## Badge grid with progress bars (brief 8.3). Secret badges show as ??? until unlocked.

const COLUMNS: int = 2

var _summary: Label
var _grid: GridContainer
var _cards: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_summary = UiBuild.label("", ThemeBuilder.DIM_LABEL)
	add_child(_summary)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	add_child(_grid)
	for badge: AchievementDef in GameService.content.achievements:
		_add_card(badge)


## Redraws names, progress and unlock marks.
func refresh() -> void:
	var sim: Simulation = GameService.sim
	var content: ContentDB = GameService.content
	var unlocked: int = Achievements.unlocked_count(sim.state, content)
	_summary.text = tr("UI_BADGES_SUMMARY").format(
		{"count": unlocked, "total": content.achievements.size(), "pct": unlocked}
	)
	for badge: AchievementDef in content.achievements:
		var card: Dictionary = _cards[badge.id]
		var owned: bool = sim.state.achievements.has(badge.id)
		var hidden: bool = badge.secret and not owned
		var name: String = "???" if hidden else UiFormat.badge_name(badge, content)
		(card["name"] as Label).text = ("[x] " if owned else "") + name
		var desc: String = (
			tr("UI_BADGE_SECRET") if hidden else UiFormat.badge_description(badge, content)
		)
		(card["desc"] as Label).text = desc
		(card["bar"] as ProgressBar).value = Achievements.progress(sim, badge) * 100.0
		(card["bar"] as ProgressBar).visible = not owned and not hidden
		(card["panel"] as PanelContainer).theme_type_variation = (
			ThemeBuilder.HIGHLIGHT_PANEL if owned else ""
		)


func _add_card(badge: AchievementDef) -> void:
	# Cards let drags through to the scroll container (see UiBuild).
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	var name: Label = UiBuild.label("", ThemeBuilder.ACCENT_LABEL)
	var desc: Label = UiBuild.label("", ThemeBuilder.DIM_LABEL)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(name)
	rows.add_child(desc)
	rows.add_child(bar)
	_grid.add_child(panel)
	_cards[badge.id] = {"panel": panel, "name": name, "desc": desc, "bar": bar}
