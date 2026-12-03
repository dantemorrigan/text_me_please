class_name CityMapView
extends Control
## Retro 1999 3D tactical city map of Fallsboro (inspired by This Is the Police & Dispatch).
## Synchronizes live with DispatchSession: incoming calls, active cases, moving crews/police,
## street routes, and full CRT static blackout during power outages.

signal close_requested
signal open_case_requested(case_id: String)
signal answer_call_requested
signal open_crew_requested(crew_id: String)
signal open_police_requested

const MAP_SHADER := preload("res://scenes/terminal/city_map.gdshader")
const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")

const HQ_POS := Vector2(0.0, 0.0)
const HORIZONTAL_ROADS := [-6.0, -3.0, 0.0, 3.0, 6.0]
const VERTICAL_ROADS := [-8.0, -4.0, 0.0, 4.0, 8.0]

## Street labels positioned along each avenue/street: [name_ru, world_pos]
const STREETS := [
	["Мейпл-стрит", Vector3(-5.8, 0.08, -6.0)],
	["Сидар-стрит", Vector3(2.2, 0.08, -3.0)],
	["Эш-авеню", Vector3(-6.0, 0.08, 0.0)],
	["Бёрч-стрит", Vector3(-5.8, 0.08, 3.0)],
	["Лейк-роуд", Vector3(-5.5, 0.08, 6.0)],
	["Уэст-стрит", Vector3(-8.0, 0.08, -4.5)],
	["Милл-стрит", Vector3(-4.0, 0.08, -1.5)],
	["Парк-авеню", Vector3(0.0, 0.08, -2.1)],
	["Оук-роуд", Vector3(4.0, 0.08, -1.5)],
	["Гроув-стрит", Vector3(8.0, 0.08, 1.5)],
]

## Every real address ID across Nights 1–4 mapped to exact coordinates on its street:
## id -> {pos: Vector2 (building center), road: Vector2 (curbside road point), size: Vector3, label: String}
const ADDRESS_LAYOUT := {
	"maple-14": {"pos": Vector2(-2.0, -6.95), "road": Vector2(-2.0, -6.0), "size": Vector3(1.5, 1.35, 1.15), "label": "Мейпл-стрит, 14"},
	"ash-6": {"pos": Vector2(-5.9, -0.95), "road": Vector2(-5.9, 0.0), "size": Vector3(1.45, 1.55, 1.1), "label": "Эш-авеню, 6"},
	"ash-27": {"pos": Vector2(5.9, -0.95), "road": Vector2(5.9, 0.0), "size": Vector3(1.55, 1.45, 1.1), "label": "Эш-авеню, 27"},
	"cedar-18": {"pos": Vector2(-2.0, -3.95), "road": Vector2(-2.0, -3.0), "size": Vector3(1.55, 1.65, 1.15), "label": "Сидар-стрит, 18"},
	"cedar-43": {"pos": Vector2(6.0, -3.95), "road": Vector2(6.0, -3.0), "size": Vector3(1.6, 1.4, 1.1), "label": "Сидар-стрит, 43"},
	"mill-9": {"pos": Vector2(-4.95, -4.5), "road": Vector2(-4.0, -4.5), "size": Vector3(1.15, 1.5, 1.5), "label": "Милл-стрит, 9"},
	"mill-17": {"pos": Vector2(-4.95, 1.55), "road": Vector2(-4.0, 1.55), "size": Vector3(1.15, 1.35, 1.45), "label": "Милл-стрит, 17"},
	"birch-19": {"pos": Vector2(-1.9, 3.95), "road": Vector2(-1.9, 3.0), "size": Vector3(1.5, 1.5, 1.1), "label": "Бёрч-стрит, 19"},
	"birch-24": {"pos": Vector2(2.15, 3.95), "road": Vector2(2.15, 3.0), "size": Vector3(1.35, 0.95, 1.1), "label": "Бёрч-стрит, 24"},
	"grove-12": {"pos": Vector2(8.95, -1.5), "road": Vector2(8.0, -1.5), "size": Vector3(1.15, 1.45, 1.45), "label": "Гроув-стрит, 12"},
	"grove-29": {"pos": Vector2(8.95, 4.45), "road": Vector2(8.0, 4.45), "size": Vector3(1.15, 1.6, 1.5), "label": "Гроув-стрит, 29"},
	"west-14": {"pos": Vector2(-8.95, -1.5), "road": Vector2(-8.0, -1.5), "size": Vector3(1.15, 1.4, 1.45), "label": "Уэст-стрит, 14"},
	"west-37": {"pos": Vector2(-8.95, 4.45), "road": Vector2(-8.0, 4.45), "size": Vector3(1.15, 1.75, 1.5), "label": "Уэст-стрит, 37"},
	"oak-25": {"pos": Vector2(4.95, -4.5), "road": Vector2(4.0, -4.5), "size": Vector3(1.15, 1.55, 1.5), "label": "Оук-роуд, 25"},
	"oak-42": {"pos": Vector2(4.95, 4.45), "road": Vector2(4.0, 4.45), "size": Vector3(1.15, 1.45, 1.5), "label": "Оук-роуд, 42"},
	"park-8": {"pos": Vector2(0.95, -4.5), "road": Vector2(0.0, -4.5), "size": Vector3(1.15, 1.65, 1.45), "label": "Парк-авеню, 8"},
	"park-31": {"pos": Vector2(0.95, 4.5), "road": Vector2(0.0, 4.5), "size": Vector3(1.15, 1.5, 1.45), "label": "Парк-авеню, 31"},
	"lake-31": {"pos": Vector2(-2.2, 5.1), "road": Vector2(-2.2, 6.0), "size": Vector3(1.5, 1.25, 1.0), "label": "Лейк-роуд, 31"},
	"lake-58": {"pos": Vector2(6.2, 5.15), "road": Vector2(6.2, 6.0), "size": Vector3(1.3, 0.85, 0.95), "label": "Лейк-роуд, 58"},
}

