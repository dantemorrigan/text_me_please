extends SceneTree
## Before/after screenshots of the main screens for UI polish reviews (no checks, just pictures).
## Fatigue visions and eyelids are hidden so every shot shows the interface itself.
## PREVIEW_SHOTS=/dir PREVIEW_TOUCH=1 GAME_LOCALE=ru xvfb-run -a godot --path . --rendering-driver opengl3 --script tools/ui_preview.gd

const MENU := preload("res://scenes/main_menu.tscn")

var _menu: Control
var _shots := ""
var _tag := ""


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Fallsboro UI Preview %d" % OS.get_process_id())
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	if OS.get_environment("PREVIEW_TOUCH") == "1":
		TouchUI.forced = 1
	_shots = OS.get_environment("PREVIEW_SHOTS")
	DirAccess.make_dir_recursive_absolute(_shots)
	GameLocale.apply(OS.get_environment("GAME_LOCALE") if not OS.get_environment("GAME_LOCALE").is_empty() else "ru")
	_tag = "touch" if TouchUI.active() else "pc"
	_menu = MENU.instantiate()
	root.add_child(_menu)
	for _i in 30:
		await process_frame
	await _shot(null, "00_main_menu")
	var account := ShopAccount.new()
	account.shift = 1
	account.start_shift()
	var carried: Array[Dictionary] = []
	_menu._start_shift({}, account, false, carried, {}, {})
	while not is_instance_valid(_menu.desktop) or _menu.shift_panel.visible:
		await process_frame
	var ui: DispatchDesktop = _menu.desktop
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	ui.shop_account.balance = 900
	for minute in [60, 130, 200]:
		if minute > ui.session.minute:
			ui.session.advance_minutes(minute - ui.session.minute)
		await process_frame
	ui.open_app("Dispatch")
	await _shot(ui, "01_dispatch")
	if not ui.session.cases.is_empty():
		ui.apps.show_case(ui.session.cases[0].id)
		await _shot(ui, "02_case")
		await _hover(ui, "02b_case_hover")
		ui._open_dialog("assign", {"case_id": ui.session.cases[0].id})
		await _shot(ui, "03_assign")
		ui._close_dialog(false)
	for app in ["Crews", "Monitoring", "Shift Log", "Shop", "Cameras"]:
		ui.open_app(app)
		await _shot(ui, "04_" + app.to_lower().replace(" ", "_"))
	ui.open_app("Dispatch")
	ui._notifications._toggle_center()
	await _shot(ui, "05_notifications")
	ui._notifications.close_center()
	ui._open_dialog("shutdown", {})
	await _shot(ui, "06_shutdown")
	ui._close_dialog(false)
	_menu.open_pause()
	await _shot(ui, "07_pause")
	_menu.pause_menu._show_settings()
	await _shot(ui, "08_settings")
	_menu.pause_menu.resume()
	quit(0)


## Moves the mouse over the first queue row so the hover state shows.
func _hover(ui: DispatchDesktop, name: String) -> void:
	var target := _find_button(ui.window, "QueueButton")
	if target != null:
		var motion := InputEventMouseMotion.new()
		motion.position = target.get_global_rect().get_center() * root.get_final_transform().get_scale()
		motion.global_position = motion.position
		root.push_input(motion)
	for _i in 12:
		await process_frame
	await _shot(ui, name)


func _find_button(node: Node, kind: String) -> Button:
	if node is Button and (node as Button).is_visible_in_tree() and (node as Button).theme_type_variation == kind:
		return node
	for child in node.get_children():
		var found := _find_button(child, kind)
		if found != null:
			return found
	return null


func _shot(ui: DispatchDesktop, name: String) -> void:
	for _i in 8:
		if ui != null:
			if is_instance_valid(ui._fatigue_vision):
				ui._fatigue_vision.hide()
			for child in ui.get_children():
				if child is ColorRect and child.z_index == 21:
					(child as ColorRect).hide()
		await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_shots, _tag, name])
