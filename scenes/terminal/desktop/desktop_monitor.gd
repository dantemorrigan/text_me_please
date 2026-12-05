extends RefCounted
## The "Мониторинг" application and its ⚡ tray lamp: keeps the generator trend between visits,
## opens the board, and turns the tray lamp amber or red when the building needs the operator.

const TRAY_WIDTH := 34.0
const BUTTON_HEIGHT := 34

var view: MonitoringPanel
var tray: Button
var history: Array[int] = []

var _desktop: DispatchDesktop
var _glyph: PowerGlyph


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func build_tray(parent: Node) -> void:
	var d := _desktop
	tray = d._button(parent, "", d.open_app.bind("Monitoring"), "TaskButton", "", BUTTON_HEIGHT)
	tray.set_meta("guide_target", "desktop/monitoring")
	_glyph = PowerGlyph.new()
	_glyph.assess = func() -> Dictionary: return MonitoringPanel.assess(_desktop.night)
	_glyph.updated.connect(_update_tooltip)
	tray.add_child(_glyph)
	_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Samples the generator once per game minute so the board can draw its trend.
func record() -> void:
	var night := _desktop.night
	if night == null:
		return
	var power := night as NightTwo
	history.append(100 if power != null and power.outage else MonitoringPanel.generator_load_of(night))
	if history.size() > MonitoringPanel.TREND_MINUTES:
		history = history.slice(-MonitoringPanel.TREND_MINUTES)


func refresh_page() -> void:
	var d := _desktop
	if d.active_app != "Monitoring" and is_instance_valid(view):
		d.page.remove_child(view)
		view.queue_free()
		view = null
	if d.active_app == "Monitoring" and not is_instance_valid(view):
		_open()


func _open() -> void:
	var d := _desktop
	TerminalUI.clear(d.page)
	view = MonitoringPanel.new()
	view.night = d.night
	view.shop = d.shop_account
	view.surveillance = d.surveillance
	view.session = d.session
	view.history = history
	view.room_requested.connect(_walk_to)
	view.app_requested.connect(d.open_app)
	view.load_reset.connect(d.audio.play_cue.bind("relay_tick"))
	view.camera_requested.connect(func(index: int) -> void:
		d.surveillance.select(index)
		d.open_app("Cameras")
	)
	d.page.add_child(view)
	d._connect_page_audio(view)


## Stands up from the desk and walks to the generator or the supplies, like the room hotspots.
func _walk_to(destination: String) -> void:
	var d := _desktop
	if d.session.is_ended() or not d.play_night_one:
		return
	if d.modal_kind not in DispatchDesktop.ROOM_VIEWS:
		d._open_dialog("room", {})
	d._move_in_room(destination)


func _update_tooltip(verdict: Dictionary) -> void:
	if tray == null:
		return
	var text := _desktop.tr("Monitoring") + "\n" + "\n".join(verdict.lines)
	tray.tooltip_text = text
	tray.accessibility_name = text


## A pixel lightning bolt for the tray: calm green, amber on a warning, blinking red on an alarm.
class PowerGlyph extends Control:
	signal updated(verdict: Dictionary)

	const BOLT := [Vector2(9, 1), Vector2(3, 9), Vector2(7, 9), Vector2(5, 15), Vector2(12, 6), Vector2(8, 6), Vector2(11, 1)]
	var assess: Callable
	var _level := 0
	var _blink := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.autostart = true
		add_child(timer)
		timer.timeout.connect(_poll)
		_poll.call_deferred()

	func level() -> int:
		return _level

	func _poll() -> void:
		_blink = not _blink
		if not assess.is_valid():
			return
		var verdict: Dictionary = assess.call()
		_level = verdict.level
		updated.emit(verdict)
		queue_redraw()

	func _draw() -> void:
		var color := MonitoringPanel.level_color(_level)
		if _level == MonitoringPanel.Level.ALARM and not _blink:
			color = color.darkened(0.55)
		var zoom := 1.25
		var offset := (size - Vector2(14, 16) * zoom) * 0.5
		var points := PackedVector2Array()
		for point: Vector2 in BOLT:
			points.append((offset + point * zoom).round())
		if _level != MonitoringPanel.Level.OK:
			draw_circle(size * 0.5, 11.0, Color(color, 0.18))
		draw_colored_polygon(points, color)