## Ambient architectural blocks to fill the city grid cleanly without visual clutter
const FILLER_BLOCKS := [
	[Vector2(-6.1, -6.95), Vector3(1.6, 1.15, 1.1)],
	[Vector2(2.0, -6.95), Vector3(1.8, 1.45, 1.1)],
	[Vector2(6.0, -6.95), Vector3(1.5, 1.2, 1.1)],
	[Vector2(-6.2, -4.5), Vector3(1.3, 1.85, 1.4)],
	[Vector2(-2.0, -5.0), Vector3(1.4, 1.1, 1.0)],
	[Vector2(2.2, -4.8), Vector3(1.2, 1.9, 1.3)],
	[Vector2(6.8, -5.0), Vector3(1.3, 1.25, 1.2)],
	[Vector2(-6.0, -2.0), Vector3(1.6, 1.3, 1.1)],
	[Vector2(-2.1, -1.6), Vector3(1.5, 2.05, 1.3)],
	[Vector2(2.1, -1.5), Vector3(1.65, 1.85, 1.25)],
	[Vector2(6.1, -1.6), Vector3(1.45, 1.35, 1.2)],
	[Vector2(-6.2, 1.55), Vector3(1.4, 1.5, 1.3)],
	[Vector2(2.1, 1.45), Vector3(1.5, 1.75, 1.3)],
	[Vector2(5.9, 1.55), Vector3(1.55, 1.45, 1.3)],
	[Vector2(-6.1, 4.45), Vector3(1.5, 1.35, 1.35)],
	[Vector2(-2.1, 1.55), Vector3(0.0, 0.0, 0.0)], # reserved for Central Park
	[Vector2(2.2, 5.1), Vector3(1.2, 1.1, 0.9)],
	[Vector2(-8.95, -4.4), Vector3(1.1, 1.25, 1.4)],
	[Vector2(-8.95, 1.55), Vector3(1.1, 1.55, 1.4)],
	[Vector2(8.95, -4.4), Vector3(1.1, 1.35, 1.4)],
	[Vector2(8.95, 1.55), Vector3(1.1, 1.2, 1.4)],
]

const CREW_COLORS := {
	"Plumbing 01": Color("#48b8d6"),
	"Electric 01": Color("#ebb54b"),
	"Gas 01": Color("#e86f4c"),
}
const CREW_SHORT := {
	"Plumbing 01": "САНТ-01",
	"Electric 01": "ЭЛЕКТР-01",
	"Gas 01": "ГАЗ-01",
}
const COLOR_URGENT := Color("#e84b4e")
const COLOR_ROUTINE := Color("#e8b04b")
const COLOR_RESOLVED := Color("#4fd18c")
const COLOR_POLICE := Color("#5ea2ff")
const COLOR_HQ := Color("#54d89b")
const COLOR_SELECTED := Color("#78e5ff")

var session: DispatchSession
var night: NightOne
var clock_timer: Timer
var notifications: DispatchNotifications
var reboot_recovery_check: Callable

var _viewport: SubViewport
var _viewport_rect: TextureRect
var _map_material: ShaderMaterial
var _camera: Camera3D
var _world_root: Node3D
var _units_root: Node3D
var _routes_root: Node3D

# Camera rig state (smooth damped isometric perspective)
var _cam_target := Vector3(0.0, 0.0, 0.0)
var _cam_goal := Vector3(0.0, 0.0, 0.0)
var _cam_yaw := deg_to_rad(-32.0)
var _cam_yaw_goal := deg_to_rad(-32.0)
var _cam_dist := 18.5
var _cam_dist_goal := 18.5
var _cam_pitch := deg_to_rad(46.0)
var _panning := false
var _orbiting := false
var _drag_last := Vector2.ZERO

# 3D building & beacon registry
var _address_meshes: Dictionary = {} # address_id -> {mat, beacon_ring, beacon_beam, beacon_mat, base_color, pos, size}
var _hq_beacon_mat: StandardMaterial3D
var _unit_nodes: Dictionary = {} # unit_key -> {root, beacon_mat, light_r, light_b, route_mesh, route_mat}

# 2D HUD overlay
var _hud: Control
var _pins_layer: Control
var _street_labels: Array[Dictionary] = [] # [{label, world_pos}]
var _hq_label: Label
var _pin_buttons: Dictionary = {} # key -> {button, world_pos, ring, dot}
var _unit_labels: Dictionary = {} # key -> {panel, text, world_pos}
var _clock_label: Label
var _summary_label: Label
var _quick_bar: HBoxContainer
var _inspector: PanelContainer
var _inspector_body: VBoxContainer
var _outage_overlay: Control
var _outage_amount := 0.0
var _outage_tween: Tween

var _selected_kind := "" # "case", "call", "crew", "police", "hq"
var _selected_id := ""
var _time := 0.0
var _hud_dirty := true
var _was_outage := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_3d_world()
	_build_hud()
	if session != null:
		session.changed.connect(_mark_dirty)
		session.clock_changed.connect(_on_clock_changed)
	if night is NightTwo:
		(night as NightTwo).power_changed.connect(refresh_power)
	set_process(false)
	hide()


func open_map() -> void:
	if visible:
		return
	show()
	_hud_dirty = true
	_was_outage = _is_power_out()
	_outage_amount = 1.0 if _was_outage else 0.0
	_apply_shader_params()
	_update_outage_ui()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)
	# Gentle entrance glide
	_cam_dist = _cam_dist_goal + 2.4
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	_sync_live_state()
	_update_camera(1.0)
	_project_hud()


func close_map() -> void:
	if not visible:
		return
	_panning = false
	_orbiting = false
	set_process(false)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


func refresh_power() -> void:
	var out := _is_power_out()
	if out == _was_outage:
		_apply_shader_params()
		return
	_was_outage = out
	if out:
		_selected_kind = ""
		_selected_id = ""
	if _outage_tween != null and _outage_tween.is_valid():
		_outage_tween.kill()
	if visible:
		_outage_tween = create_tween()
		_outage_tween.tween_method(_set_outage_amount, _outage_amount, 1.0 if out else 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		_set_outage_amount(1.0 if out else 0.0)
	_update_outage_ui()
	_hud_dirty = true


func _set_outage_amount(val: float) -> void:
	_outage_amount = val
	_apply_shader_params()


func _apply_shader_params() -> void:
	if _map_material == null:
		return
	_map_material.set_shader_parameter("outage_amount", _outage_amount)
	_map_material.set_shader_parameter("crt_strength", GameSettings.crt_strength())
	_map_material.set_shader_parameter("soften", 1.0 if GameSettings.soften_scares() else 0.0)


func _is_power_out() -> bool:
	if night is NightTwo and (night as NightTwo).outage:
		return true
	if reboot_recovery_check.is_valid() and bool(reboot_recovery_check.call()):
		return true
	return false


func _mark_dirty() -> void:
	_hud_dirty = true


func _on_clock_changed() -> void:
	if is_instance_valid(_clock_label) and session != null:
		_clock_label.text = "%s  %s" % [session.date, session.time_label()]
	_hud_dirty = true


func _process(delta: float) -> void:
	_time += delta
	var out := _is_power_out()
	if out != _was_outage:
		refresh_power()
	_update_camera(delta)
	if not out:
		if _hud_dirty:
			_hud_dirty = false
			_sync_live_state()
		_animate_world(delta)
		_project_hud()


# --- 3D World Construction ----------------------------------------------------------------

func _build_3d_world() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1152, 648)
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0b1114")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6e848d")
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color("#0c1317")
	env.fog_density = 0.014

	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.near = 0.5
	_camera.far = 90.0
	_camera.environment = env
	_viewport.add_child(_camera)
	_camera.make_current()

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	key_light.light_color = Color("#e8dec8")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	_viewport.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	fill_light.light_color = Color("#5886a3")
	fill_light.light_energy = 0.42
	_viewport.add_child(fill_light)

	_world_root = Node3D.new()
	_viewport.add_child(_world_root)
	_routes_root = Node3D.new()
	_world_root.add_child(_routes_root)
	_units_root = Node3D.new()
	_world_root.add_child(_units_root)

	_build_ground_and_water()
	_build_roads()
	_build_park()
	_build_hq()
	_build_buildings()

	_viewport_rect = TextureRect.new()
	_viewport_rect.texture = _viewport.get_texture()
	_viewport_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewport_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_viewport_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_material = ShaderMaterial.new()
	_map_material.shader = MAP_SHADER
	_viewport_rect.material = _map_material
	add_child(_viewport_rect)
	_viewport_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_viewport)


