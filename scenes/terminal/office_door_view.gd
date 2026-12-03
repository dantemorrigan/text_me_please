class_name OfficeDoorView
extends Control

signal cue(id: String)
signal patrol_requested
signal return_requested

const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")
const CHANNEL := 1
const ROOM_ASSETS := "res://assets/terminal/room/"
const WIDE_ART := preload("res://assets/terminal/room/office_door_closed.jpg")
const AJAR_ART := preload("res://assets/terminal/room/office_door_ajar.jpg")
const LATCHED_ART := preload("res://assets/terminal/room/office_door_latched.jpg")
const EMPTY_ART := preload("res://assets/terminal/room/peephole_empty.jpg")
const OCCUPIED_ART := preload("res://assets/terminal/room/peephole_occupied.jpg")
const FIGURE_LAYER := preload("res://assets/terminal/room/peephole_figure_layer.png")
const PHANTOM_ATLAS := preload("res://assets/terminal/hallucinations/door_zombie.webp")
const FIGURE_CYCLE_SECONDS := 8.0
const LENS := preload("res://scenes/terminal/peephole.gdshader")
var system: SurveillanceSystem
var night: NightTwo
var looking := false
var usable_rect: Rect2:
	set(value):
		usable_rect = value
		if is_node_ready():
			_layout_actions()
var picture: TextureRect
var look: Button
## Closes an open door from inside (no lock: the lock is worked from the camera).
var close_door: Button
## The break-in minigame: every press or tap pushes back against the door.
var hold: Button
var patrol: Button
var confront: Button
var status: Label
var _back: Button
var _actions: Control
var _wide: Texture2D
var _ajar: Texture2D
var _latched: Texture2D
var _empty: Texture2D
var _occupied: Texture2D
var _lens := ShaderMaterial.new()
var _figure_time := 0.0
var _phantom_present := false
var _phantom_time := 0.0
var _hold_panel: PanelContainer
var _hold_readout: Label
var _hold_bar: ProgressBar
var _hold_fill: StyleBoxFlat
var _hold_note: Label
var _shake: Tween


func _ready() -> void:
	_wide = WIDE_ART
	_ajar = AJAR_ART
	_latched = LATCHED_ART
	_empty = EMPTY_ART
	_occupied = OCCUPIED_ART
	_lens.shader = LENS
	_lens.set_shader_parameter("figure_layer", FIGURE_LAYER)
	_lens.set_shader_parameter("phantom_atlas", PHANTOM_ATLAS)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.material = _lens
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_actions = Control.new()
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actions)
	_actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status = TerminalUI.wrapped(_actions, "", 15, true)
	status.add_theme_color_override("font_shadow_color", Color("#070808"))
	status.add_theme_constant_override("shadow_offset_x", 1)
	status.add_theme_constant_override("shadow_offset_y", 2)
	look = _action(L10n.t("Посмотреть в глазок"), _toggle_look)
	close_door = _action(L10n.t("Закрыть дверь"), _close_door)
	patrol = _action(L10n.t("Вызвать патруль"), patrol_requested.emit)
	confront = _action(L10n.t("Выйти в коридор"), _confront)
	confront.tooltip_text = L10n.t("Уйдёт 38 пунктов бодрости.")
	_back = _action(L10n.t("Отойти"), return_requested.emit)
	# Default keys follow the screen: the door handle button sits left of the peephole one, so it
	# gets the left key (Q), the peephole E, the patrol on the far right R (KeyBindings).
	DesktopKeys.tag(look, "door_look")
	DesktopKeys.tag(close_door, "door_close")
	_build_hold_panel()
	DesktopKeys.tag(patrol, "door_patrol")
	DesktopKeys.tag(_back, KEY_ESCAPE)
	resized.connect(_layout_actions)
	system.changed.connect(_refresh)
	if night != null:
		night.visitor_changed.connect(_refresh.unbind(2))
		night.power_changed.connect(_refresh)
		night.session.changed.connect(_refresh)
	var third := night as NightThree
	if third != null:
		third.office_knocked.connect(_show_knock)
		third.siege_changed.connect(_refresh_hold)
		third.door_blow.connect(_on_blow)
	_refresh()
	if hold.visible:
		hold.grab_focus()
	else:
		look.grab_focus()
	picture.modulate.a = 0.0
	_actions.modulate.a = 0.0
	var arrival := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	arrival.tween_property(picture, "modulate:a", 1.0, 0.34)
	arrival.tween_property(_actions, "modulate:a", 1.0, 0.27).set_delay(0.11)


