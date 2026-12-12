extends "res://scenes/patrol/operator.gd"

const Door=SurveillanceSystem.Door
const WORDS={
	"monitor":"Сесть за терминал", "desk":"Осмотреть стол", "generator":"Проверить генератор",
	"break_room":"Открыть шкаф с запасами", "lamp":"Настольная лампа", "radio":"Прослушать эфир",
	"brew":"Налить кофе", "eat":"Взять сэндвич", "smoke":"Закурить", "office":"Диспетчерская", "exit":"Улица"
}
var d
var state
var elapsed=0.
var focus=""
var prompt: Label
var title: Label
var note: Label
var tip: Label
var message_time=0.
var held=""
var busy=false
var returning=false
var holding=""
var hit=Vector3.ZERO
var original: Transform3D
var item: Node3D
var last_step=0
var wind_volume=0.
var road: AudioStreamPlayer3D
var next_frame=0.
var dark=false
var held_time=0.
var push_time=0.
var lamp_on=true
var look_zoom=false

func _ready():
	build()
	operator()
	hud()
	traffic()
	wind_volume=d.audio.wind.volume_db
	player.position=state.get("position",Vector3(-1,.02,1.94))
	yaw=state.get("yaw",0.)
	pitch=state.get("pitch",-.16)
	lamp_on=state.get("lamp",true)
	if state.has("position"):
		state.erase("position")
		state.erase("yaw")
		state.erase("pitch")
	else:
		lower=1.
		busy=true
		var stand=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		stand.tween_property(self,"lower",0.,.67)
		stand.tween_callback(func(): busy=false)
	beam.visible=state.get("beam",false)
	coffee.visible=state.get("filled",false)
	coffee.scale.x=1.27 if coffee.visible else 1.
	coffee.scale.z=coffee.scale.x
	coffee.position.y=.142 if coffee.visible else .012
	steam.emitting=coffee.visible
	for door_data in doors:
		if door_state(door_data)==Door.OPEN:
			door_data.angle=1.54
			door_data.goal=1.54
			door_data.leaf.rotation.y=1.54
	player.rotation.y=yaw
	animate_body(0,.01)

func _exit_tree():
	if is_instance_valid(road): road.stop()
	if is_instance_valid(d) and is_instance_valid(d.audio.wind):
		d.audio.wind.volume_db=wind_volume
		d.audio.stop_activity_loop()

func label_at(parent,y,height,fontsize):
	var l=Label.new()
	parent.add_child(l)
	l.anchor_right=1
	l.anchor_top=y
	l.anchor_bottom=y
	l.offset_top=height
	l.offset_bottom=height+30
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",fontsize)
	l.add_theme_color_override("font_color",Color("f6e8c8"))
	l.add_theme_constant_override("outline_size",5)
	l.add_theme_color_override("font_outline_color",Color("091012cc"))
	return l

func hud():
	var overlay=CanvasLayer.new()
	add_child(overlay)
	var fx=ColorRect.new()
	overlay.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.material=ShaderMaterial.new()
	fx.material.shader=preload("res://scenes/patrol/lens.gdshader")
	var dot=ColorRect.new()
	overlay.add_child(dot)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position-=Vector2(2,2)
	dot.size=Vector2(4,4)
	dot.color=Color("f9e9c9cd")
	title=label_at(overlay,0.,18,14)
	prompt=label_at(overlay,.5,29,17)
	note=label_at(overlay,1.,-88,17)
	tip=label_at(overlay,1.,-49,14)

func tell(words):
	message_time=2.4
	note.text=words

func traffic():
	# One short seamless motor / tire bed. Position, pitch and occlusion follow the passing car.
	var data=PackedByteArray()
	var hz=22050
	data.resize(hz*4)
	var low=0.
	var mid=0.
	for i in hz*2:
		var t=float(i)/hz
		var n=rng.randf_range(-1,1)
		low=lerpf(low,n,.042)
		mid=lerpf(mid,n,.31)
		var v=low*1.35+mid*.28+.084*sin(t*TAU*64)+.051*sin(t*TAU*127)
		data.encode_s16(i*2,int(clampf(v,-1,1)*27600))
	var sound=AudioStreamWAV.new()
	sound.mix_rate=hz
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.data=data
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=hz*2
	road=AudioStreamPlayer3D.new()
	car.add_child(road)
	road.stream=sound
	road.bus="Ambience"
	road.unit_size=8
	road.play()