func _fit_viewport() -> void:
	if not is_instance_valid(_viewport):
		return
	var w := clampi(int(size.x), 640, 1280)
	var h := clampi(int(size.y), 360, 720)
	if _viewport.size != Vector2i(w, h):
		_viewport.size = Vector2i(w, h)


func _mat(color: Color, roughness: float = 0.85, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _box(parent: Node3D, pos: Vector3, box_size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_ground_and_water() -> void:
	# Land mass
	var ground_mat := _mat(Color("#151e22"), 0.96)
	_box(_world_root, Vector3(0.0, -0.15, -0.6), Vector3(26.0, 0.3, 15.6), ground_mat)

	# Fallsboro Lake along southern edge (Z > 7.2)
	var lake_mat := _mat(Color("#0d232e"), 0.25, Color("#133847"), 0.35)
	_box(_world_root, Vector3(0.0, -0.22, 10.6), Vector3(32.0, 0.2, 7.6), lake_mat)
	# Concrete seawall / quay along the lake shore
	var quay_mat := _mat(Color("#3a464a"), 0.9)
	_box(_world_root, Vector3(0.0, -0.02, 7.12), Vector3(26.0, 0.16, 0.28), quay_mat)

	# Subtle tactical coordinate grid
	var grid_mesh := ImmediateMesh.new()
	var grid_mat := StandardMaterial3D.new()
	grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_mat.albedo_color = Color(0.24, 0.36, 0.34, 0.22)
	grid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES, grid_mat)
	for x in range(-12, 13, 2):
		grid_mesh.surface_add_vertex(Vector3(float(x), 0.008, -8.2))
		grid_mesh.surface_add_vertex(Vector3(float(x), 0.008, 7.0))
	for z in range(-8, 8, 2):
		grid_mesh.surface_add_vertex(Vector3(-12.0, 0.008, float(z)))
		grid_mesh.surface_add_vertex(Vector3(12.0, 0.008, float(z)))
	grid_mesh.surface_end()
	var grid_node := MeshInstance3D.new()
	grid_node.mesh = grid_mesh
	_world_root.add_child(grid_node)


func _build_roads() -> void:
	var road_mat := _mat(Color("#202a2e"), 0.92)
	var stripe_mat := _mat(Color("#4c5c58"), 0.9, Color("#4c5c58"), 0.15)
	var curb_mat := _mat(Color("#2b373b"), 0.92)
	for z: float in HORIZONTAL_ROADS:
		var w := 0.82 if is_zero_approx(z) else 0.66
		_box(_world_root, Vector3(0.0, 0.012, z), Vector3(21.0, 0.02, w + 0.14), curb_mat)
		_box(_world_root, Vector3(0.0, 0.018, z), Vector3(21.0, 0.02, w), road_mat)
		_box(_world_root, Vector3(0.0, 0.024, z), Vector3(20.6, 0.01, 0.045), stripe_mat)
	for x: float in VERTICAL_ROADS:
		var w := 0.82 if is_zero_approx(x) else 0.66
		_box(_world_root, Vector3(x, 0.012, 0.0), Vector3(w + 0.14, 0.02, 14.2), curb_mat)
		_box(_world_root, Vector3(x, 0.018, 0.0), Vector3(w, 0.02, 14.2), road_mat)
		_box(_world_root, Vector3(x, 0.024, 0.0), Vector3(0.045, 0.01, 13.8), stripe_mat)


func _build_park() -> void:
	var turf_mat := _mat(Color("#1d3328"), 0.95)
	_box(_world_root, Vector3(-2.0, 0.025, 1.5), Vector3(2.9, 0.05, 2.0), turf_mat)
	var tree_mat := _mat(Color("#274736"), 0.88)
	var trunk_mat := _mat(Color("#3b2f26"), 0.95)
	for offset: Vector2 in [
		Vector2(-2.9, 1.0), Vector2(-2.3, 1.9), Vector2(-1.4, 1.1),
		Vector2(-1.1, 2.0), Vector2(-2.6, 1.6), Vector2(-1.8, 1.5),
	]:
		var trunk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.06
		cm.height = 0.22
		cm.material = trunk_mat
		trunk.mesh = cm
		trunk.position = Vector3(offset.x, 0.14, offset.y)
		_world_root.add_child(trunk)
		var crown := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.22
		cone.height = 0.56
		cone.radial_segments = 6
		cone.material = tree_mat
		crown.mesh = cone
		crown.position = Vector3(offset.x, 0.46, offset.y)
		_world_root.add_child(crown)


func _build_hq() -> void:
	# Fallsboro Municipal Dispatch HQ at (0, 0) corner plaza
	var hq_pos := Vector3(1.15, 0.0, -1.1)
	var base_mat := _mat(Color("#5a6c68"), 0.78, Color("#1f3b32"), 0.25)
	var top_mat := _mat(Color("#768c84"), 0.72, Color("#274d40"), 0.30)
	_box(_world_root, hq_pos + Vector3(0.0, 0.52, 0.0), Vector3(1.55, 1.04, 1.35), base_mat)
	_box(_world_root, hq_pos + Vector3(0.0, 1.24, 0.0), Vector3(1.05, 0.42, 0.92), top_mat)
	# Radio mast + glowing emerald beacon
	var mast_mat := _mat(Color("#9aa8a2"), 0.6)
	_box(_world_root, hq_pos + Vector3(0.22, 1.82, -0.15), Vector3(0.06, 0.76, 0.06), mast_mat)
	_hq_beacon_mat = _mat(COLOR_HQ, 0.2, COLOR_HQ, 2.2)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.10
	sm.height = 0.20
	sm.material = _hq_beacon_mat
	orb.mesh = sm
	orb.position = hq_pos + Vector3(0.22, 2.22, -0.15)
	_world_root.add_child(orb)


func _build_buildings() -> void:
	# Ambient architectural filler blocks (clean muted slate-ivory palette like This Is the Police)
	var filler_palette := [
		Color("#344044"), Color("#3c484c"), Color("#2f3b3f"), Color("#434f52"), Color("#394449"),
	]
	var roof_mat := _mat(Color("#505e60"), 0.85)
	var window_mat := _mat(Color("#e8c87a"), 0.3, Color("#e8c87a"), 1.1)
	for i in range(FILLER_BLOCKS.size()):
		var b: Array = FILLER_BLOCKS[i]
		var bsize: Vector3 = b[1]
		if bsize.y <= 0.01:
			continue
		var pos2: Vector2 = b[0]
		var mat := _mat(filler_palette[i % filler_palette.size()], 0.86)
		_box(_world_root, Vector3(pos2.x, bsize.y * 0.5, pos2.y), bsize, mat)
		_box(_world_root, Vector3(pos2.x, bsize.y + 0.03, pos2.y), Vector3(bsize.x * 0.92, 0.05, bsize.z * 0.92), roof_mat)
		if i % 2 == 0:
			_box(_world_root, Vector3(pos2.x + bsize.x * 0.2, bsize.y * 0.62, pos2.y + bsize.z * 0.51),
				Vector3(0.18, 0.14, 0.03), window_mat)

	# 19 real interactive address buildings with highlight materials + holographic beacon rings
	for address_id: String in ADDRESS_LAYOUT:
		var info: Dictionary = ADDRESS_LAYOUT[address_id]
		var pos2: Vector2 = info.pos
		var bsize: Vector3 = info.size
		var base_col := Color("#4b585c")
		var mat := _mat(base_col, 0.82)
		_box(_world_root, Vector3(pos2.x, bsize.y * 0.5, pos2.y), bsize, mat)
		_box(_world_root, Vector3(pos2.x, bsize.y + 0.03, pos2.y), Vector3(bsize.x * 0.9, 0.05, bsize.z * 0.9), roof_mat)

		# Pulsing 3D beacon ring + subtle vertical light beam (visible when active)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(COLOR_ROUTINE, 0.85)
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.52
		torus.outer_radius = 0.64
		torus.material = bmat
		ring.mesh = torus
		ring.position = Vector3(pos2.x, 0.09, pos2.y)
		ring.hide()
		_world_root.add_child(ring)

		var beam_mat := StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.albedo_color = Color(COLOR_ROUTINE, 0.24)
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.24
		cyl.height = 2.6
		cyl.material = beam_mat
		beam.mesh = cyl
		beam.position = Vector3(pos2.x, bsize.y + 1.3, pos2.y)
		beam.hide()
		_world_root.add_child(beam)

		_address_meshes[address_id] = {
			"mat": mat, "base_color": base_col,
			"ring": ring, "ring_mat": bmat,
			"beam": beam, "beam_mat": beam_mat,
			"pos": pos2, "size": bsize,
			"active": false, "urgent": false, "color": COLOR_ROUTINE,
		}


# --- 2D Tactical HUD ----------------------------------------------------------------------

func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_pins_layer = Control.new()
	_pins_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_pins_layer)
	_pins_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Street name labels (subtle, retro monospace)
	for entry: Array in STREETS:
		var lbl := Label.new()
		lbl.text = L10n.t(entry[0]).to_upper()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", TerminalUI.MONO)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color("#93aba4", 0.72))
		lbl.add_theme_color_override("font_outline_color", Color("#091013", 0.90))
		lbl.add_theme_constant_override("outline_size", 4)
		_pins_layer.add_child(lbl)
		_street_labels.append({"label": lbl, "world_pos": entry[1]})

	# HQ label
	_hq_label = Label.new()
	_hq_label.text = L10n.t("ДИСПЕТЧЕРСКАЯ")
	_hq_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hq_label.add_theme_font_override("font", TerminalUI.MONO)
	_hq_label.add_theme_font_size_override("font_size", 11)
	_hq_label.add_theme_color_override("font_color", COLOR_HQ)
	_hq_label.add_theme_color_override("font_outline_color", Color("#08100d", 0.95))
	_hq_label.add_theme_constant_override("outline_size", 5)
	_pins_layer.add_child(_hq_label)

	# Compact Top Bar
	var top_bar := PanelContainer.new()
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.05, 0.08, 0.09, 0.88)
	top_style.border_color = Color("#39544f")
	top_style.border_width_bottom = 1
	top_style.set_content_margin_all(8)
	top_bar.add_theme_stylebox_override("panel", top_style)
	_hud.add_child(top_bar)
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 44.0

	var top_row := TerminalUI.row(top_bar, 12)
	var title := TerminalUI.label(top_row, L10n.t("КАРТА ФОЛЛСБОРО"), 15, true)
	title.add_theme_font_override("font", TerminalUI.MONO)
	title.add_theme_color_override("font_color", COLOR_HQ)
	_clock_label = TerminalUI.label(top_row, "", 13, false)
	_clock_label.add_theme_font_override("font", TerminalUI.MONO)
	_clock_label.add_theme_color_override("font_color", Color("#b4c6be"))
	_summary_label = TerminalUI.label(top_row, "", 13, false)
	_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_label.add_theme_color_override("font_color", Color("#cfd9d3"))

	var center_btn := TerminalUI.button(top_row, L10n.t("Центр"), _center_camera, "", "", 28)
	center_btn.tooltip_text = L10n.t("Вернуть камеру к диспетчерской")
	var close_btn := TerminalUI.button(top_row, L10n.t("Закрыть"), close_requested.emit, "", "", 28)
	DesktopKeys.tag(close_btn, KEY_M)
	TerminalUI.emphasis(close_btn, TerminalUI.AMBER)

	# Bottom Quick-Jump Strip for active incidents
	var bottom_wrap := MarginContainer.new()
	bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.anchor_left = 0.0
	bottom_wrap.anchor_right = 1.0
	bottom_wrap.anchor_top = 1.0
	bottom_wrap.anchor_bottom = 1.0
	bottom_wrap.offset_top = -48.0
	bottom_wrap.offset_left = 12.0
	bottom_wrap.offset_right = -12.0
	bottom_wrap.offset_bottom = -8.0
	_hud.add_child(bottom_wrap)
	_quick_bar = TerminalUI.row(bottom_wrap, 6)
	_quick_bar.alignment = BoxContainer.ALIGNMENT_CENTER

	# Slide-in Inspector Card (bottom-left, only shown when a pin/unit is selected)
	_inspector = PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.055, 0.085, 0.095, 0.93)
	card_style.border_color = Color("#4a7068")
	card_style.set_border_width_all(1)
	card_style.border_width_top = 2
	card_style.set_content_margin_all(12)
	_inspector.add_theme_stylebox_override("panel", card_style)
	_inspector.anchor_left = 0.0
	_inspector.anchor_top = 1.0
	_inspector.anchor_bottom = 1.0
	_inspector.offset_left = 14.0
	_inspector.offset_right = 330.0
	_inspector.offset_top = -236.0
	_inspector.offset_bottom = -54.0
	_hud.add_child(_inspector)
	_inspector_body = TerminalUI.column(_inspector, 6)
	_inspector.hide()

	# Power Outage Overlay
	_outage_overlay = Control.new()
	_outage_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_outage_overlay)
	_outage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var out_center := CenterContainer.new()
	_outage_overlay.add_child(out_center)
	out_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var out_card := PanelContainer.new()
	var out_style := StyleBoxFlat.new()
	out_style.bg_color = Color(0.06, 0.02, 0.02, 0.90)
	out_style.border_color = Color("#b84042")
	out_style.set_border_width_all(1)
	out_style.border_width_top = 2
	out_style.set_content_margin_all(22)
	out_card.add_theme_stylebox_override("panel", out_style)
	out_card.custom_minimum_size = Vector2(390, 0)
	out_center.add_child(out_card)
	var out_col := TerminalUI.column(out_card, 10)
	var out_title := TerminalUI.label(out_col, L10n.t("НЕТ ПИТАНИЯ · КАРТА НЕДОСТУПНА"), 17, true)
	out_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out_title.add_theme_font_override("font", TerminalUI.MONO)
	out_title.add_theme_color_override("font_color", COLOR_URGENT)
	var out_desc := TerminalUI.wrapped(out_col, L10n.t("Сигнал ГИС-модуля потерян. Восстановите генератор, чтобы вернуть работу карты."), 13)
	out_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out_desc.add_theme_color_override("font_color", Color("#d8b6b6"))
	var out_close := TerminalUI.button(out_col, L10n.t("Закрыть"), close_requested.emit, "", "", 34)
	DesktopKeys.tag(out_close, KEY_M)
	TerminalUI.emphasis(out_close, TerminalUI.RED)
	_outage_overlay.hide()