func _action(caption: String, handler: Callable) -> Button:
	return room_action(_actions, caption, handler)


static func room_action(parent: Node, caption: String, handler: Callable) -> Button:
	var control := TerminalUI.button(parent, caption, handler, "", "", 36)
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var surface := StyleBoxFlat.new()
		surface.bg_color = Color(0.025, 0.032, 0.033, 0.74)
		surface.border_color = Color("#7d817a")
		surface.border_width_left = 2
		if state in ["hover", "pressed"]:
			surface.bg_color = Color(0.15, 0.18, 0.17, 0.93)
		elif state == "focus":
			surface.bg_color = Color.TRANSPARENT
			surface.border_color = Color("#d4c3a3")
			surface.set_border_width_all(1)
		elif state == "disabled":
			surface.border_color = Color("#404742")
		for side in [SIDE_LEFT, SIDE_RIGHT]:
			surface.set_content_margin(side, 11)
		control.add_theme_stylebox_override(state, surface)
	TerminalUI.emphasis(control, Color("#e3dbca"))
	return control


func _layout_actions() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var bounds := (usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)).grow(-22)
	var view_aspect := size.x / maxf(size.y, 1.0)
	_lens.set_shader_parameter("output_aspect", view_aspect)
	if picture.texture != null:
		_lens.set_shader_parameter("image_aspect", float(picture.texture.get_width()) / picture.texture.get_height())
	if looking:
		_place_action(look, bounds.get_center().x, bounds.end.y - 18.0, bounds, 0.5)
	else:
		var eye := _project_image_point(Vector2(0.52, 0.357))
		var handle := _project_image_point(Vector2(0.55, 0.61))
		_place_action(look, eye.x + 21, eye.y, bounds)
		_place_action(close_door, handle.x - 19, handle.y, bounds, 1.0)
	if _hold_panel.visible:
		var panel_size := _hold_panel.get_combined_minimum_size()
		panel_size.x = clampf(bounds.size.x * 0.42, minf(300.0, bounds.size.x), minf(440.0, bounds.size.x))
		_hold_panel.size = panel_size
		_hold_panel.position = Vector2(bounds.get_center().x - panel_size.x * 0.5,
			clampf(bounds.position.y + bounds.size.y * 0.56 - panel_size.y * 0.5, bounds.position.y, maxf(bounds.position.y, bounds.end.y - panel_size.y - 64.0)))
	_place_action(patrol, bounds.end.x, bounds.position.y + bounds.size.y * 0.48, bounds, 1.0)
	_place_action(confront, bounds.end.x, bounds.position.y + bounds.size.y * 0.58, bounds, 1.0)
	_place_action(_back, bounds.end.x, bounds.end.y - 18.0, bounds, 1.0)
	var caption_end := look.position.x if looking else _back.position.x
	var caption_width := maxf(60.0, caption_end - bounds.position.x - 18.0)
	TerminalUI.place(status, bounds.position.x, bounds.end.y - 55.0, caption_width, 45.0)


func _place_action(control: Button, x: float, y: float, bounds: Rect2, align: float = 0.0) -> void:
	var measure := control.get_combined_minimum_size()
	control.size = measure
	control.position = Vector2(clampf(x - measure.x * align, bounds.position.x, maxf(bounds.position.x, bounds.end.x - measure.x)),
		clampf(y - measure.y * 0.5, bounds.position.y, maxf(bounds.position.y, bounds.end.y - measure.y)))


