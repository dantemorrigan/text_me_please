class_name PantryView
extends Node

enum View { ROOM, COUNTER, CUPBOARD, BREWER }

const MODELS := "res://assets/terminal/room/pantry/"
const FRAME := Vector2i(1008, 630)
const CAMERA_HEIGHT := 6.3
const DISPLAY_JUGS := 3
const DISPLAY_BAGS := 4
const CABINET_JUG_HEIGHT := 0.230
# The bottle's neck sinks into the cooler's collar instead of floating on top of it.
const COOLER_SEAT := 0.95
const BREWER_MUG := Vector3(1.18, 0.0, 1.025)
const MUG_SCALE := 1.4
const MUG_RIM_HEIGHT := 0.167
# Center of the pouring lip in the carafe mesh's local coordinates.
const CARAFE_LIP := Vector3(0.0, 0.370, -0.234)
# Indicator sockets painted on the machine's front panel (power, heating, pour).
const MACHINE_LIGHTS := [Vector3(-0.19, 0.72, 0.532), Vector3(-0.12, 0.72, 0.532), Vector3(-0.05, 0.72, 0.532)]
const MACHINE_LIGHT_COLORS := [Color("#ff5a3c"), Color("#ffb13d"), Color("#4dffa6")]
const LIGHT_OFF := Color("#1a1716")

var _viewport: SubViewport
var _props: Node3D
var _look: Array = []
var _machine: Node3D
var _bottle: Node3D
var _refill_motion: Tween
var _carafe: Node3D
var _carafe_rest := Vector3.ZERO
var _mug: Node3D
var _mug_coffee: MeshInstance3D
var _stream: MeshInstance3D
var _brew_progress := -1.0
var _lights: Array[StandardMaterial3D] = []
var _light_levels: Array = []


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = FRAME
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_HEIGHT
	camera.position.z = 9.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#a5aea1")
	camera.environment.ambient_light_energy = 0.42
	_viewport.add_child(camera)
	camera.make_current()
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	lamp.light_color = Color("#ffe4c7")
	lamp.light_energy = 0.77
	_viewport.add_child(lamp)
	_props = Node3D.new()
	_viewport.add_child(_props)