func _update_outage_ui() -> void:
	var out := _is_power_out()
	if is_instance_valid(_outage_overlay):
		_outage_overlay.visible = out
	if is_instance_valid(_hud):
		_hud.visible = not out


# --- Live Synchronization with DispatchSession --------------------------------------------

func _sync_live_state() -> void:
	if session == null or _is_power_out():
		return
	_clock_label.text = "%s  %s" % [session.date, session.time_label()]

	# 1. Reset all address building highlights
	for addr_id: String in _address_meshes:
		var entry: Dictionary = _address_meshes[addr_id]
		entry.active = false
		entry.urgent = false
		entry.color = COLOR_ROUTINE

	# Clear previous dynamic pins & quick-jump pills
	for key in _pin_buttons:
		var btn: Control = _pin_buttons[key].button
		if is_instance_valid(btn):
			btn.queue_free()
	_pin_buttons.clear()
	TerminalUI.clear(_quick_bar)

	var active_cases := 0
	var active_units := 0

	# 2. Ringing incoming call (not yet answered)
	if not session.call.is_empty() and session.call.get("status", "") == "Ringing":
		var src_id: String = str(session.call.get("source_id", ""))
		var src: Dictionary = session.incoming.get(src_id, {})
		var addr_id: String = str(src.get("reported_address_id", ""))
		if ADDRESS_LAYOUT.has(addr_id):
			active_cases += 1
			_highlight_address(addr_id, COLOR_URGENT, true)
			var caller := str(session.call.get("party", L10n.t("Входящий звонок")))
			_add_pin("call:" + src_id, addr_id, "☎ " + caller, COLOR_URGENT, true, "call", src_id)
			_add_quick_pill("☎ " + caller, COLOR_URGENT, func() -> void: _select("call", src_id, addr_id))

	# 3. Active cases from session.cases
	for record: Dictionary in session.cases:
		var addr_id: String = str(record.get("address_id", ""))
		if not ADDRESS_LAYOUT.has(addr_id):
			continue
		var closed: bool = record.get("status", "") == "Closed"
		var res: String = str(record.get("resolution", ""))
		var has_unread: bool = notifications != null and int(notifications.unread.get("Dispatch", {}).get("case/" + str(record.id), 0)) > 0
		if closed and not has_unread:
			continue
		if not closed:
			active_cases += 1
		var urgent: bool = not closed and (str(record.get("priority", "")) == "urgent" or str(record.get("status", "")) == "Escalated")
		var color := COLOR_RESOLVED if closed else (COLOR_URGENT if urgent else COLOR_ROUTINE)
		if _selected_kind == "case" and _selected_id == str(record.id):
			color = COLOR_SELECTED
		_highlight_address(addr_id, color, urgent or has_unread)
		var label_name := str(record.get("name", ""))
		if label_name.is_empty():
			label_name = str(record.get("address", addr_id))
		var prefix := "● " if has_unread else ("! " if urgent else "")
		_add_pin("case:" + str(record.id), addr_id, prefix + label_name, color, urgent or has_unread, "case", str(record.id))
		if not closed:
			var cid := str(record.id)
			_add_quick_pill(prefix + label_name, color, func() -> void: _select("case", cid, addr_id))

	# 4. Sync 3D moving units (crews + police)
	var seen_units: Dictionary = {}
	for action: Dictionary in session.dispatch_actions:
		var st: String = str(action.get("state", ""))
		if st not in ["en_route", "on_site"]:
			continue
		var addr_id: String = str(action.get("address_id", ""))
		if not ADDRESS_LAYOUT.has(addr_id):
			continue
		var service: String = str(action.get("service", "crew"))
		var responder: String = str(action.get("responder", ""))
		var key := service + ":" + responder
		seen_units[key] = true
		active_units += 1
		_ensure_unit(key, service, responder, addr_id, st, action)

	# Returning crews
	for crew: Dictionary in session.crews:
		var cid: String = str(crew.get("id", ""))
		if crew.get("status", "") == "Returning":
			var key := "crew:" + cid
			if not seen_units.has(key):
				var ret_case: Dictionary = session.case_by_id(str(crew.get("return_case_id", "")))
				var addr_id: String = str(ret_case.get("address_id", ""))
				if ADDRESS_LAYOUT.has(addr_id):
					seen_units[key] = true
					active_units += 1
					_ensure_unit(key, "crew", cid, addr_id, "returning", {})

	# Remove units that are back at HQ / finished
	for key: String in _unit_nodes.keys():
		if not seen_units.has(key):
			var u: Dictionary = _unit_nodes[key]
			if is_instance_valid(u.root):
				u.root.queue_free()
			if is_instance_valid(u.route_mesh):
				u.route_mesh.queue_free()
			_unit_nodes.erase(key)
			if _unit_labels.has(key):
				if is_instance_valid(_unit_labels[key].panel):
					_unit_labels[key].panel.queue_free()
				_unit_labels.erase(key)

	# Apply final building highlight states
	for addr_id: String in _address_meshes:
		var entry: Dictionary = _address_meshes[addr_id]
		var mat: StandardMaterial3D = entry.mat
		if entry.active:
			var col: Color = entry.color
			mat.albedo_color = entry.base_color.lerp(col, 0.55)
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 0.75
			entry.ring.show()
			entry.beam.show()
			entry.ring_mat.albedo_color = Color(col, 0.88)
			entry.beam_mat.albedo_color = Color(col, 0.22)
		else:
			mat.albedo_color = entry.base_color
			mat.emission_enabled = false
			entry.ring.hide()
			entry.beam.hide()

	_summary_label.text = L10n.t("Заявок: %d · На выезде: %d") % [active_cases, active_units]
	_refresh_inspector()