func _project_image_point(uv: Vector2) -> Vector2:
	var view_ratio := size.x / maxf(size.y, 1.0)
	var image_ratio := float(_wide.get_width()) / _wide.get_height()
	var crop := Vector2(minf(view_ratio / image_ratio, 1.0), minf(image_ratio / maxf(view_ratio, 0.01), 1.0))
	return ((uv - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * size


func _exit_tree() -> void:
	if looking and is_instance_valid(night) and night is NightThree:
		(night as NightThree).look_away_from_silhouette()


func _process(delta: float) -> void:
	_figure_time = fmod(_figure_time + delta, FIGURE_CYCLE_SECONDS)
	_lens.set_shader_parameter("figure_time", _figure_time)
	if _phantom_present:
		_phantom_time += delta
		_lens.set_shader_parameter("phantom_time", _phantom_time)


func set_phantom_visible(present: bool) -> void:
	if _phantom_present == present:
		return
	_phantom_present = present
	_phantom_time = 0.0
	_lens.set_shader_parameter("phantom_time", 0.0)
	if not present:
		_lens.set_shader_parameter("phantom_dissolve", 0.0)
	_refresh()


func set_phantom_dissolve(amount: float) -> void:
	_lens.set_shader_parameter("phantom_dissolve", clampf(amount, 0.0, 1.0))


func _refresh() -> void:
	var state := system.door_state(CHANNEL)
	var open := state == SurveillanceSystem.Door.OPEN
	var locked := state == SurveillanceSystem.Door.LOCKED
	var visitor := night != null and night.sleeper_until > night.session.minute
	var third := night as NightThree
	var intruder := third != null and third.intruder_in_corridor()
	var pending := night != null and night.sleeper_police_at != -1
	var dark := night != null and night.outage
	var siege := third != null and third.siege_active
	if open or siege:
		if looking and third != null:
			third.look_away_from_silhouette()
		looking = false
	var seen := looking and third != null and third.visitor_at_office_door()
	var phantom := looking and _phantom_present and not seen and not visitor and not intruder
	picture.texture = (_occupied if visitor else _empty) if looking else (_ajar if open else (_latched if locked else _wide))
	if seen and not is_processing():
		_figure_time = 0.0
		_lens.set_shader_parameter("figure_time", 0.0)
	set_process(seen or phantom)
	_lens.set_shader_parameter("figure_visible", seen)
	_lens.set_shader_parameter("phantom_visible", phantom)
	_lens.set_shader_parameter("peephole", looking)
	_lens.set_shader_parameter("room_light", Vector4(0.74, 0.43, 0.21, 0.38) if looking else Vector4(0.24, 0.52, 0.25, 0.50))
	_lens.set_shader_parameter("occupied", looking and visitor)
	_lens.set_shader_parameter("dimmed", dark)
	DesktopKeys.caption(look, L10n.t("Отойти от глазка") if looking else L10n.t("Посмотреть в глазок"))
	look.visible = not open and not siege
	look.disabled = open or siege
	close_door.visible = open
	var detail := ""
	if intruder and open:
		detail = L10n.t("Он идёт сюда. Закрой дверь!")
	elif intruder:
		detail = L10n.t("Шаги прямо за дверью. Сейчас начнут ломиться.")
	elif looking and visitor:
		detail = L10n.t("У стены кто-то лежит.")
	if pending:
		detail = L10n.t("Патруль в пути.")
	if third != null and third.siege_active:
		detail = ""
	elif night != null:
		var warning := night.lock_load_hint(CHANNEL)
		if not warning.is_empty():
			detail = warning
	status.text = detail
	status.visible = not detail.is_empty()
	status.add_theme_color_override("font_color", Color("#edb7a8") if intruder and not locked else Color("#dedbd1"))
	patrol.visible = looking and visitor
	patrol.disabled = pending or (night != null and night.session.dispatch_suspended)
	confront.visible = looking and visitor
	confront.disabled = pending
	_refresh_hold()


## Esc at the door: away from the peephole first, then back to the middle of the room.
func step_back() -> void:
	if looking and not look.disabled:
		_toggle_look()
	elif not _back.disabled:
		_back.pressed.emit()


func _toggle_look() -> void:
	if look.disabled:
		return
	looking = not looking
	var third := night as NightThree
	if looking:
		cue.emit("breath")
		if third != null:
			third.peek_at_silhouette()
	elif third != null:
		third.look_away_from_silhouette()
	_refresh()


func _show_knock() -> void:
	if looking:
		(night as NightThree).peek_at_silhouette()
	_refresh()


func _close_door() -> void:
	if system.door_state(CHANNEL) == SurveillanceSystem.Door.OPEN:
		system.close_office_from_inside()
		cue.emit("latch")


# --- Break-in minigame ----------------------------------------------------------------------

func _build_hold_panel() -> void:
	_hold_panel = PanelContainer.new()
	var casing := StyleBoxFlat.new()
	casing.bg_color = Color(0.09, 0.05, 0.045, 0.9)
	casing.border_color = TerminalUI.RED
	casing.set_border_width_all(2)
	casing.border_width_left = 4
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		casing.set_content_margin(side, 12)
	_hold_panel.add_theme_stylebox_override("panel", casing)
	_actions.add_child(_hold_panel)
	var rows := TerminalUI.column(_hold_panel, 7)
	var title := TerminalUI.label(rows, L10n.t("ДЕРЖИ ДВЕРЬ"), 21, true)
	title.add_theme_color_override("font_color", TerminalUI.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_readout = TerminalUI.label(rows, "", 17, true)
	_hold_readout.add_theme_font_override("font", TerminalUI.MONO)
	_hold_bar = ProgressBar.new()
	_hold_bar.show_percentage = false
	_hold_bar.max_value = 100.0
	_hold_bar.custom_minimum_size.y = 16
	_hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color("#343b31")
	_hold_bar.add_theme_stylebox_override("background", trough)
	_hold_fill = StyleBoxFlat.new()
	_hold_bar.add_theme_stylebox_override("fill", _hold_fill)
	rows.add_child(_hold_bar)
	hold = room_action(rows, L10n.t("Держать дверь"), _push)
	hold.alignment = HORIZONTAL_ALIGNMENT_CENTER
	hold.custom_minimum_size.y = 52
	hold.add_theme_font_size_override("font_size", 20)
	# Fires on the press itself, so fast tapping is not lost between press and release.
	hold.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	hold.set_meta("guide_target", "door/hold")
	TerminalUI.emphasis(hold, TerminalUI.AMBER)
	DesktopKeys.tag(hold, "door_hold")
	_hold_note = TerminalUI.wrapped(rows, "", 14)
	_hold_note.add_theme_color_override("font_color", Color("#e3dbca"))
	_hold_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_panel.minimum_size_changed.connect(_layout_actions, CONNECT_DEFERRED)
	_hold_panel.hide()


func _siege() -> NightThree:
	var third := night as NightThree
	return third if third != null and third.siege_active else null


func _refresh_hold() -> void:
	var third := _siege()
	var active := third != null
	if active != _hold_panel.visible:
		_hold_panel.visible = active
		_refresh()
		if active:
			hold.grab_focus()
		elif look.visible:
			look.grab_focus()
		return
	if active:
		var percent := roundi(third.siege_pressure * 100.0)
		var color := Color("#ff8071") if percent >= 70 else (Color("#ffd478") if percent >= 40 else Color("#a4f7c2"))
		_hold_readout.text = L10n.t("НАПОР НА ДВЕРЬ %d%%") % percent
		_hold_readout.add_theme_color_override("font_color", color)
		_hold_bar.value = percent
		_hold_fill.bg_color = color
		if TouchUI.active():
			_hold_note.text = L10n.t("Тапай по кнопке или по двери как можно чаще. Продержись ещё %d с.") \
				% ceili(third.siege_left)
		else:
			_hold_note.text = L10n.t("Жми %s как можно чаще или тапай по двери. Продержись ещё %d с.") \
				% [DesktopKeys.key_name(KeyBindings.key("door_hold")), ceili(third.siege_left)]
	_layout_actions()


## One push against the door: a key press, a click on the button or a tap anywhere on the door.
func _push() -> void:
	var third := _siege()
	if third == null or not third.push_door():
		return
	_jolt(Vector2(0.0, -3.0), 0.06)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT and _siege() != null:
		_push()
		accept_event()
		return
	# The first finger arrives as an emulated click; a second finger tapping in between only
	# arrives as a touch, so two-thumb drumming counts every tap.
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and touch.index > 0 and _siege() != null:
		_push()
		accept_event()


func _on_blow() -> void:
	_jolt(Vector2(randf_range(-9.0, 9.0), randf_range(-4.0, 4.0)), 0.16)


func _jolt(offset: Vector2, seconds: float) -> void:
	if _shake != null and _shake.is_valid():
		_shake.kill()
	picture.position = offset
	_shake = create_tween().set_trans(Tween.TRANS_SINE)
	_shake.tween_property(picture, "position", Vector2.ZERO, seconds)


func _confront() -> void:
	if night != null and not confront.disabled and confront.visible:
		cue.emit("steps")
		night.confront_sleeper()
