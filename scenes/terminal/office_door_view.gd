class_name OfficeDoorView
extends Control

signal cue(id: String)
signal patrol_requested
signal return_requested

const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")
const CHANNEL := 1
const ROOM_ASSETS := "res://assets/terminal/room/"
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
var latch: Button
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


func _ready() -> void:
	_wide = load(ROOM_ASSETS + "office_door_closed.jpg") as Texture2D
	_ajar = load(ROOM_ASSETS + "office_door_ajar.jpg") as Texture2D
	_latched = load(ROOM_ASSETS + "office_door_latched.jpg") as Texture2D
	_empty = load(ROOM_ASSETS + "peephole_empty.jpg") as Texture2D
	_occupied = load(ROOM_ASSETS + "peephole_occupied.jpg") as Texture2D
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
	latch = _action(L10n.t("Удерживать защёлку"), _operate_latch)
	patrol = _action(L10n.t("Вызвать патруль"), patrol_requested.emit)
	confront = _action(L10n.t("Выйти в коридор"), _confront)
	confront.tooltip_text = L10n.t("Уйдёт 38 пунктов бодрости.")
	_back = _action(L10n.t("В каморку"), return_requested.emit)
	DesktopKeys.tag(look, KEY_E)
	DesktopKeys.tag(latch, KEY_F)
	DesktopKeys.tag(patrol, KEY_R)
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
	_refresh()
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
		_place_action(latch, bounds.position.x, bounds.position.y + bounds.size.y * 0.68, bounds)
	else:
		var eye := _project_image_point(Vector2(0.52, 0.357))
		var handle := _project_image_point(Vector2(0.288, 0.638) if system.door_state(CHANNEL) != SurveillanceSystem.Door.OPEN else Vector2(0.55, 0.61))
		_place_action(look, eye.x + 21, eye.y, bounds)
		_place_action(latch, handle.x - 19, handle.y, bounds, 1.0)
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
	_refresh()


func _refresh() -> void:
	var state := system.door_state(CHANNEL)
	var open := state == SurveillanceSystem.Door.OPEN
	var locked := state == SurveillanceSystem.Door.LOCKED
	var visitor := night != null and night.sleeper_until > night.session.minute
	var third := night as NightThree
	var intruder := third != null and third.intruder_in_corridor()
	var pending := night != null and night.sleeper_police_at != -1
	var dark := night != null and night.outage
	if open:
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
	look.visible = not open
	look.disabled = open
	DesktopKeys.caption(latch, L10n.t("Закрыть дверь") if open else (L10n.t("Отпустить защёлку") if system.holding_office_latch else (L10n.t("Отпереть изнутри") if locked else L10n.t("Удерживать защёлку"))))
	latch.tooltip_text = L10n.t("Ручная защёлка работает без света, пока ты остаёшься у двери.")
	var detail := ""
	if intruder:
		detail = L10n.t("Шаги прямо за дверью.")
	elif looking and visitor:
		detail = L10n.t("У стены кто-то лежит.")
	if pending:
		detail = L10n.t("Патруль в пути.")
	if system.holding_office_latch:
		detail = L10n.t("Если отойти, защёлка откроется.")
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
	_layout_actions()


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


func _operate_latch() -> void:
	if system.door_state(CHANNEL) == SurveillanceSystem.Door.OPEN:
		system.close_office_from_inside()
	else:
		system.toggle_office_lock_from_inside()


func _confront() -> void:
	if night != null and not confront.disabled and confront.visible:
		cue.emit("steps")
		night.confront_sleeper()