func _highlight_address(addr_id: String, color: Color, urgent: bool) -> void:
	if not _address_meshes.has(addr_id):
		return
	var entry: Dictionary = _address_meshes[addr_id]
	if entry.active and entry.urgent and not urgent:
		return
	entry.active = true
	entry.urgent = urgent
	entry.color = color


func _add_pin(key: String, addr_id: String, caption: String, color: Color, pulse: bool, kind: String, id: String) -> void:
	var info: Dictionary = ADDRESS_LAYOUT[addr_id]
	var pos2: Vector2 = info.pos
	var bsize: Vector3 = info.size
	var world_pos := Vector3(pos2.x, bsize.y + 0.55, pos2.y)

	var btn := Button.new()
	btn.text = caption
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.09, 0.92)
	st.border_color = color
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(2)
	st.content_margin_left = 7
	st.content_margin_right = 7
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	var hover := st.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.16, 0.18, 0.96)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color("#edf4f0"))
	btn.pressed.connect(func() -> void: _select(kind, id, addr_id))
	_pins_layer.add_child(btn)
	_pin_buttons[key] = {"button": btn, "world_pos": world_pos, "pulse": pulse, "color": color}


func _add_quick_pill(caption: String, color: Color, action: Callable) -> void:
	var btn := TerminalUI.button(_quick_bar, caption, action, "", "", 28)
	TerminalUI.emphasis(btn, color)