func show_stock(material: ShaderMaterial, account: ShopAccount, view: View, dark: bool) -> void:
	var machine := account.equipment_status("machine") == "installed"
	var cooler := account.equipment_status("cooler") == "installed"
	var has_water: bool = account.local_loaded.water > 0
	var bags := mini(DISPLAY_BAGS, account.spare_refills("coffee")) if view == View.CUPBOARD else 0
	var jugs := mini(DISPLAY_JUGS, account.spare_refills("water")) if view == View.CUPBOARD else 0
	var next := [view, machine, cooler, has_water, bags, jugs]
	material.set_shader_parameter("pantry_view", int(view) + 1 if machine or cooler or view == View.CUPBOARD else 0)
	material.set_shader_parameter("pantry_replace_thermos", machine and view in [View.ROOM, View.COUNTER])
	material.set_shader_parameter("pantry_cooler", cooler and view != View.BREWER)
	if machine or cooler or view == View.CUPBOARD:
		material.set_shader_parameter("pantry_models", _viewport.get_texture())
	material.set_shader_parameter("dimmed", dark)
	if next == _look:
		return
	_look = next
	if _refill_motion != null and _refill_motion.is_running():
		_refill_motion.kill()
	TerminalUI.clear(_props)
	_machine = null
	_bottle = null
	_carafe = null
	_mug = null
	_mug_coffee = null
	_stream = null
	_brew_progress = -1.0
	_lights.clear()
	_light_levels.clear()
	if view == View.CUPBOARD:
		_place("open_cabinet", Vector2(0.50, 0.87), 0.70, 1.22)
		for index in jugs:
			var bottle := _place("water_jug", Vector2(0.266 + 0.110 * index, 0.807),
				CABINET_JUG_HEIGHT, 0.637, 0.09 - 0.06 * index, 0.61)
			bottle.rotate_z(PI)
			bottle.position.y += CABINET_JUG_HEIGHT * CAMERA_HEIGHT
		for index in bags:
			_place("coffee_bag", Vector2(0.566 + 0.053 * index, 0.803), 0.109, 0.53, 0.08 - 0.09 * index, 0.61)
	elif view == View.BREWER:
		_machine = _place("coffee_machine", Vector2(0.390, 0.847), 0.63, 1.0, -0.19)
		_carafe = _machine.find_child("Carafe", true, false) as Node3D
		if _carafe != null:
			_carafe_rest = _carafe.position
		_build_brewer_mug()
		_build_machine_lights()
	else:
		var close := view == View.COUNTER
		if machine:
			var origin := Vector2(0.322, 0.795) if close else Vector2(0.661, 0.571)
			var height := 0.424 if close else 0.140
			_machine = _place("coffee_machine", origin, height, 1.0, -0.035)
			_build_machine_lights()
			set_machine_lights([1.0 if account.local_available("coffee") > 0 else 0.0, 0.0, 0.0])
		if cooler:
			var origin := Vector2(0.687, 0.770) if close else Vector2(0.769, 0.565)
			var height := 0.282 if close else 0.115
			var dispenser := _place("water_cooler", origin, height, 1.0, 0.05)
			if has_water:
				_bottle = (load(MODELS + "water_jug.glb") as PackedScene).instantiate() as Node3D
				dispenser.add_child(_bottle)
				_bottle.position.y = COOLER_SEAT
	if machine or cooler or view == View.CUPBOARD:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func animate_refill(id: String) -> void:
	if id == "water" and is_instance_valid(_bottle):
		var seat := _bottle.position
		_bottle.position += Vector3(0.07, 0.21, 0.015)
		_bottle.rotation.z = -0.23
		_refill_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_refill_motion.tween_property(_bottle, "position", seat, 0.48)
		_refill_motion.parallel().tween_property(_bottle, "rotation:z", 0.0, 0.38)
	elif id == "coffee" and is_instance_valid(_machine):
		var bag := (load(MODELS + "coffee_bag.glb") as PackedScene).instantiate() as Node3D
		bag.position = Vector3(0.28, 1.06, -0.10)
		bag.scale = Vector3.ONE * 0.51
		_machine.add_child(bag)
		_refill_motion = create_tween().set_trans(Tween.TRANS_SINE)
		_refill_motion.tween_property(bag, "rotation:z", 1.06, 0.32)
		_refill_motion.tween_interval(0.12)
		_refill_motion.tween_property(bag, "position", Vector3(0.48, 0.70, 0.18), 0.25)
		_refill_motion.tween_callback(bag.queue_free)
	else:
		return
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_refill_motion.tween_callback(func() -> void:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	)


func update_brew(progress: float) -> void:
	if not is_instance_valid(_mug_coffee) or is_equal_approx(_brew_progress, progress):
		return
	_brew_progress = progress
	# The complete pour has a visible preparation, steady stream and return phase.
	# It stays deliberately slow enough for the player to read the machine's LEDs.
	var filled := smoothstep(0.60, 0.92, progress)
	_mug_coffee.visible = filled > 0.0
	_mug_coffee.position.y = lerpf(0.025, 0.143, filled)
	var surface_mesh := _mug_coffee.mesh as CylinderMesh
	surface_mesh.top_radius = lerpf(0.070, 0.087, filled)
	surface_mesh.bottom_radius = surface_mesh.top_radius
	if is_instance_valid(_carafe):
		# Slide the carafe out from beneath the housing before lifting and turning it.
		var slide := smoothstep(0.28, 0.50, progress) * (1.0 - smoothstep(0.95, 1.0, progress))
		var lift := smoothstep(0.46, 0.60, progress) * (1.0 - smoothstep(0.92, 0.98, progress))
		var tilt := smoothstep(0.55, 0.64, progress) * (1.0 - smoothstep(0.92, 0.97, progress))
		var carry := _carafe_rest + Vector3(0.58 * lift, 0.17 * lift, 0.74 * slide)
		_carafe.rotation = Vector3(-0.89 * tilt, -1.35 * lift, 0)
		var lip_offset := _carafe.basis * CARAFE_LIP
		var aim := smoothstep(0.58, 0.65, progress) * (1.0 - smoothstep(0.92, 0.97, progress))
		var pouring_height := MUG_RIM_HEIGHT * MUG_SCALE + 0.135
		var over_mug := Vector3(_mug.position.x - lip_offset.x, pouring_height - lip_offset.y, _mug.position.z - lip_offset.z)
		_carafe.position = carry.lerp(over_mug, aim)
		_stream.visible = progress > 0.60 and progress < 0.92
		if _stream.visible:
			var lip := _carafe.transform * CARAFE_LIP
			var surface := _mug.transform * (_mug_coffee.position + Vector3(0, 0.008, 0))
			var axis := lip - surface
			(_stream.mesh as CylinderMesh).height = axis.length()
			_stream.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())), (lip + surface) * 0.5)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Levels from 0 (dark) to 1 (fully lit) for the power, heating and pour lights.
