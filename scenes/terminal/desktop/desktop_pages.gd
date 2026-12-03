extends RefCounted
## Fills the application window: the camera monitor and the shop stay alive while open,
## every other app is rendered by DispatchApps.

var _desktop: DispatchDesktop


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func refresh() -> void:
	var d := _desktop
	if d.active_app != "Cameras" and is_instance_valid(d.camera_view):
		d.page.remove_child(d.camera_view)
		d.camera_view.queue_free()
		d.camera_view = null
	if d.active_app != "Shop" and is_instance_valid(d.shop_view):
		d.shop_tab = d.shop_view.tab
		d.shop_selected_order = d.shop_view.selected_order
		d.page.remove_child(d.shop_view)
		d.shop_view.queue_free()
		d.shop_view = null
	d.monitor.refresh_page()
	match d.active_app:
		"Monitoring":
			pass
		"Cameras":
			if not is_instance_valid(d.camera_view):
				_open_cameras()
		"Shop":
			if not is_instance_valid(d.shop_view):
				_open_shop()
		"":
			pass
		_:
			d.apps.render(d.active_app, d.page)
	d.briefing.queue_guide_refresh()


## Advances deliveries each game minute and keeps the checkout dialog's verdict current.
func update_shop() -> void:
	var d := _desktop
	var shop := d.shop_account
	var story := d.night as NightTwo
	if not d.session.is_ended() and (story == null or not story.arrival_blocked()):
		shop.update_deliveries(d.session.minute, d.night is NightFour)
	if d.modal_kind == "shop_checkout" and is_instance_valid(d.shop_confirm):
		var problem := shop.checkout_problem(d.session.minute)
		d.shop_confirm.disabled = not problem.is_empty()
		d.shop_confirmation_error.text = problem


func _open_cameras() -> void:
	var d := _desktop
	TerminalUI.clear(d.page)
	var view := CameraMonitor.new()
	d.camera_view = view
	view.system = d.surveillance
	view.session = d.session
	view.shop_account = d.shop_account
	view.preview_upgrade = d.developer.camera_preview
	if d.night is NightTwo:
		view.night_two = d.night as NightTwo
	view.restart_requested.connect(d.room.restart_camera)
	view.order_received.connect(d.notices.on_order_received)
	view.intercom_requested.connect(d._open_dialog.bind("delivery_intercom", {}))
	view.blue_cat_clicked.connect(d.fatigue.trigger_blue_cat_lunge)
	d.page.add_child(view)
	for index in range(view.tabs.size()):
		d._notifications.add_badge(view.tabs[index], "Cameras", "channel/" + str(index))
	d._connect_page_audio(view)


func _open_shop() -> void:
	var d := _desktop
	TerminalUI.clear(d.page)
	var view := ShopWindow.new()
	d.shop_view = view
	view.account = d.shop_account
	view.session = d.session
	view.tab = d.shop_tab
	view.selected_order = d.shop_selected_order
	view.selected_product = "camera" if d.shop_tab == "equipment" else "coffee"
	if d.shop_tab == "equipment":
		view.target = "camera_01"
	view.checkout_requested.connect(d._open_dialog.bind("shop_checkout", {}))
	view.cameras_requested.connect(d.notices.open_delivery_camera)
	view.rendered.connect(d._connect_page_audio.bind(view))
	if d.night != null:
		view.rendered.connect(d.briefing.refresh_night, CONNECT_DEFERRED)
	d.page.add_child(view)