func _ensure_unit(key: String, service: String, responder: String, addr_id: String, state: String, action: Dictionary) -> void:
	var road_end: Vector2 = ADDRESS_LAYOUT[addr_id].road
	var path: Array[Vector2] = _manhattan_path(HQ_POS, road_end)
	if state == "returning":
		path.reverse()
	var color: Color = COLOR_POLICE if service == "police" else CREW_COLORS.get(responder, COLOR_HQ)

	if not _unit_nodes.has(key):
		var root := Node3D.new()
		_units_root.add_child(root)
		var body_mat := _mat(color, 0.45, color, 0.35)
		var cab_mat := _mat(Color("#dce6e2"), 0.4, Color("#dce6e2"), 0.2)
		_box(root, Vector3(0.0, 0.16, 0.0), Vector3(0.30, 0.22, 0.56), body_mat)
		_box(root, Vector3(0.0, 0.30, -0.06), Vector3(0.24, 0.12, 0.28), cab_mat)
		var light_r: StandardMaterial3D = null
		var light_b: StandardMaterial3D = null
		if service == "police":
			light_r = _mat(COLOR_URGENT, 0.2, COLOR_URGENT, 2.5)
			light_b = _mat(COLOR_POLICE, 0.2, COLOR_POLICE, 2.5)
			_box(root, Vector3(-0.07, 0.39, -0.06), Vector3(0.09, 0.07, 0.08), light_r)
			_box(root, Vector3(0.07, 0.39, -0.06), Vector3(0.09, 0.07, 0.08), light_b)

		var route_mesh := MeshInstance3D.new()
		var route_mat := StandardMaterial3D.new()
		route_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		route_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		route_mat.albedo_color = Color(color, 0.72)
		route_mesh.material_override = route_mat
		_routes_root.add_child(route_mesh)

		_unit_nodes[key] = {
			"root": root, "light_r": light_r, "light_b": light_b,
			"route_mesh": route_mesh, "route_mat": route_mat,
			"service": service, "responder": responder,
		}

		# Unit floating badge
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.04, 0.07, 0.09, 0.90)
		st.border_color = color
		st.set_border_width_all(1)
		st.set_corner_radius_all(2)
		st.content_margin_left = 5
		st.content_margin_right = 5
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st)
		btn.add_theme_font_override("font", TerminalUI.MONO)
		btn.add_theme_font_size_override("font_size", 10)
		btn.add_theme_color_override("font_color", color)
		btn.pressed.connect(func() -> void: _select(service, responder, addr_id))
		_pins_layer.add_child(btn)
		_unit_labels[key] = {"panel": btn, "world_pos": Vector3.ZERO}

	var unit: Dictionary = _unit_nodes[key]
	unit.path = path
	unit.state = state
	unit.addr_id = addr_id
	unit.action = action
	_rebuild_route_mesh(unit.route_mesh, path)


func _rebuild_route_mesh(mesh_node: MeshInstance3D, path: Array[Vector2]) -> void:
	var im := ImmediateMesh.new()
	if path.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var half_w := 0.065
		for i in range(path.size() - 1):
			var a := path[i]
			var b := path[i + 1]
			var dir := (b - a).normalized()
			if dir.length_squared() < 0.001:
				continue
			var n := Vector2(-dir.y, dir.x) * half_w
			var y := 0.042
			var p1 := Vector3(a.x - n.x, y, a.y - n.y)
			var p2 := Vector3(a.x + n.x, y, a.y + n.y)
			var p3 := Vector3(b.x + n.x, y, b.y + n.y)
			var p4 := Vector3(b.x - n.x, y, b.y - n.y)
			im.surface_add_vertex(p1)
			im.surface_add_vertex(p2)
			im.surface_add_vertex(p3)
			im.surface_add_vertex(p1)
			im.surface_add_vertex(p3)
			im.surface_add_vertex(p4)
		im.surface_end()
	mesh_node.mesh = im