func control(event):
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not returning and pickup==0:
		var amount=.0011 if look_zoom else .00235
		yaw-=event.screen_relative.x*amount
		pitch=clampf(pitch-event.screen_relative.y*amount,-1.51,1.44)
		sway=clampf(sway-event.screen_relative.x*.00026,-.024,.024)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		look_zoom=event.pressed
	if event is InputEventKey and event.physical_keycode==KEY_E and not event.pressed:
		release_handle()
	if busy or d.session.is_ended(): return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if held!="": consume()
		else: act(false)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: act(true)
			KEY_F:
				beam.visible=not beam.visible
				state.beam=beam.visible
				d.audio.activity_cue("latch")
				sway=.022
			KEY_R:
				if held!="": put_back()
			KEY_Q:
				if focus=="office" and player.position.z>0: station("office_door")
			KEY_TAB: sit()

func station(destination):
	if held!="":
		tell("Сначала освободи руку  ·  R")
		return
	state.position=player.position
	state.yaw=yaw
	state.pitch=pitch
	d.room.call_deferred("move_to",destination)

func finish_return():
	if is_inside_tree() and d.modal_kind=="room": d.room.return_to_desk()

func sit():
	if returning: return
	returning=true
	busy=true
	holding=""
	var tw=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self,"lower",1.,.44)
	tw.parallel().tween_property(self,"pitch",-.12,.41)
	tw.parallel().tween_property(self,"grab",0.,.36)
	tw.tween_callback(finish_return)

func trace():
	var from=view.global_position
	var ray=PhysicsRayQueryParameters3D.create(from,from-view.global_basis.z*2.15,3,[player.get_rid()])
	ray.collide_with_areas=true
	var result=get_world_3d().direct_space_state.intersect_ray(ray)
	if result.is_empty(): return ""
	hit=result.position
	return targets.get(result.collider,"")

func door_state(info):
	return d.surveillance.door_state(1 if info.id=="office" else 0)

func besieged():
	return d.night is NightThree and d.night.siege_active

func release_handle():
	if holding!="" and held_time>.42 and not besieged():
		var index=1 if holding=="office" else 0
		if d.surveillance.door_state(index)==Door.OPEN:
			d.surveillance.force_door(index,Door.CLOSED)
	holding=""

func operate_door(info,key):
	held_time=0.
	if info.id=="office" and besieged():
		holding="office" if key else ""
		d.night.push_door()
		return
	var index=1 if info.id=="office" else 0
	if door_state(info)==Door.LOCKED:
		tell("Электрозамок закрыт   ·   управление с терминала")
		d.audio.activity_cue("relay_tick")
		return
	holding=info.id if key else ""
	var opening=door_state(info)!=Door.OPEN
	if opening:
		info.goal=1.54 if info.root.to_local(player.position).z>=0 else -1.54

	d.surveillance.force_door(index,Door.OPEN if opening else Door.CLOSED)
	touch(info.leaf.to_global(Vector3(1.05,1.1,.11)))

func swing_doors(dt):
	if holding!="": held_time+=dt
	for info in doors:
		var open=door_state(info)==Door.OPEN
		if open and is_zero_approx(info.goal): info.goal=1.54
		if not open: info.goal=0.
		var local=info.root.to_local(player.position)
		var near=local.length()<2.4
		if holding==info.id and not near: release_handle()
		var next=move_toward(info.angle,info.goal,dt*2.68)
		var relative=(local-Vector3(-.62,0,0)).rotated(Vector3.UP,-next)
		var distance=Vector2(relative.x-clampf(relative.x,0,1.24),relative.z).length()
		if distance>.338:
			info.angle=next
			info.leaf.rotation.y=next
		if holding==info.id and near:
			contact=info.leaf.to_global(Vector3(.94,1.26,.092))
			if besieged() and info.id=="office":
				push_time-=dt
				if push_time<=0:
					d.night.push_door()
					push_time=.19
					sway=.024
	brace=move_toward(brace,1. if holding!="" and held=="" else 0.,dt*5.)

func touch(point):
	contact=point
	var tw=create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self,"reach",1.,.21)
	tw.tween_interval(.12)
	tw.tween_property(self,"reach",0.,.25)

