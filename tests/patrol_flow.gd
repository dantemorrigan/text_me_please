extends SceneTree
# Physical route and shared shift state. Run with godot --headless --script tests/patrol_flow.gd.
var p
var ui
var errors=0

func _initialize():
	call_deferred("run")

func frames(count):
	for i in count:
		await physics_frame

func check(ok,why):
	if not ok:
		push_error(why)
		errors+=1

func press(key,down):
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.keycode=key
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func walk(key,count):
	press(key,true)
	await frames(count)
	press(key,false)
	await frames(12)
	print("walk ",p.player.position," focus=",p.focus)

func use():
	press(KEY_E,true)
	await frames(3)
	press(KEY_E,false)
	await frames(54)

func run():
	ui=preload("res://scenes/terminal/dispatch_desktop.tscn").instantiate()
	ui.play_night_one=true
	ui.shop_account=ShopAccount.new()
	ui.shop_account.start_shift()
	root.add_child(ui)
	ui.night.skip_briefing()
	ui.room.first_person=true
	var session=ui.session
	var before=session.minute
	ui._stand_button.pressed.emit()
	p=ui.modal.get_child(0).patrol
	await frames(65)
	check(p.focus=="monitor","monitor reachable after standing")
	await walk(KEY_D,110)
	check(p.focus=="office","office door ray")
	await walk(KEY_W,58)
	check(p.player.position.z>.28,"closed door blocks movement")
	await walk(KEY_S,22)
	await use()
	check(ui.surveillance.door_state(1)==SurveillanceSystem.Door.OPEN,"office door opens")
	await walk(KEY_W,72)
	check(p.player.position.z<-.6,"entered corridor")
	p.yaw=PI/2
	p.pitch=0
	await walk(KEY_W,418)
	check(p.focus=="exit","street door ray")
	await use()
	check(ui.surveillance.door_state(0)==SurveillanceSystem.Door.OPEN,"exit opens")
	await walk(KEY_W,86)
	check(p.player.position.x< -13.6,"entered yard")
	check(session.minute>before,"shift clock still running")
	p.yaw=-.85
	p.pitch=-.35
	await frames(9)
	check(p.focus=="smoke","ashtray at the street entrance")
	await use()
	check(p.held=="smoke","cigarette in hand")
	for phase in [0., .35, .65, 1., 0.]:
		p.raise=phase
		await frames(2)
		check(p.pinch_error<.002,"finger spacing at puff phase "+str(phase))
	await p.consume()
	await p.put_back()
	p.yaw=-PI/2
	p.pitch=0
	await walk(KEY_W,501)
	p.yaw=PI
	await walk(KEY_W,99)
	check(p.player.position.z>1.0,"back in office on foot")
	ui.surveillance.force_door(1,SurveillanceSystem.Door.LOCKED)
	p.yaw=0
	await frames(49)
	await use()
	check(ui.surveillance.door_state(1)==SurveillanceSystem.Door.LOCKED,"local action respects electric lock")
	ui.surveillance.force_door(1,SurveillanceSystem.Door.CLOSED)
	press(KEY_E,true)
	await frames(62)
	check(p.brace>.9 and ui.surveillance.door_state(1)==SurveillanceSystem.Door.OPEN,"door held")
	press(KEY_E,false)
	await frames(60)
	check(ui.surveillance.door_state(1)==SurveillanceSystem.Door.CLOSED,"released handle closes")
	p.player.position=Vector3(1.38,.01,1.96)
	p.yaw=0
	p.pitch=-.62
	await frames(8)
	check(p.focus=="brew","coffee machine ray")
	ui.night.stamina.awake=40.
	var stock=ui.shop_account.inventory.coffee
	await use()
	await frames(95)
	check(p.coffee.visible and not p.busy,"coffee poured")
	await use()
	check(p.held=="brew","cup in hand")
	await p.consume()
	check(ui.shop_account.inventory.coffee==stock-1 and ui.night.stamina.awake>40,"coffee consumed once")
	p.player.position=Vector3(1.71,.01,1.96)
	await frames(8)
	check(p.focus=="eat","sandwich ray")
	ui.night.stamina.full=40.
	stock=ui.shop_account.inventory.food
	await use()
	check(p.held=="eat","sandwich pickup")
	await p.consume()
	check(ui.shop_account.inventory.food==stock-1 and ui.night.stamina.full>40,"food consumed once")
	p.sit()
	await frames(47)
	check(ui.modal_kind=="" and ui.session==session,"same shift restored")
	ui._stand_button.pressed.emit()
	p=ui.modal.get_child(0).patrol
	await frames(58)
	check(not p.coffee.visible and not p.sandwich.visible,"no duplicated supplies on reentry")
	p.station("generator")
	await frames(8)
	check(ui.modal_kind=="generator","existing generator activity")
	ui.room.move_to("room")
	await frames(8)
	check(ui.modal.get_child(0).patrol!=null,"walk resumes after generator")
	ui.room.return_to_desk()
	ui.stop_audio()
	ui.queue_free()
	await frames(6)
	print("PATROL FLOW failures=",errors)
	quit(1 if errors else 0)