func _manhattan_path(start: Vector2, target: Vector2) -> Array[Vector2]:
	var pts: Array[Vector2] = [start]
	# Snap along primary X or Z axis first so vehicles drive strictly on streets
	var on_h := _nearest_axis(target.y, HORIZONTAL_ROADS)
	var on_v := _nearest_axis(target.x, VERTICAL_ROADS)
	var dist_h := absf(target.y - on_h)
	var dist_v := absf(target.x - on_v)
	if dist_h <= dist_v:
		if not is_equal_approx(start.y, on_h):
			pts.append(Vector2(start.x, on_h))
		if not is_equal_approx(pts.back().x, target.x) or not is_equal_approx(pts.back().y, target.y):
			pts.append(Vector2(target.x, on_h))
	else:
		if not is_equal_approx(start.x, on_v):
			pts.append(Vector2(on_v, start.y))
		if not is_equal_approx(pts.back().x, target.x) or not is_equal_approx(pts.back().y, target.y):
			pts.append(Vector2(on_v, target.y))
	if pts.back().distance_to(target) > 0.05:
		pts.append(target)
	return pts


func _nearest_axis(val: float, grid: Array) -> float:
	var best: float = grid[0]
	var best_d := absf(val - best)
	for g: float in grid:
		var d := absf(val - g)
		if d < best_d:
			best_d = d
			best = g
	return best