func act(key):
	match focus:
		"office","exit": operate_door(doors[0 if focus=="office" else 1],key)
		"monitor": sit()
		"desk","generator","break_room": station(focus)
		"lamp":
			touch(hit)
			lamp_on=not lamp_on
			state.lamp=lamp_on
			d.audio.activity_cue("latch")
		"radio":
			touch(hit)
			d.audio.play_cue("radio_squelch")
			tell("Канал 02    /    "+d.session.time_label()+"    /    "+("Входящий вызов" if d.session.call.get("status","")=="Ringing" else "Эфир свободен"))
		"brew":
			if held!="": return
			if coffee.visible: pick("brew",mug)
			else: pour()
		"eat":
			if held=="" and sandwich.visible: pick("eat",sandwich)
		"smoke":
			if held!="" or player.position.x>-13: return
			held="smoke"
			grab=0
			busy=true
			cigarette.show()
			smoke.emitting=true
			d.audio.activity_cue("latch")
			touch(ash.global_position+Vector3.UP)
			var light_up=create_tween().set_trans(Tween.TRANS_SINE)
			light_up.tween_property(self,"grab",1.,.52)
			light_up.tween_callback(func(): busy=false)
		_:
			if held!="": consume()

func pour():
	if dark:
		tell("Нет питания   /   проверь генератор")
		return
	state.local=d.shop_account.local_available("coffee")>0
	if not state.local and d.shop_account.inventory.coffee<=0:
		tell("Кофе закончился   /   проверь запасы")
		return
	busy=true
	touch(hit)
	await get_tree().create_timer(.25).timeout
	stream.show()
	coffee.show()
	d.audio.activity_motion(true,"coffee")
	var tw=create_tween()
	tw.tween_property(coffee,"position:y",.142,1.68)
	await tw.finished
	stream.hide()
	d.audio.activity_motion(false,"coffee")
	coffee.visible=not dark
	state.filled=coffee.visible
	steam.emitting=coffee.visible
	busy=false

func pick(kind,node):
	busy=true
	held=kind
	item=node
	original=item.global_transform
	snack=kind=="eat"
	contact=original.origin
	pickup=1.
	grip.global_transform=original
	item.reparent(grip)
	item.transform=Transform3D.IDENTITY
	var tw=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self,"grab",1.,.32)
	tw.tween_property(self,"pickup",0.,.53)
	await tw.finished
	d.audio.activity_cue("relay_tick")
	busy=false

func put_back():
	if held=="": return
	busy=true
	var tw=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if held=="smoke":
		smoke.emitting=false
	else:
		var delta=original.origin-player.global_position
		var nearby=delta.length()<1.77 and delta.normalized().dot(-view.global_basis.z)>.72
		if nearby:
			contact=original.origin
			tw.tween_property(self,"pickup",1.,.51)
		else:
			tw.tween_property(self,"stow",1.,.36)
	tw.tween_property(self,"grab",0.,.32)
	await tw.finished
	if held=="smoke": cigarette.hide()
	else:
		item.reparent(self)
		item.global_transform=original
	stow=0.
	pickup=0.
	snack=false
	held=""
	busy=false

func consume():
	if busy or held=="": return
	if withdraw>.55 or absf(pitch)>1.05:
		tell("Выпрямись и отойди от стены")
		return
	if held=="smoke" and player.position.x>-13 and player.position.z> -2.8:
		tell("Только на улице")
		return
	var kind=held
	var index=1 if kind=="brew" else 2
	if kind!="smoke" and d.night.stamina[NightOne.SUPPLIES[index].need]>=100:
		tell("Сейчас не хочется")
		return
	busy=true
	var lift=create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(self,"raise",1.,.46)
	await lift.finished
	if kind=="smoke":
		d.audio.activity_cue("breath")
		smoke.emitting=true
		await get_tree().create_timer(.68).timeout
		breath.restart()
	elif d.night.use_supply(index,kind=="brew" and state.get("local",false)):
		if kind=="brew":
			state.filled=false
			steam.emitting=false
			create_tween().tween_property(coffee,"position:y",.012,.47)
		else:
			for slice in sandwich.get_children():
				slice.hide()
				await get_tree().create_timer(.15).timeout
	else:
		tell("Проверь запасы")
	await get_tree().create_timer(.37).timeout
	var down=create_tween().set_trans(Tween.TRANS_SINE)
	down.tween_property(self,"raise",0.,.45)
	await down.finished
	if kind=="smoke":
		busy=false
		return
	if kind=="brew":
		coffee.visible=state.get("filled",false)
		if not coffee.visible: coffee.position.y=.012
	await put_back()
	for slice in sandwich.get_children(): slice.show()

