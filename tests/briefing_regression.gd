extends SceneTree
## Walks every night's briefing step by step and fails if a step cannot be passed (e.g. «Дальше» is hidden)
## or an explanatory step has no «Дальше» inside its pointer bubble.
const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok := true
	for number in [1, 2, 3, 4]:
		var ui := DESKTOP.instantiate() as DispatchDesktop
		ui.play_night_one = true
		ui.shop_account = ShopAccount.new()
		for unused in number:
			ui.shop_account.start_shift()
		root.add_child(ui)
		ui.size = Vector2(1008, 630)
		ui.clock_timer.stop()
		var night := ui.night
		night._finished_briefing = false
		ui.session.start_call("Incoming", L10n.t("Начальник"), false, NightOne.INTRO, {"internal": true})
		ui.session.connect_call()
		night._show_brief(0)
		var guard := 0
		while not night._finished_briefing and guard < 60:
			guard += 1
			var chapter := night.brief_demo()
			if chapter.is_empty():
				ui.briefing.show_brief_app(night.briefing()[night.brief_step].app)
				await process_frame
				continue
			if ui.active_app != chapter.app:
				ui.briefing.continue_demo()
				await process_frame
				continue
			await process_frame
			ui.briefing.refresh_night()
			var tip: Dictionary = chapter.steps[night.demo_step]
			var label := L10n.t("N%d «%s» шаг %d") % [number, chapter.label, night.demo_step + 1]
			if tip.get("action", "") == "practice_generator":
				print("OK ", label, " (practice, ends tutorial)")
				night.skip_briefing()
				break
			match tip.get("action", ""):
				"select_plumber": ui.apps.selected_crew = "Plumbing 01"
				"select_camera_02": ui.surveillance.selected = 1
				"select_camera_01": ui.surveillance.selected = 0
				"lock_street": ui.surveillance.force_door(0, SurveillanceSystem.Door.LOCKED)
				"show_equipment": ui.shop_view.tab = "equipment"
				"show_orders": ui.shop_view.tab = "orders"
			ui.briefing.refresh_night()
			var btn: Button = ui.briefing._continue_brief
			if not tip.has("action") and not btn.is_visible_in_tree():
				print("STUCK ", label, L10n.t(" — «Дальше» не виден"))
				ok = false
				night.next_demo_step()
				continue
			ui.briefing.refresh_guide()
			var guide := ui._guide
			if guide.visible and not ui.main_popup.visible:
				# The open system menu hides the pointer: it would cover the menu's lower items.
				ui.taskbar.toggle_main()
				ui.briefing.refresh_guide()
				if guide.visible:
					print("FAIL ", label, L10n.t(" — подсказка поверх открытого «Меню»"))
					ok = false
				ui.taskbar.toggle_main()
				ui.briefing.refresh_guide()
				if not guide.visible:
					print("FAIL ", label, L10n.t(" — подсказка не вернулась после «Меню»"))
					ok = false
			if not tip.has("action") and not guide.has_next():
				print("STUCK ", label, L10n.t(" — в подсказке нет кнопки «Дальше»"))
				ok = false
			var before := [night.brief_step, night.demo_step]
			if guide.has_next():
				guide.press_next()
			else:
				ui.briefing.continue_demo()
			await process_frame
			if [night.brief_step, night.demo_step] == before and not night._finished_briefing:
				print("STUCK ", label, L10n.t(" — не продвинулся"))
				ok = false
				night.next_demo_step()
			else:
				print("OK ", label)
		ui.stop_audio()
		ui.queue_free()
		await process_frame
	print("RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
