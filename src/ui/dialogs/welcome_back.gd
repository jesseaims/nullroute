class_name WelcomeBack
extends ModalBase
## Welcome Back screen (brief 7.4): time away, hashes gained with a short count-up (skippable,
## off with Reduce Motion), how the cap and efficiency applied, rigs bought by Cron jobs, paused
## buffs and finished operations.

const COUNT_UP_S: float = 1.2

var _gain: BigNum = BigNum.zero()
var _gain_label: Label
var _counting: bool = false
var _elapsed_s: float = 0.0


## Fills the dialog from an Offline report and opens it.
func show_report(report: Dictionary) -> void:
	UiBuild.clear(content)
	_gain = report["gain"]
	var away: String = UiFormat.duration(float(report["elapsed_s"]))
	content.add_child(UiBuild.label(tr("UI_WB_TITLE"), ThemeBuilder.HEADER_LABEL, true))
	content.add_child(UiBuild.label(tr("UI_WB_AWAY").format({"time": away}), "", true))
	_gain_label = UiBuild.label("+0", ThemeBuilder.BIG_LABEL, true)
	content.add_child(_gain_label)
	var rules: Dictionary = {
		"cap": str(roundi(float(report["cap_hours"]))),
		"efficiency": str(roundi(float(report["efficiency"]) * 100.0)),
	}
	content.add_child(UiBuild.label(tr("UI_WB_RULES").format(rules), ThemeBuilder.DIM_LABEL))
	if bool(report.get("capped", false)):
		content.add_child(
			UiBuild.label(tr("UI_WB_CAPPED").format(rules), ThemeBuilder.WARNING_LABEL)
		)
	var cron: int = int(report.get("cron_units", 0))
	if cron > 0:
		var cron_text: String = tr("UI_WB_CRON").format({"count": cron})
		content.add_child(UiBuild.label(cron_text, ThemeBuilder.ACCENT_LABEL, true))
	var buffs: int = int(report.get("buffs_paused", 0))
	if buffs > 0:
		var text: String = tr("UI_WB_BUFFS_PAUSED").format({"count": buffs})
		content.add_child(UiBuild.label(text, ThemeBuilder.DIM_LABEL))
	var ops: int = int(report.get("operations_finished", 0))
	if ops > 0:
		var ops_text: String = tr("UI_WB_OPERATIONS").format({"count": ops})
		content.add_child(UiBuild.label(ops_text, ThemeBuilder.ACCENT_LABEL, true))
	content.add_child(UiBuild.button(tr("UI_CONTINUE"), close))
	_elapsed_s = 0.0
	_counting = not GameService.settings.reduce_motion
	_show_amount(0.0 if _counting else 1.0)
	open()


func _process(delta: float) -> void:
	if not _counting:
		return
	_elapsed_s += delta
	_show_amount(minf(_elapsed_s / COUNT_UP_S, 1.0))
	if _elapsed_s >= COUNT_UP_S:
		_counting = false


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and _counting:
		_counting = false
		_show_amount(1.0)


func _show_amount(fraction: float) -> void:
	_gain_label.text = "+" + UiFormat.big(_gain.mul_float(fraction))
