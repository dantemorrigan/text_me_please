extends SceneTree

const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> bool:
	if not ok:
		printerr("FAIL: ", msg)
		quit(1)
	return ok

func run() -> void:
	var ui: DispatchDesktop = DESKTOP.instantiate()
	ui.play_night_one = true
	ui.shop_account = ShopAccount.new()
	ui.shop_account.shift = 3
	ui.shop_account.start_shift()
	ui.developer_settings = {"automatic": false, "queues": {}}
	root.add_child(ui)
	ui.clock_timer.stop()
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.size = Vector2(640, 400)
	ui._open_dialog("developer", {})
	await process_frame
	await process_frame
	var finish := ui.modal.find_child("DeveloperFinishShift", true, false) as Control
	if not check(finish != null and ui._safe_rect.encloses(finish.get_global_rect()), "developer dialog at 640×400"):
		return
	var lab := ui._developer_lab
	var categories := ui.modal.find_child("DeveloperCategory", true, false) as OptionButton
	categories.select(1)
	categories.item_selected.emit(1)
	await process_frame
	var actions := ui.modal.find_child("DeveloperContent", true, false).get_child(0).get_child(1) as VBoxContainer
	if not check(actions.get_child_count() >= 20, "scene actions must appear before entering a search query"):
		return
	lab._add_step("gear/all")
	lab._add_step("delivery/number")
	lab._add_step("intercom")
	for step: Dictionary in lab._steps():
		step.delay = 0
	lab._play()
	await create_timer(0.25).timeout
	var n := ui.night as NightFour
	if not check(ui.modal_kind == "delivery_intercom" and lab._next_step == 3, "queued steps open the intercom"):
		return
	var order := ui.shop_account.entrance_order()
	n.ask_intercom("number")
	if not check(n.intercom_answer("number") == ui.shop_account.order_caption(order.number + 1), "real delivery reproduces a wrong number"):
		return
	if not check(ui.shop_account.equipment_status("camera", "camera_03") == "installed", "all cameras installed"):
		return
	n.dismiss_delivery()
	if not check(lab._perform("visitor/silhouette").is_empty() and lab._perform("room/peephole").is_empty() and n.silhouette == NightThree.Silhouette.SEEN, "silhouette visible through the real peephole"):
		return
	if not check(lab._perform("case/n4-hot-water").is_empty() and ui.session.call.tag == "n4-hot-water", "real call launched"):
		return
	lab._perform("call/end")
	ui.session.advance_minutes(120)
	if not check(not ui.session.incoming.has("n4-entrance"), "manual mode suppresses scheduled cases"):
		return
	ui.stop_audio()
	ui.queue_free()
	await process_frame
	await process_frame
	print("PASS: narrow menu, sequence, equipment, delivery mismatch, peephole, true call and manual schedule isolation")
	quit()