func set_machine_lights(levels: Array) -> void:
	if _lights.is_empty() or levels == _light_levels:
		return
	_light_levels = levels.duplicate()
	for index in _lights.size():
		var level := clampf(float(levels[index]) if index < levels.size() else 0.0, 0.0, 1.0)
		var lit: Color = MACHINE_LIGHT_COLORS[index]
		_lights[index].albedo_color = LIGHT_OFF.lerp(lit, 0.22 + 0.5 * level)
		_lights[index].emission_energy_multiplier = 1.1 * level
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_machine_lights() -> void:
	_lights.clear()
	_light_levels.clear()
	for index in MACHINE_LIGHTS.size():
		var glass := StandardMaterial3D.new()
		glass.roughness = 0.25
		glass.emission_enabled = true
		glass.emission = MACHINE_LIGHT_COLORS[index]
		glass.emission_energy_multiplier = 0.0
		glass.albedo_color = LIGHT_OFF.lerp(MACHINE_LIGHT_COLORS[index], 0.25)
		var dome := SphereMesh.new()
		dome.radius = 0.016
		dome.height = 0.032
		dome.radial_segments = 16
		dome.rings = 8
		var light := _prop_mesh(_machine, dome, glass, MACHINE_LIGHTS[index])
		light.scale.z = 0.45
		_lights.append(glass)


func _build_brewer_mug() -> void:
	_mug = Node3D.new()
	_mug.position = BREWER_MUG
	_mug.scale = Vector3.ONE * MUG_SCALE
	_machine.add_child(_mug)
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("#aaa18e")
	ceramic.roughness = 0.82
	ceramic.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shell := CylinderMesh.new()
	shell.top_radius = 0.095
	shell.bottom_radius = 0.073
	shell.height = MUG_RIM_HEIGHT
	shell.cap_top = false
	_prop_mesh(_mug, shell, ceramic, Vector3(0, 0.085, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.087
	rim.outer_radius = 0.098
	_prop_mesh(_mug, rim, ceramic, Vector3(0, MUG_RIM_HEIGHT, 0))
	var handle := TorusMesh.new()
	handle.inner_radius = 0.038
	handle.outer_radius = 0.052
	_prop_mesh(_mug, handle, ceramic, Vector3(0.111, 0.097, 0)).rotation.x = PI * 0.5
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = Color("#4d250f")
	liquid.roughness = 0.31
	var coffee := CylinderMesh.new()
	coffee.top_radius = 0.081
	coffee.bottom_radius = 0.081
	coffee.height = 0.009
	_mug_coffee = _prop_mesh(_mug, coffee, liquid, Vector3.ZERO)
	_mug_coffee.hide()
	var flow := CylinderMesh.new()
	flow.top_radius = 0.005
	flow.bottom_radius = 0.0035
	_stream = _prop_mesh(_machine, flow, liquid, Vector3.ZERO)
	_stream.hide()


func _prop_mesh(parent: Node3D, mesh: PrimitiveMesh, material: Material, at: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	mesh.material = material
	prop.mesh = mesh
	prop.position = at
	parent.add_child(prop)
	return prop


func _place(id: String, point: Vector2, height: float, model_height: float, yaw: float = 0.0, depth: float = 0.0) -> Node3D:
	var model := (load(MODELS + id + ".glb") as PackedScene).instantiate() as Node3D
	model.position = Vector3((point.x - 0.5) * CAMERA_HEIGHT * float(FRAME.x) / FRAME.y,
		(0.5 - point.y) * CAMERA_HEIGHT, depth)
	model.rotation = Vector3(0.10, yaw, 0.0)
	model.scale = Vector3.ONE * (height * CAMERA_HEIGHT / model_height)
	_props.add_child(model)
	return model