func hints():
	var pos=player.position
	var zone="ДИСПЕТЧЕРСКАЯ" if pos.z>0 else "КОРИДОР   /   CAM 02"
	if pos.x<-13 or pos.z< -2.8: zone="ДВОР   /   CAM 01"
	title.text=d.session.time_label()+"     ·     "+zone
	if d.session.call.get("status","")=="Ringing": title.text+="     /     ВХОДЯЩИЙ ВЫЗОВ"
	if dark: title.text+="     /     НЕТ ПИТАНИЯ"
	if dark or d.room.generator_practice_active():
		title.text+="     /     Генератор слева от стола"
	note.visible=message_time>0
	prompt.text=""
	if focus!="" and not busy and not (held!="" and focus in ["eat","brew","smoke"]):
		var action=WORDS[focus]
		if focus=="eat" and not sandwich.visible: action="Нет сэндвичей"
		if focus=="brew" and coffee.visible: action="Взять кружку"
		if focus in ["office","exit"]:
			var info=doors[0 if focus=="office" else 1]
			action="Открыть  ·  держи E, чтобы придержать" if door_state(info)!=Door.OPEN else "Закрыть"
			if focus=="office":
				if pos.z>0: action+="     Q   Глазок"
				if besieged(): action="Удерживай дверь!"
		prompt.text="[ E ]   "+action
	if held!="":
		tip.text="ЛКМ   "+{"smoke":"Затянуться","eat":"Съесть","brew":"Выпить"}[held]+"      R   "+("Потушить" if held=="smoke" else "Убрать")
	else:
		tip.text="WASD   идти     Shift   быстрее     F   фонарь     ПКМ   присмотреться     Tab   к пульту" if elapsed<10 else "Tab   к пульту"

func _physics_process(dt):
	elapsed+=dt
	message_time-=dt
	if d.session.is_ended():
		if not returning:
			returning=true
			call_deferred("finish_return")
		return
	player.rotation.y=yaw
	var move=Vector3.ZERO
	if not busy and not d._microsleep and (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless"):
		move.x=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		move.z=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var speed=3.94 if Input.is_key_pressed(KEY_SHIFT) else 2.12
	var target=player.basis*move.normalized()*speed
	player.velocity.x=move_toward(player.velocity.x,target.x,dt*16)
	player.velocity.z=move_toward(player.velocity.z,target.z,dt*16)
	player.velocity.y=-2.
	player.move_and_slide()
	var velocity=player.get_real_velocity().length()
	stride=move_toward(stride,minf(1,velocity*.5),dt*6)
	phase+=minf(velocity,4.)*dt*4.44
	if int(phase/PI)!=last_step:
		last_step=int(phase/PI)
		if not d.audio.activity.playing and not busy: d.audio.activity_cue("steps")
	swing_doors(dt)
	animate_body(elapsed,dt)
	view.fov=lerpf(view.fov,49. if look_zoom else 73.,minf(1,dt*9))
	focus=trace()
	hints()
	ambience(dt)

func ambience(dt):
	dark=d.night is NightTwo and d.night.outage
	coffee.scale.x=1.+.27*clampf((coffee.position.y-.012)/.13,0,1)
	coffee.scale.z=coffee.scale.x
	if stream.visible:
		var bottom=.05+coffee.position.y
		stream.position.y=(.34+bottom)*.5
		stream.scale.y=(.34-bottom)/.275
	desk_light.visible=lamp_on and not dark
	bulb.visible=desk_light.visible
	office_tube.visible=not dark
	office_light.visible=not dark
	sandwich.visible=d.shop_account.inventory.food>0 or held=="eat"
	clock_hand.rotation.z=-d.session.minute*TAU/60.
	var bad=fmod(elapsed,7.3)
	flicker.visible=not (bad<.082 or bad>.21 and bad<.29 or bad>4.5 and bad<4.75)
	tube.visible=flicker.visible
	if elapsed>next_frame:
		next_frame=elapsed+.145
		monitor.visible=not dark and d.surveillance.signal_state(1)==SurveillanceSystem.SignalState.ONLINE
		if monitor.visible and player.position.distance_to(monitor.global_position)<5:
			security.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	var pos=player.position
	var outside=pos.x< -13 or pos.z< -2.8
	var exposure=1. if outside else (.34 if pos.z<0 else .0)
	d.audio.wind.volume_db=lerpf(d.audio.wind.volume_db,lerpf(wind_volume,-5.,exposure),dt*3)
	car.position=Vector3(fmod(elapsed*8.4,94.)-44,.01,-14.4)
	road.volume_db=lerpf(-30.,-2.,exposure)
	road.pitch_scale=1.-.104*tanh((car.position.x-pos.x)/4.)
	breath.emitting=outside and fmod(elapsed,4.23)<.73