func _sample_path(path: Array[Vector2], t: float) -> Array:
	if path.size() < 2:
		return [path[0] if not path.is_empty() else Vector2.ZERO, Vector2.RIGHT]
	var total := 0.0
	var segs: Array[float] = []
	for i in range(path.size() - 1):
		var d := path[i].distance_to(path[i + 1])
		segs.append(d)
		total += d
	if total <= 0.001:
		return [path.back(), Vector2.RIGHT]
	var dist := clampf(t, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(segs.size()):
		if acc + segs[i] >= dist or i == segs.size() - 1:
			var local_t := (dist - acc) / maxf(segs[i], 0.001)
			var pos := path[i].lerp(path[i + 1], clampf(local_t, 0.0, 1.0))
			var dir := (path[i + 1] - path[i]).normalized()
			return [pos, dir]
		acc += segs[i]
	return [path.back(), Vector2.RIGHT]


# --- Frame Animations & Camera ------------------------------------------------------------

func _now_float() -> float:
	if session == null:
		return 0.0
	var frac := 0.0
	if is_instance_valid(clock_timer) and not clock_timer.is_stopped() and not clock_timer.paused and clock_timer.wait_time > 0.0:
		frac = clampf(1.0 - clock_timer.time_left / clock_timer.wait_time, 0.0, 0.99)
	return float(session.minute) + frac


func _animate_world(_delta: float) -> void:
	# HQ subtle heartbeat
	if _hq_beacon_mat != null:
		_hq_beacon_mat.emission_energy_multiplier = 1.6 + 0.8 * (0.5 + 0.5 * sin(_time * 2.6))

	# Pulse active address rings & beams
	for addr_id: String in _address_meshes:
		var entry: Dictionary = _address_meshes[addr_id]
		if not entry.active:
			continue
		var speed := 5.2 if entry.urgent else 2.5
		var wave := 0.5 + 0.5 * sin(_time * speed)
		var ring: MeshInstance3D = entry.ring
		var scale_f := 0.88 + 0.42 * wave
		ring.scale = Vector3(scale_f, 1.0, scale_f)
		entry.ring_mat.albedo_color.a = 0.95 - 0.55 * wave
		entry.beam_mat.albedo_color.a = 0.14 + 0.16 * (1.0 - wave)

	# Smoothly move 3D vehicles along street paths
	var now_f := _now_float()
	for key: String in _unit_nodes:
		var u: Dictionary = _unit_nodes[key]
		var st: String = u.state
		var progress := 1.0
		var eta := 0
		if st == "en_route":
			var start_m := float(u.action.get("minute", session.minute))
			var arr_m := float(u.action.get("arrival_minute", start_m + 1.0))
			progress = clampf((now_f - start_m) / maxf(arr_m - start_m, 1.0), 0.0, 1.0)
			eta = maxi(1, int(ceil(arr_m - now_f)))
		elif st == "returning":
			var due := float(session._crew_return_due.get(u.responder, session.minute))
			var total_ret := float(DispatchSession.CREW_RETURN_MINUTES)
			var start_ret := due - total_ret
			progress = clampf((now_f - start_ret) / maxf(total_ret, 1.0), 0.0, 1.0)
			eta = maxi(1, int(ceil(due - now_f)))
		else:
			progress = 1.0

		var sample := _sample_path(u.path, progress)
		var pos2: Vector2 = sample[0]
		var dir2: Vector2 = sample[1]
		var root: Node3D = u.root
		root.position = Vector3(pos2.x, 0.04, pos2.y)
		if dir2.length_squared() > 0.001:
			root.rotation.y = atan2(-dir2.x, -dir2.y)

		# Police flashing lightbar
		if u.light_r != null and u.light_b != null:
			var flash := sin(_time * 14.0) > 0.0
			u.light_r.emission_energy_multiplier = 3.2 if flash else 0.15
			u.light_b.emission_energy_multiplier = 0.15 if flash else 3.2

		if _unit_labels.has(key):
			var short_name: String = L10n.t("ПОЛИЦИЯ") if u.service == "police" else L10n.t(CREW_SHORT.get(u.responder, u.responder))
			var status_txt := L10n.t("На месте") if st == "on_site" else ((L10n.t("На базу") if st == "returning" else L10n.t("В пути")) + " · %dм" % eta)
			(_unit_labels[key].panel as Button).text = "%s · %s" % [short_name, status_txt]
			_unit_labels[key].world_pos = Vector3(pos2.x, 0.65, pos2.y)


func _update_camera(delta: float) -> void:
	var k := clampf(delta * 8.0, 0.0, 1.0)
	_cam_target = _cam_target.lerp(_cam_goal, k)
	_cam_yaw = lerpf(_cam_yaw, _cam_yaw_goal, k)
	_cam_dist = lerpf(_cam_dist, _cam_dist_goal, k)
	var offset := Vector3(
		sin(_cam_yaw) * cos(_cam_pitch),
		sin(_cam_pitch),
		cos(_cam_yaw) * cos(_cam_pitch)
	) * _cam_dist
	_camera.position = _cam_target + offset
	_camera.look_at(_cam_target, Vector3.UP)


func _project_hud() -> void:
	if not is_instance_valid(_camera) or size.x <= 1.0 or size.y <= 1.0:
		return
	var scale_x := size.x / maxf(float(_viewport.size.x), 1.0)
	var scale_y := size.y / maxf(float(_viewport.size.y), 1.0)
	var scale_factor := maxf(scale_x, scale_y)
	var rendered_size := Vector2(_viewport.size) * scale_factor
	var offset := (size - rendered_size) * 0.5

	for entry: Dictionary in _street_labels:
		_place_projected(entry.label, entry.world_pos, scale_factor, offset, Vector2(0.5, 0.5))

	_place_projected(_hq_label, Vector3(1.15, 2.55, -1.1), scale_factor, offset, Vector2(0.5, 1.0))

	for key: String in _pin_buttons:
		var p: Dictionary = _pin_buttons[key]
		var btn: Button = p.button
		_place_projected(btn, p.world_pos, scale_factor, offset, Vector2(0.5, 1.0))
		if p.pulse:
			btn.modulate.a = 0.84 + 0.16 * (0.5 + 0.5 * sin(_time * 4.5))

	for key: String in _unit_labels:
		var ul: Dictionary = _unit_labels[key]
		_place_projected(ul.panel, ul.world_pos, scale_factor, offset, Vector2(0.5, 1.0))


func _place_projected(ctrl: Control, world_pos: Vector3, scale_factor: float, offset: Vector2, pivot: Vector2) -> void:
	if _camera.is_position_behind(world_pos):
		ctrl.hide()
		return
	var vp_pt := _camera.unproject_position(world_pos)
	var screen_pt := vp_pt * scale_factor + offset
	var visible_in_frame := screen_pt.x > -40.0 and screen_pt.x < size.x + 40.0 \
		and screen_pt.y > 42.0 and screen_pt.y < size.y - 46.0
	ctrl.visible = visible_in_frame
	if visible_in_frame:
		var sz := ctrl.get_combined_minimum_size()
		ctrl.size = sz
		ctrl.position = screen_pt - sz * pivot


# --- Selection & Inspector ----------------------------------------------------------------

func _select(kind: String, id: String, addr_id: String) -> void:
	_selected_kind = kind
	_selected_id = id
	if ADDRESS_LAYOUT.has(addr_id):
		var pos2: Vector2 = ADDRESS_LAYOUT[addr_id].pos
		_cam_goal = Vector3(clampf(pos2.x, -7.5, 7.5), 0.0, clampf(pos2.y, -5.5, 5.5))
		_cam_dist_goal = clampf(_cam_dist_goal, 13.0, 16.5)
	_hud_dirty = true


func _center_camera() -> void:
	_cam_goal = Vector3.ZERO
	_cam_yaw_goal = deg_to_rad(-32.0)
	_cam_dist_goal = 18.5
	_selected_kind = ""
	_selected_id = ""
	_refresh_inspector()


func _refresh_inspector() -> void:
	TerminalUI.clear(_inspector_body)
	if _selected_kind.is_empty() or _is_power_out() or session == null:
		_inspector.hide()
		return

	match _selected_kind:
		"call":
			if session.call.is_empty() or session.call.get("status", "") != "Ringing":
				_inspector.hide()
				return
			var src: Dictionary = session.incoming.get(_selected_id, {})
			var title := TerminalUI.label(_inspector_body, str(session.call.get("party", L10n.t("Входящий звонок"))), 15, true)
			title.add_theme_color_override("font_color", COLOR_URGENT)
			TerminalUI.muted(_inspector_body, str(src.get("reported_address", "")), 13)
			TerminalUI.wrapped(_inspector_body, L10n.t("Входящий звонок на линии диспетчера."), 13)
			var btn := TerminalUI.button(_inspector_body, L10n.t("Ответить на звонок"), func() -> void:
				close_requested.emit()
				answer_call_requested.emit()
			, "", "phone", 32)
			TerminalUI.emphasis(btn, COLOR_URGENT)
		"case":
			var record := session.case_by_id(_selected_id)
			if record.is_empty():
				_inspector.hide()
				return
			var title := TerminalUI.label(_inspector_body, str(record.get("name", record.get("id", ""))), 15, true)
			title.add_theme_color_override("font_color", COLOR_SELECTED)
			TerminalUI.muted(_inspector_body, str(record.get("address", "")), 13)
			var issue := str(record.get("issue", ""))
			if not issue.is_empty():
				TerminalUI.wrapped(_inspector_body, issue, 13)
			var crew_id := str(record.get("crew", ""))
			if not crew_id.is_empty():
				TerminalUI.muted(_inspector_body, L10n.t("Бригада: ") + tr(crew_id), 12)
			var actions := TerminalUI.row(_inspector_body, 6)
			var open_btn := TerminalUI.button(actions, L10n.t("Открыть чат"), func() -> void:
				close_requested.emit()
				open_case_requested.emit(_selected_id)
			, "", "chat", 30)
			TerminalUI.emphasis(open_btn, COLOR_HQ)
			if not crew_id.is_empty():
				TerminalUI.button(actions, tr(crew_id), func() -> void:
					close_requested.emit()
					open_crew_requested.emit(crew_id)
				, "", "", 30)
		"crew":
			var crew := session.crew_by_id(_selected_id)
			if crew.is_empty():
				_inspector.hide()
				return
			var title := TerminalUI.label(_inspector_body, tr(_selected_id), 15, true)
			title.add_theme_color_override("font_color", CREW_COLORS.get(_selected_id, COLOR_HQ))
			TerminalUI.muted(_inspector_body, session.crew_status_label(str(crew.get("status", ""))), 13)
			var btn := TerminalUI.button(_inspector_body, L10n.t("Открыть бригаду"), func() -> void:
				close_requested.emit()
				open_crew_requested.emit(_selected_id)
			, "", "", 30)
			TerminalUI.emphasis(btn, CREW_COLORS.get(_selected_id, COLOR_HQ))
		"police":
			var title := TerminalUI.label(_inspector_body, L10n.t("Патруль полиции") + " · " + _selected_id, 15, true)
			title.add_theme_color_override("font_color", COLOR_POLICE)
			var btn := TerminalUI.button(_inspector_body, L10n.t("Линия полиции"), func() -> void:
				close_requested.emit()
				open_police_requested.emit()
			, "", "phone", 30)
			TerminalUI.emphasis(btn, COLOR_POLICE)
		_:
			_inspector.hide()
			return
	_inspector.show()


# --- Camera Mouse & Key Input -------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if _is_power_out():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_panning = mb.pressed
			_drag_last = mb.position
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = mb.pressed
			_drag_last = mb.position
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist_goal = clampf(_cam_dist_goal - 1.6, 11.5, 25.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist_goal = clampf(_cam_dist_goal + 1.6, 11.5, 25.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var delta := mm.position - _drag_last
		_drag_last = mm.position
		if _panning:
			var pan_scale := _cam_dist * 0.0014
			var right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
			var forward := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
			_cam_goal -= right * delta.x * pan_scale
			_cam_goal += forward * delta.y * pan_scale
			_cam_goal.x = clampf(_cam_goal.x, -8.5, 8.5)
			_cam_goal.z = clampf(_cam_goal.z, -6.5, 6.5)
		elif _orbiting:
			_cam_yaw_goal -= delta.x * 0.006
