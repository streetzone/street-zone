extends Node3D

# Street Zone v0.4 - Close Camera, Fixed Road/Mountain Collision, Cinematic Dialogue, Settings HUD & Synth SFX

enum Stance { STAND, CROUCH, PRONE }

var player: CharacterBody3D
var player_col: CollisionShape3D
var char_rig: Node3D
var body_root: Node3D
var head_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D

var camera_pivot: Node3D
var camera: Camera3D
var sun_light: DirectionalLight3D
var world_env_res: Environment

# Movement & Stance
const WALK_SPEED := 5.5
const SPRINT_SPEED := 10.5
const CROUCH_SPEED := 3.0
const PRONE_SPEED := 1.7
const JUMP_VELOCITY := 7.4
const GRAVITY := 19.5

var stance: int = Stance.STAND
var is_sprinting := false
var anim_time := 0.0
var step_sound_timer := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var char_facing_yaw := 0.0

# Settings State
var settings_open := false
var sound_enabled := true
var graphics_level := 1 # 0=LOW, 1=MED, 2=HIGH
var hud_scale_level := 1 # 0=SMALL, 1=NORMAL, 2=LARGE
var cam_sens_level := 1 # 0=LOW, 1=NORMAL, 2=HIGH
var look_sensitivity := 0.0052

# Audio Synth
var sfx_player: AudioStreamPlayer
var sfx_playback: AudioStreamGeneratorPlayback

# Vehicles
var vehicles: Array[Dictionary] = []
var active_vehicle: Dictionary = {}
var is_driving := false
var vehicle_speed := 0.0
var gas_held := false
var brake_held := false
var gas_touch_id := -1
var brake_touch_id := -1

# Partner NPC & Cinematic Dialogue
var partner_node: Node3D
var in_dialogue := false
var dialogue_idx := 0
var dialogue_full_text := ""
var dialogue_char_count := 0.0
var dialogue_type_tick := 0.0
var dialogue_story: Array[Dictionary] = [
	{"speaker": "Partner", "text": "Hey! Ajke Nil Sagar Dwip-er weather ta darun lagche, tai na?"},
	{"speaker": "Partner", "text": "Cholo, amar sathe bike niye Darpan Jheel-er pashe ghure ashi!"},
	{"speaker": "Partner", "text": "R haan, Sagar Bazar-e kichu kaaj kore coins jomio... tarpor amra date-e jabo!"}
]

# Multi-touch state
var joy_touch_id := -1
var joy_center_screen := Vector2.ZERO
var joy_vector := Vector2.ZERO
var look_touch_id := -1
var cam_yaw := 0.0
var cam_pitch := -0.12

# HUD Elements
var hud_root: Control
var hud_label: Label
var joy_bg: Panel
var joy_knob: Panel
var foot_btns_group: Array[Panel] = []
var drive_btns_group: Array[Panel] = []
var btn_jump: Panel
var btn_run: Panel
var btn_crouch: Panel
var btn_prone: Panel
var btn_gas: Panel
var btn_brake: Panel
var btn_horn: Panel
var btn_drive: Panel
var btn_drive_label: Label
var btn_talk: Panel
var btn_settings: Panel

# Cinematic Dialogue UI
var cinema_top_bar: ColorRect
var cinema_bottom_panel: Panel
var cinema_speaker_lbl: Label
var cinema_text_lbl: Label
var cinema_hint_lbl: Label

# Settings Panel UI
var settings_panel: Panel
var set_gfx_btn: Panel
var set_sfx_btn: Panel
var set_hud_btn: Panel
var set_cam_btn: Panel
var set_close_btn: Panel

# Mini-map
var minimap_panel: Panel
var minimap_player_dot: ColorRect
var minimap_bike_dot: ColorRect
var minimap_car_dot: ColorRect
var minimap_partner_dot: ColorRect

const JOY_RADIUS := 72.0


func _ready() -> void:
	_setup_audio()
	_build_environment()
	_build_nil_sagar_dwip()
	_build_vehicles()
	_build_partner_npc()
	_build_player()
	_build_mobile_hud()
	_apply_graphics_setting()


# ==========================================
# Procedural Sound Effects (No external wavs)
# ==========================================
func _setup_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.25
	sfx_player.stream = gen
	sfx_player.volume_db = -6.0
	add_child(sfx_player)
	sfx_player.play()
	sfx_playback = sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _play_tone(freq_start: float, freq_end: float, duration: float, vol: float = 0.25, noise_mix: float = 0.0) -> void:
	if not sound_enabled or sfx_playback == null:
		return
	var rate := 22050.0
	var count := int(rate * duration)
	if sfx_playback.get_frames_available() < count:
		return
	var buf := PackedVector2Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq: float = lerp(freq_start, freq_end, t)
		var env: float = (1.0 - t) * vol
		phase += TAU * freq / rate
		var s: float = sin(phase) * (1.0 - noise_mix) + randf_range(-1.0, 1.0) * noise_mix
		var sample := s * env
		buf[i] = Vector2(sample, sample)
	sfx_playback.push_buffer(buf)


func _sfx_click() -> void:
	_play_tone(640.0, 420.0, 0.045, 0.22)


func _sfx_jump() -> void:
	_play_tone(220.0, 520.0, 0.14, 0.26)


func _sfx_step() -> void:
	_play_tone(120.0, 65.0, 0.045, 0.16, 0.45)


func _sfx_type() -> void:
	_play_tone(780.0, 680.0, 0.018, 0.10)


func _sfx_horn() -> void:
	_play_tone(390.0, 385.0, 0.22, 0.30)


# ==========================================
# World & Environment
# ==========================================
func _build_environment() -> void:
	world_env_res = Environment.new()
	world_env_res.background_mode = Environment.BG_COLOR
	world_env_res.background_color = Color(0.42, 0.69, 0.94)
	world_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env_res.ambient_light_color = Color(0.75, 0.82, 0.92)
	world_env_res.ambient_light_energy = 0.36
	world_env_res.fog_enabled = true
	world_env_res.fog_light_color = Color(0.62, 0.80, 0.94)
	world_env_res.fog_density = 0.0020

	var world_env := WorldEnvironment.new()
	world_env.environment = world_env_res
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-46, 35, 0)
	sun_light.light_color = Color(1.0, 0.96, 0.88)
	sun_light.light_energy = 0.85
	sun_light.shadow_enabled = true
	add_child(sun_light)


func _make_mat(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _make_box_mesh(size: Vector3, pos: Vector3, color: Color, roughness: float = 0.75) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _make_mat(color, roughness)
	return m


func _make_capsule_mesh(radius: float, height: float, pos: Vector3, color: Color, roughness: float = 0.75) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	m.mesh = c
	m.position = pos
	m.material_override = _make_mat(color, roughness)
	return m


func _add_box_static(pos: Vector3, size: Vector3, color: Color, roughness: float = 0.85) -> void:
	var body := StaticBody3D.new()
	body.position = pos

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = _make_mat(color, roughness)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	add_child(body)


func _add_signboard(pos: Vector3, title: String) -> void:
	var lbl := Label3D.new()
	lbl.text = title
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 54
	lbl.modulate = Color(1, 0.98, 0.85)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.08, 0.08, 0.12)
	add_child(lbl)


func _add_house(pos: Vector3, size: Vector3, wall_color: Color, roof_color: Color, label_text: String) -> void:
	_add_box_static(pos, size, wall_color)
	_add_box_static(pos + Vector3(0, size.y * 0.5 + 0.25, 0), Vector3(size.x + 0.9, 0.5, size.z + 0.9), roof_color)
	add_child(_make_box_mesh(Vector3(1.5, 2.5, 0.16), pos + Vector3(0, -size.y * 0.5 + 1.25, size.z * 0.5 + 0.05), Color(0.32, 0.20, 0.12)))
	for x_off in [-size.x * 0.28, size.x * 0.28]:
		add_child(_make_box_mesh(Vector3(1.6, 1.3, 0.16), pos + Vector3(x_off, 0.4, size.z * 0.5 + 0.05), Color(0.18, 0.44, 0.66), 0.2))
	_add_signboard(pos + Vector3(0, size.y * 0.5 + 1.8, 0), label_text)


func _add_tree(pos: Vector3, scale_f: float = 1.0) -> void:
	var trunk := StaticBody3D.new()
	trunk.position = pos
	var t_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22 * scale_f
	cyl.bottom_radius = 0.34 * scale_f
	cyl.height = 2.6 * scale_f
	t_mesh.mesh = cyl
	t_mesh.position.y = 1.3 * scale_f
	t_mesh.material_override = _make_mat(Color(0.38, 0.24, 0.14))
	trunk.add_child(t_mesh)

	var col := CollisionShape3D.new()
	var c_shape := CylinderShape3D.new()
	c_shape.radius = 0.35 * scale_f
	c_shape.height = 2.6 * scale_f
	col.shape = c_shape
	col.position.y = 1.3 * scale_f
	trunk.add_child(col)

	var crown := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.7 * scale_f
	sph.height = 2.8 * scale_f
	crown.mesh = sph
	crown.position.y = 3.2 * scale_f
	crown.material_override = _make_mat(Color(0.14, 0.44, 0.18))
	trunk.add_child(crown)
	add_child(trunk)


func _add_street_lamp(pos: Vector3) -> void:
	add_child(_make_box_mesh(Vector3(0.18, 4.5, 0.18), pos + Vector3(0, 2.25, 0), Color(0.25, 0.27, 0.30), 0.4))
	add_child(_make_box_mesh(Vector3(0.55, 0.22, 0.55), pos + Vector3(0, 4.55, 0), Color(1.0, 0.94, 0.65), 0.1))


func _build_nil_sagar_dwip() -> void:
	# Sea
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(900, 900)
	sea.mesh = sea_mesh
	sea.position = Vector3(0, -1.2, 0)
	sea.material_override = _make_mat(Color(0.07, 0.40, 0.70), 0.2)
	add_child(sea)

	# Continuous smooth island ground & beach (NO raised road curb so vehicles never get stuck!)
	_add_box_static(Vector3(0, -0.75, 0), Vector3(210, 0.5, 210), Color(0.86, 0.77, 0.52))
	_add_box_static(Vector3(0, -0.5, 0), Vector3(185, 1.0, 185), Color(0.22, 0.52, 0.24))

	# Flush visual roads (Mesh only, sits smoothly at y=0.015 on top of flat ground collider)
	var road_ns := MeshInstance3D.new()
	var r_ns_mesh := PlaneMesh.new()
	r_ns_mesh.size = Vector2(11.5, 130.0)
	road_ns.mesh = r_ns_mesh
	road_ns.position = Vector3(0, 0.015, 0)
	road_ns.material_override = _make_mat(Color(0.22, 0.23, 0.26))
	add_child(road_ns)

	var road_ew := MeshInstance3D.new()
	var r_ew_mesh := PlaneMesh.new()
	r_ew_mesh.size = Vector2(150.0, 11.5)
	road_ew.mesh = r_ew_mesh
	road_ew.position = Vector3(0, 0.018, 0)
	road_ew.material_override = _make_mat(Color(0.22, 0.23, 0.26))
	add_child(road_ew)

	# White dashed lane markings
	for i in range(-58, 60, 8):
		if abs(i) > 7:
			add_child(_make_box_mesh(Vector3(0.25, 0.01, 3.2), Vector3(0, 0.024, i), Color(0.92, 0.92, 0.92)))
			add_child(_make_box_mesh(Vector3(3.2, 0.01, 0.25), Vector3(i, 0.024, 0), Color(0.92, 0.92, 0.92)))

	for z_pos in [-40, -20, 20, 40]:
		_add_street_lamp(Vector3(6.6, 0, z_pos))
		_add_street_lamp(Vector3(-6.6, 0, z_pos))

	# Landmarks
	_add_house(Vector3(-16, 2.5, -16), Vector3(10, 5, 10), Color(0.84, 0.74, 0.58), Color(0.55, 0.24, 0.18), "DAS HOME")
	_add_house(Vector3(17, 4.5, -17), Vector3(12, 9, 12), Color(0.88, 0.68, 0.72), Color(0.45, 0.22, 0.32), "PAL VILLA")
	_add_house(Vector3(-17, 2.0, 16), Vector3(12, 4, 8), Color(0.80, 0.28, 0.22), Color(0.92, 0.78, 0.18), "PETROL PUMP")
	_add_house(Vector3(17, 2.5, 16), Vector3(10, 5, 10), Color(0.26, 0.52, 0.74), Color(0.18, 0.32, 0.48), "PHONE SHOP")
	_add_house(Vector3(-34, 2.5, -16), Vector3(12, 5, 10), Color(0.76, 0.58, 0.36), Color(0.45, 0.32, 0.18), "SAGAR BAZAR")
	_add_house(Vector3(36, 3.0, 18), Vector3(14, 6, 10), Color(0.86, 0.80, 0.62), Color(0.24, 0.40, 0.58), "VIDYA PARA")

	# Darpan Jheel (Lake)
	var lake := MeshInstance3D.new()
	var l_mesh := CylinderMesh.new()
	l_mesh.top_radius = 16.0
	l_mesh.bottom_radius = 16.0
	l_mesh.height = 0.06
	lake.mesh = l_mesh
	lake.position = Vector3(-42, 0.02, 38)
	lake.material_override = _make_mat(Color(0.12, 0.56, 0.82), 0.15)
	add_child(lake)
	_add_signboard(Vector3(-42, 3.5, 38), "DARPAN JHEEL")

	# Megh Chuda Pahar (Solid Mountain with exact Trimesh Colliders — cannot clip inside!)
	for layer in [
		{"pos": Vector3(0, 8, -82), "r_bot": 30.0, "r_top": 12.0, "h": 16.0, "col": Color(0.26, 0.42, 0.24)},
		{"pos": Vector3(0, 20, -82), "r_bot": 13.0, "r_top": 2.5, "h": 10.0, "col": Color(0.34, 0.46, 0.30)},
		{"pos": Vector3(22, 6, -76), "r_bot": 18.0, "r_top": 5.0, "h": 12.0, "col": Color(0.28, 0.44, 0.26)},
		{"pos": Vector3(-22, 5.5, -76), "r_bot": 17.0, "r_top": 4.0, "h": 11.0, "col": Color(0.24, 0.40, 0.22)}
	]:
		var m_mesh := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.bottom_radius = layer["r_bot"]
		cone.top_radius = layer["r_top"]
		cone.height = layer["h"]
		m_mesh.mesh = cone
		m_mesh.position = layer["pos"]
		m_mesh.material_override = _make_mat(layer["col"])
		add_child(m_mesh)
		m_mesh.create_trimesh_collision()
	_add_signboard(Vector3(0, 27, -82), "MEGH CHUDA PAHAR")

	# Trees
	var tree_spots: Array[Vector3] = [
		Vector3(-12, 0, -30), Vector3(-26, 0, -30), Vector3(12, 0, -32), Vector3(28, 0, -28),
		Vector3(30, 0, -10), Vector3(32, 0, 8), Vector3(-26, 0, 26), Vector3(-56, 0, 28),
		Vector3(-28, 0, 48), Vector3(-50, 0, 52), Vector3(14, 0, 34), Vector3(28, 0, 38),
		Vector3(-14, 0, 38), Vector3(48, 0, -18), Vector3(-48, 0, -6)
	]
	for t_pos in tree_spots:
		_add_tree(t_pos, 1.0)


func _build_vehicles() -> void:
	# 1. Red Motorbike
	var bike := CharacterBody3D.new()
	bike.position = Vector3(3.4, 0.05, 0)
	bike.floor_max_angle = deg_to_rad(45)
	var bike_col := CollisionShape3D.new()
	var b_shape := CapsuleShape3D.new()
	b_shape.radius = 0.55
	b_shape.height = 1.6
	bike_col.shape = b_shape
	bike_col.position = Vector3(0, 0.65, 0)
	bike.add_child(bike_col)

	bike.add_child(_make_box_mesh(Vector3(0.42, 0.42, 1.65), Vector3(0, 0.62, 0), Color(0.86, 0.14, 0.14), 0.3))
	bike.add_child(_make_box_mesh(Vector3(0.36, 0.18, 0.85), Vector3(0, 0.90, 0.25), Color(0.14, 0.14, 0.16)))
	bike.add_child(_make_box_mesh(Vector3(0.88, 0.1, 0.12), Vector3(0, 1.06, -0.65), Color(0.80, 0.80, 0.85), 0.2))
	bike.add_child(_make_box_mesh(Vector3(0.22, 0.58, 0.58), Vector3(0, 0.30, -0.74), Color(0.10, 0.10, 0.12)))
	bike.add_child(_make_box_mesh(Vector3(0.24, 0.58, 0.58), Vector3(0, 0.30, 0.74), Color(0.10, 0.10, 0.12)))
	bike.add_child(_make_box_mesh(Vector3(0.28, 0.22, 0.12), Vector3(0, 0.85, -0.84), Color(1.0, 0.95, 0.65), 0.1))
	add_child(bike)
	vehicles.append({"node": bike, "name": "Bike", "max_speed": 22.0, "turn_speed": 2.5, "seat_offset": Vector3(0, 0.50, 0.18), "hide_driver": false})

	# 2. Yellow Car / Taxi
	var car := CharacterBody3D.new()
	car.position = Vector3(-3.6, 0.05, -6)
	car.floor_max_angle = deg_to_rad(45)
	var car_col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.9, 1.4, 3.8)
	car_col.shape = c_shape
	car_col.position = Vector3(0, 0.75, 0)
	car.add_child(car_col)

	car.add_child(_make_box_mesh(Vector3(1.95, 0.66, 3.9), Vector3(0, 0.64, 0), Color(0.94, 0.74, 0.12), 0.32))
	car.add_child(_make_box_mesh(Vector3(1.72, 0.66, 2.0), Vector3(0, 1.28, 0.15), Color(0.14, 0.18, 0.24), 0.15))
	car.add_child(_make_box_mesh(Vector3(1.76, 0.12, 1.85), Vector3(0, 1.64, 0.15), Color(0.94, 0.74, 0.12), 0.32))
	car.add_child(_make_box_mesh(Vector3(0.42, 0.22, 0.1), Vector3(-0.62, 0.70, -1.96), Color(1.0, 0.96, 0.72), 0.1))
	car.add_child(_make_box_mesh(Vector3(0.42, 0.22, 0.1), Vector3(0.62, 0.70, -1.96), Color(1.0, 0.96, 0.72), 0.1))
	for wx in [-0.96, 0.96]:
		for wz in [-1.25, 1.25]:
			car.add_child(_make_box_mesh(Vector3(0.28, 0.62, 0.62), Vector3(wx, 0.31, wz), Color(0.10, 0.10, 0.12)))
	add_child(car)
	vehicles.append({"node": car, "name": "Car", "max_speed": 26.0, "turn_speed": 2.0, "seat_offset": Vector3(0, 0.45, 0.1), "hide_driver": true})


func _build_partner_npc() -> void:
	partner_node = Node3D.new()
	partner_node.position = Vector3(13.0, 0.0, -9.5)

	var skin := Color(0.86, 0.68, 0.54)
	var dress := Color(0.85, 0.22, 0.44)
	var hair := Color(0.08, 0.06, 0.06)

	partner_node.add_child(_make_capsule_mesh(0.19, 0.62, Vector3(0, 1.12, 0), dress))
	var skirt := MeshInstance3D.new()
	var s_cone := CylinderMesh.new()
	s_cone.top_radius = 0.20
	s_cone.bottom_radius = 0.32
	s_cone.height = 0.56
	skirt.mesh = s_cone
	skirt.position = Vector3(0, 0.58, 0)
	skirt.material_override = _make_mat(Color(0.74, 0.16, 0.36))
	partner_node.add_child(skirt)

	partner_node.add_child(_make_capsule_mesh(0.065, 0.52, Vector3(-0.26, 1.12, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.065, 0.52, Vector3(0.26, 1.12, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.07, 0.36, Vector3(-0.10, 0.18, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.07, 0.36, Vector3(0.10, 0.18, 0), skin))

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	head.mesh = sph
	head.position = Vector3(0, 1.58, 0)
	head.material_override = _make_mat(skin)
	partner_node.add_child(head)

	var h_cap := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.195
	hs.height = 0.36
	h_cap.mesh = hs
	h_cap.position = Vector3(0, 1.62, 0.04)
	h_cap.material_override = _make_mat(hair)
	partner_node.add_child(h_cap)
	partner_node.add_child(_make_capsule_mesh(0.14, 0.45, Vector3(0, 1.38, 0.14), hair))

	var tag := Label3D.new()
	tag.text = "Partner"
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 40
	tag.modulate = Color(1.0, 0.72, 0.84)
	tag.outline_size = 8
	partner_node.add_child(tag)
	add_child(partner_node)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.0, 8)
	player.floor_max_angle = deg_to_rad(45)

	player_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	player_col.shape = cap
	player_col.position = Vector3(0, 0.88, 0)
	player.add_child(player_col)

	char_rig = Node3D.new()
	player.add_child(char_rig)

	body_root = Node3D.new()
	char_rig.add_child(body_root)

	var skin := Color(0.82, 0.62, 0.46)
	var jacket := Color(0.16, 0.46, 0.86)
	var inner_shirt := Color(0.92, 0.94, 0.98)
	var pants := Color(0.16, 0.20, 0.30)
	var shoes := Color(0.12, 0.12, 0.14)
	var hair := Color(0.10, 0.08, 0.08)

	# Rounded Torso + Collar + Neck (much less boxy!)
	body_root.add_child(_make_capsule_mesh(0.22, 0.62, Vector3(0, 1.12, 0), jacket))
	body_root.add_child(_make_box_mesh(Vector3(0.16, 0.42, 0.28), Vector3(0, 1.12, -0.08), inner_shirt))
	body_root.add_child(_make_capsule_mesh(0.08, 0.20, Vector3(0, 1.44, 0), skin)) # Neck
	body_root.add_child(_make_capsule_mesh(0.20, 0.30, Vector3(0, 0.76, 0), pants)) # Hips

	# Head
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.60, 0)
	body_root.add_child(head_node)

	var head_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.185
	sphere.height = 0.37
	head_mesh.mesh = sphere
	head_mesh.material_override = _make_mat(skin)
	head_node.add_child(head_mesh)

	var hair_m := MeshInstance3D.new()
	var h_sph := SphereMesh.new()
	h_sph.radius = 0.195
	h_sph.height = 0.30
	hair_m.mesh = h_sph
	hair_m.position = Vector3(0, 0.08, 0.03)
	hair_m.material_override = _make_mat(hair)
	head_node.add_child(hair_m)

	# Eyes / Sunglasses facing -Z
	head_node.add_child(_make_box_mesh(Vector3(0.25, 0.06, 0.05), Vector3(0, 0.02, -0.17), Color(0.08, 0.08, 0.10), 0.15))

	# Rounded Arms
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.28, 1.35, 0)
	left_arm.add_child(_make_capsule_mesh(0.075, 0.32, Vector3(0, -0.14, 0), jacket))
	left_arm.add_child(_make_capsule_mesh(0.062, 0.30, Vector3(0, -0.39, 0), skin))
	body_root.add_child(left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.28, 1.35, 0)
	right_arm.add_child(_make_capsule_mesh(0.075, 0.32, Vector3(0, -0.14, 0), jacket))
	right_arm.add_child(_make_capsule_mesh(0.062, 0.30, Vector3(0, -0.39, 0), skin))
	body_root.add_child(right_arm)

	# Rounded Legs + Shoes
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.12, 0.68, 0)
	left_leg.add_child(_make_capsule_mesh(0.088, 0.58, Vector3(0, -0.28, 0), pants))
	left_leg.add_child(_make_box_mesh(Vector3(0.16, 0.11, 0.25), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(left_leg)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.12, 0.68, 0)
	right_leg.add_child(_make_capsule_mesh(0.088, 0.58, Vector3(0, -0.28, 0), pants))
	right_leg.add_child(_make_box_mesh(Vector3(0.16, 0.11, 0.25), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(right_leg)

	# Close GTA/Free Fire Over-the-Shoulder Camera
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.48, 0)
	player.add_child(camera_pivot)

	camera = Camera3D.new()
	camera.fov = 66.0
	camera.position = Vector3(0.42, 0.32, 2.85)
	camera.current = true
	camera_pivot.add_child(camera)

	add_child(player)


# ==========================================
# HUD, Settings & Cinematic Dialogue
# ==========================================
func _make_anchored_btn(text: String, right_margin: float, bottom_margin: float, sz: Vector2, bg_color: Color) -> Panel:
	var panel := Panel.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -(right_margin + sz.x)
	panel.offset_right = -right_margin
	panel.offset_top = -(bottom_margin + sz.y)
	panel.offset_bottom = -bottom_margin
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_corner_radius_all(22)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(1, 1, 1, 0.45)
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)

	hud_root.add_child(panel)
	return panel


func _make_settings_row_btn(parent: Control, text: String, pos: Vector2, sz: Vector2, bg: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(14)
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	p.add_child(l)
	parent.add_child(p)
	return p


func _set_btn_color(panel: Panel, color: Color) -> void:
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style.bg_color = color


func _set_btn_text(panel: Panel, text: String) -> void:
	var lbl := panel.get_child(0) as Label
	if lbl:
		lbl.text = text


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud_root)

	# Settings Button (Top-Left)
	btn_settings = Panel.new()
	btn_settings.position = Vector2(18, 16)
	btn_settings.size = Vector2(126, 48)
	btn_settings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s_st := StyleBoxFlat.new()
	s_st.bg_color = Color(0.10, 0.12, 0.16, 0.78)
	s_st.set_corner_radius_all(14)
	s_st.border_width_left = 2
	s_st.border_width_right = 2
	s_st.border_width_top = 2
	s_st.border_width_bottom = 2
	s_st.border_color = Color(1, 1, 1, 0.4)
	btn_settings.add_theme_stylebox_override("panel", s_st)
	var s_lbl := Label.new()
	s_lbl.text = "SETTINGS"
	s_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_size_override("font_size", 18)
	btn_settings.add_child(s_lbl)
	hud_root.add_child(btn_settings)

	hud_label = Label.new()
	hud_label.position = Vector2(158, 24)
	hud_label.add_theme_font_size_override("font_size", 20)
	hud_label.text = "Street Zone v0.4 | Nil Sagar Dwip"
	hud_root.add_child(hud_label)

	# Mini-Map (Top-Right)
	minimap_panel = Panel.new()
	minimap_panel.anchor_left = 1.0
	minimap_panel.anchor_right = 1.0
	minimap_panel.anchor_top = 0.0
	minimap_panel.anchor_bottom = 0.0
	minimap_panel.offset_left = -156
	minimap_panel.offset_right = -16
	minimap_panel.offset_top = 16
	minimap_panel.offset_bottom = 156
	minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm_style := StyleBoxFlat.new()
	mm_style.bg_color = Color(0.10, 0.28, 0.14, 0.78)
	mm_style.set_corner_radius_all(16)
	mm_style.border_width_left = 2
	mm_style.border_width_right = 2
	mm_style.border_width_top = 2
	mm_style.border_width_bottom = 2
	mm_style.border_color = Color(1, 1, 1, 0.55)
	minimap_panel.add_theme_stylebox_override("panel", mm_style)
	hud_root.add_child(minimap_panel)

	var r_v := ColorRect.new()
	r_v.color = Color(0.25, 0.25, 0.28)
	r_v.position = Vector2(66, 8)
	r_v.size = Vector2(8, 124)
	minimap_panel.add_child(r_v)
	var r_h := ColorRect.new()
	r_h.color = Color(0.25, 0.25, 0.28)
	r_h.position = Vector2(8, 66)
	r_h.size = Vector2(124, 8)
	minimap_panel.add_child(r_h)

	minimap_bike_dot = _make_map_dot(Color(1.0, 0.25, 0.25), 7)
	minimap_car_dot = _make_map_dot(Color(1.0, 0.85, 0.15), 8)
	minimap_partner_dot = _make_map_dot(Color(1.0, 0.45, 0.75), 8)
	minimap_player_dot = _make_map_dot(Color(1.0, 1.0, 1.0), 9)

	# Virtual Joystick (Pinned Bottom-Left)
	joy_bg = Panel.new()
	joy_bg.anchor_left = 0.0
	joy_bg.anchor_right = 0.0
	joy_bg.anchor_top = 1.0
	joy_bg.anchor_bottom = 1.0
	joy_bg.offset_left = 42
	joy_bg.offset_right = 198
	joy_bg.offset_top = -198
	joy_bg.offset_bottom = -42
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var j_style := StyleBoxFlat.new()
	j_style.bg_color = Color(0.1, 0.1, 0.12, 0.42)
	j_style.set_corner_radius_all(78)
	j_style.border_width_left = 2
	j_style.border_width_right = 2
	j_style.border_width_top = 2
	j_style.border_width_bottom = 2
	j_style.border_color = Color(1, 1, 1, 0.45)
	joy_bg.add_theme_stylebox_override("panel", j_style)
	hud_root.add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(60, 60)
	joy_knob.position = Vector2(48, 48)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_style := StyleBoxFlat.new()
	k_style.bg_color = Color(1, 1, 1, 0.90)
	k_style.set_corner_radius_all(30)
	joy_knob.add_theme_stylebox_override("panel", k_style)
	joy_bg.add_child(joy_knob)

	# On-foot Buttons (Pinned Bottom-Right)
	btn_jump = _make_anchored_btn("JUMP", 28, 134, Vector2(104, 104), Color(0.12, 0.14, 0.18, 0.68))
	btn_run = _make_anchored_btn("RUN", 148, 144, Vector2(94, 80), Color(0.12, 0.14, 0.18, 0.68))
	btn_crouch = _make_anchored_btn("SIT", 148, 40, Vector2(94, 80), Color(0.12, 0.14, 0.18, 0.68))
	btn_prone = _make_anchored_btn("LIE", 28, 40, Vector2(104, 80), Color(0.12, 0.14, 0.18, 0.68))
	foot_btns_group = [btn_jump, btn_run, btn_crouch, btn_prone]

	# Driving Pedals + Horn
	btn_gas = _make_anchored_btn("GAS", 28, 40, Vector2(110, 126), Color(0.14, 0.60, 0.24, 0.82))
	btn_brake = _make_anchored_btn("BRAKE", 154, 40, Vector2(100, 92), Color(0.75, 0.20, 0.20, 0.82))
	btn_horn = _make_anchored_btn("HORN", 154, 148, Vector2(100, 62), Color(0.82, 0.56, 0.12, 0.82))
	btn_gas.visible = false
	btn_brake.visible = false
	btn_horn.visible = false
	drive_btns_group = [btn_gas, btn_brake, btn_horn]

	# Context Buttons
	btn_drive = _make_anchored_btn("DRIVE", 36, 256, Vector2(160, 64), Color(0.15, 0.58, 0.25, 0.90))
	btn_drive_label = btn_drive.get_child(0) as Label
	btn_drive.visible = false

	btn_talk = _make_anchored_btn("TALK", 36, 256, Vector2(146, 64), Color(0.85, 0.28, 0.52, 0.92))
	btn_talk.visible = false

	# Cinematic Storytelling Dialogue Overlay (Bottom Cinema Bars + Typewriter)
	cinema_top_bar = ColorRect.new()
	cinema_top_bar.anchor_left = 0.0
	cinema_top_bar.anchor_right = 1.0
	cinema_top_bar.anchor_top = 0.0
	cinema_top_bar.anchor_bottom = 0.0
	cinema_top_bar.offset_bottom = 52
	cinema_top_bar.color = Color(0.0, 0.0, 0.0, 0.88)
	cinema_top_bar.visible = false
	hud_root.add_child(cinema_top_bar)

	cinema_bottom_panel = Panel.new()
	cinema_bottom_panel.anchor_left = 0.05
	cinema_bottom_panel.anchor_right = 0.95
	cinema_bottom_panel.anchor_top = 1.0
	cinema_bottom_panel.anchor_bottom = 1.0
	cinema_bottom_panel.offset_top = -168
	cinema_bottom_panel.offset_bottom = -20
	cinema_bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_st := StyleBoxFlat.new()
	c_st.bg_color = Color(0.05, 0.06, 0.10, 0.90)
	c_st.set_corner_radius_all(18)
	c_st.border_width_left = 2
	c_st.border_width_right = 2
	c_st.border_width_top = 2
	c_st.border_width_bottom = 2
	c_st.border_color = Color(0.95, 0.45, 0.68, 0.75)
	cinema_bottom_panel.add_theme_stylebox_override("panel", c_st)

	cinema_speaker_lbl = Label.new()
	cinema_speaker_lbl.position = Vector2(24, 14)
	cinema_speaker_lbl.add_theme_font_size_override("font_size", 22)
	cinema_speaker_lbl.modulate = Color(1.0, 0.62, 0.80)
	cinema_bottom_panel.add_child(cinema_speaker_lbl)

	cinema_text_lbl = Label.new()
	cinema_text_lbl.position = Vector2(24, 52)
	cinema_text_lbl.size = Vector2(900, 72)
	cinema_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cinema_text_lbl.add_theme_font_size_override("font_size", 24)
	cinema_bottom_panel.add_child(cinema_text_lbl)

	cinema_hint_lbl = Label.new()
	cinema_hint_lbl.anchor_left = 1.0
	cinema_hint_lbl.anchor_right = 1.0
	cinema_hint_lbl.anchor_top = 1.0
	cinema_hint_lbl.anchor_bottom = 1.0
	cinema_hint_lbl.offset_left = -220
	cinema_hint_lbl.offset_right = -20
	cinema_hint_lbl.offset_top = -36
	cinema_hint_lbl.offset_bottom = -10
	cinema_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cinema_hint_lbl.text = "TAP TO CONTINUE >"
	cinema_hint_lbl.modulate = Color(0.85, 0.85, 0.92, 0.85)
	cinema_hint_lbl.add_theme_font_size_override("font_size", 16)
	cinema_bottom_panel.add_child(cinema_hint_lbl)

	cinema_bottom_panel.visible = false
	hud_root.add_child(cinema_bottom_panel)

	# Settings Modal Overlay (Centered)
	settings_panel = Panel.new()
	settings_panel.anchor_left = 0.5
	settings_panel.anchor_right = 0.5
	settings_panel.anchor_top = 0.5
	settings_panel.anchor_bottom = 0.5
	settings_panel.offset_left = -240
	settings_panel.offset_right = 240
	settings_panel.offset_top = -205
	settings_panel.offset_bottom = 205
	settings_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	sp_st.set_corner_radius_all(20)
	sp_st.border_width_left = 2
	sp_st.border_width_right = 2
	sp_st.border_width_top = 2
	sp_st.border_width_bottom = 2
	sp_st.border_color = Color(1, 1, 1, 0.4)
	settings_panel.add_theme_stylebox_override("panel", sp_st)

	var st_title := Label.new()
	st_title.text = "STREET ZONE SETTINGS"
	st_title.position = Vector2(0, 18)
	st_title.size = Vector2(480, 36)
	st_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_title.add_theme_font_size_override("font_size", 24)
	settings_panel.add_child(st_title)

	set_gfx_btn = _make_settings_row_btn(settings_panel, "Graphics: MEDIUM", Vector2(40, 74), Vector2(400, 56), Color(0.18, 0.26, 0.38))
	set_sfx_btn = _make_settings_row_btn(settings_panel, "Sound Effects: ON", Vector2(40, 144), Vector2(400, 56), Color(0.18, 0.36, 0.24))
	set_hud_btn = _make_settings_row_btn(settings_panel, "HUD Size: NORMAL", Vector2(40, 214), Vector2(400, 56), Color(0.24, 0.22, 0.36))
	set_cam_btn = _make_settings_row_btn(settings_panel, "Camera Speed: NORMAL", Vector2(40, 284), Vector2(400, 56), Color(0.28, 0.24, 0.18))
	set_close_btn = _make_settings_row_btn(settings_panel, "CLOSE", Vector2(140, 350), Vector2(200, 46), Color(0.75, 0.22, 0.22))

	settings_panel.visible = false
	hud_root.add_child(settings_panel)


func _make_map_dot(col: Color, sz: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.size = Vector2(sz, sz)
	minimap_panel.add_child(r)
	return r


func _world_to_minimap(world_pos: Vector3) -> Vector2:
	var nx: float = clamp((world_pos.x + 95.0) / 190.0, 0.05, 0.95)
	var nz: float = clamp((world_pos.z + 95.0) / 190.0, 0.05, 0.95)
	return Vector2(nx * 130.0, nz * 130.0)


func _apply_graphics_setting() -> void:
	var names := ["LOW", "MEDIUM", "HIGH"]
	_set_btn_text(set_gfx_btn, "Graphics: " + names[graphics_level])
	if graphics_level == 0:
		sun_light.shadow_enabled = false
		world_env_res.fog_enabled = false
	elif graphics_level == 1:
		sun_light.shadow_enabled = true
		world_env_res.fog_enabled = false
	else:
		sun_light.shadow_enabled = true
		world_env_res.fog_enabled = true


func _apply_hud_scale() -> void:
	var names := ["SMALL", "NORMAL", "LARGE"]
	var scales := [0.85, 1.0, 1.18]
	var sc: float = scales[hud_scale_level]
	_set_btn_text(set_hud_btn, "HUD Size: " + names[hud_scale_level])
	joy_bg.scale = Vector2(sc, sc)
	for b in foot_btns_group:
		b.scale = Vector2(sc, sc)
	for b in drive_btns_group:
		b.scale = Vector2(sc, sc)


func _start_cinematic_dialogue() -> void:
	_sfx_click()
	in_dialogue = true
	dialogue_idx = 0
	joy_vector = Vector2.ZERO
	joy_touch_id = -1
	_load_dialogue_line()
	_set_gameplay_hud_visible(false)
	cinema_top_bar.visible = true
	cinema_bottom_panel.visible = true


func _load_dialogue_line() -> void:
	var item: Dictionary = dialogue_story[dialogue_idx]
	cinema_speaker_lbl.text = str(item["speaker"])
	dialogue_full_text = str(item["text"])
	dialogue_char_count = 0.0
	cinema_text_lbl.text = ""
	cinema_hint_lbl.text = "TAP TO FINISH" if dialogue_idx == dialogue_story.size() - 1 else "TAP TO CONTINUE >"


func _advance_dialogue() -> void:
	if int(dialogue_char_count) < dialogue_full_text.length():
		dialogue_char_count = float(dialogue_full_text.length())
		cinema_text_lbl.text = dialogue_full_text
		return
	_sfx_click()
	dialogue_idx += 1
	if dialogue_idx >= dialogue_story.size():
		in_dialogue = false
		cinema_top_bar.visible = false
		cinema_bottom_panel.visible = false
		_set_gameplay_hud_visible(true)
	else:
		_load_dialogue_line()


func _set_gameplay_hud_visible(vis: bool) -> void:
	joy_bg.visible = vis
	minimap_panel.visible = vis
	btn_settings.visible = vis
	hud_label.visible = vis
	for b in foot_btns_group:
		b.visible = vis and not is_driving
	for b in drive_btns_group:
		b.visible = vis and is_driving
	if not vis:
		btn_talk.visible = false
		btn_drive.visible = false


func _update_button_highlights() -> void:
	_set_btn_color(btn_run, Color(0.90, 0.45, 0.10, 0.88) if is_sprinting else Color(0.12, 0.14, 0.18, 0.68))
	_set_btn_color(btn_crouch, Color(0.10, 0.62, 0.78, 0.88) if stance == Stance.CROUCH else Color(0.12, 0.14, 0.18, 0.68))
	_set_btn_color(btn_prone, Color(0.55, 0.28, 0.82, 0.88) if stance == Stance.PRONE else Color(0.12, 0.14, 0.18, 0.68))


func _set_stance(new_stance: int) -> void:
	stance = new_stance
	if stance != Stance.STAND:
		is_sprinting = false

	var cap := player_col.shape as CapsuleShape3D
	if stance == Stance.STAND:
		cap.height = 1.75
		player_col.position.y = 0.88
	elif stance == Stance.CROUCH:
		cap.height = 1.15
		player_col.position.y = 0.58
	else:
		cap.height = 0.75
		player_col.position.y = 0.38

	_update_button_highlights()


func _trigger_jump() -> void:
	if is_driving:
		return
	if stance != Stance.STAND:
		_set_stance(Stance.STAND)
		_sfx_click()
		return
	jump_buffer_timer = 0.16


func _toggle_drive() -> void:
	_sfx_click()
	if is_driving:
		var v_node: CharacterBody3D = active_vehicle["node"]
		player.global_position = v_node.global_position + v_node.global_transform.basis.x * -2.2 + Vector3(0, 0.4, 0)
		player.velocity = Vector3.ZERO
		player_col.disabled = false
		char_rig.visible = true
		is_driving = false
		active_vehicle = {}
		vehicle_speed = 0.0
		gas_held = false
		brake_held = false
	else:
		var nearest := _find_nearest_vehicle()
		if not nearest.is_empty():
			active_vehicle = nearest
			is_driving = true
			_set_stance(Stance.STAND)
			player_col.disabled = true
			char_rig.visible = not bool(active_vehicle["hide_driver"])
			vehicle_speed = 0.0

	for b in foot_btns_group:
		b.visible = not is_driving
	for b in drive_btns_group:
		b.visible = is_driving


func _find_nearest_vehicle() -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 4.4
	for v in vehicles:
		var v_node: CharacterBody3D = v["node"]
		var d := player.global_position.distance_to(v_node.global_position)
		if d < best_dist:
			best_dist = d
			best = v
	return best


func _hit_btn(panel: Panel, pos: Vector2) -> bool:
	return panel.visible and panel.get_global_rect().has_point(pos)


func _input(event: InputEvent) -> void:
	var vp_w := get_viewport().get_visible_rect().size.x

	if event is InputEventScreenTouch:
		if event.pressed:
			# 1. Cinematic Dialogue tap
			if in_dialogue:
				_advance_dialogue()
				return

			# 2. Settings Modal taps
			if settings_open:
				if _hit_btn(set_gfx_btn, event.position):
					graphics_level = (graphics_level + 1) % 3
					_apply_graphics_setting()
					_sfx_click()
				elif _hit_btn(set_sfx_btn, event.position):
					sound_enabled = not sound_enabled
					_set_btn_text(set_sfx_btn, "Sound Effects: " + ("ON" if sound_enabled else "OFF"))
					_sfx_click()
				elif _hit_btn(set_hud_btn, event.position):
					hud_scale_level = (hud_scale_level + 1) % 3
					_apply_hud_scale()
					_sfx_click()
				elif _hit_btn(set_cam_btn, event.position):
					cam_sens_level = (cam_sens_level + 1) % 3
					var sens_vals := [0.0032, 0.0052, 0.0080]
					var sens_names := ["LOW", "NORMAL", "HIGH"]
					look_sensitivity = sens_vals[cam_sens_level]
					_set_btn_text(set_cam_btn, "Camera Speed: " + sens_names[cam_sens_level])
					_sfx_click()
				elif _hit_btn(set_close_btn, event.position) or not _hit_btn(settings_panel, event.position):
					settings_open = false
					settings_panel.visible = false
					_sfx_click()
				return

			# 3. Open Settings button
			if _hit_btn(btn_settings, event.position):
				settings_open = true
				settings_panel.visible = true
				joy_vector = Vector2.ZERO
				joy_touch_id = -1
				_sfx_click()
				return

			# 4. Context buttons
			if _hit_btn(btn_drive, event.position):
				_toggle_drive()
				return
			if _hit_btn(btn_talk, event.position):
				_start_cinematic_dialogue()
				return

			# 5. Driving vs On-Foot Buttons
			if is_driving:
				if _hit_btn(btn_gas, event.position):
					gas_held = true
					gas_touch_id = event.index
					return
				if _hit_btn(btn_brake, event.position):
					brake_held = true
					brake_touch_id = event.index
					return
				if _hit_btn(btn_horn, event.position):
					_sfx_horn()
					return
			else:
				if _hit_btn(btn_jump, event.position):
					_trigger_jump()
					return
				if _hit_btn(btn_run, event.position):
					if stance != Stance.STAND:
						_set_stance(Stance.STAND)
					is_sprinting = not is_sprinting
					_update_button_highlights()
					_sfx_click()
					return
				if _hit_btn(btn_crouch, event.position):
					_set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)
					_sfx_click()
					return
				if _hit_btn(btn_prone, event.position):
					_set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)
					_sfx_click()
					return

			# 6. Fixed-center Joystick (Left 45%) vs Camera Look (Right 55%)
			if event.position.x < vp_w * 0.45 and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_center_screen = joy_bg.get_global_rect().get_center()
				_update_joystick(event.position)
			elif event.position.x >= vp_w * 0.45 and look_touch_id == -1:
				look_touch_id = event.index
		else:
			if event.index == joy_touch_id:
				joy_touch_id = -1
				joy_vector = Vector2.ZERO
				joy_knob.position = Vector2(48, 48)
			elif event.index == look_touch_id:
				look_touch_id = -1
			if event.index == gas_touch_id:
				gas_held = false
				gas_touch_id = -1
			if event.index == brake_touch_id:
				brake_held = false
				brake_touch_id = -1

	elif event is InputEventScreenDrag:
		if in_dialogue or settings_open:
			return
		if event.index == joy_touch_id:
			_update_joystick(event.position)
		elif event.index == look_touch_id:
			cam_yaw -= event.relative.x * look_sensitivity
			cam_pitch = clamp(cam_pitch - event.relative.y * look_sensitivity, -0.85, 0.35)


func _update_joystick(touch_pos: Vector2) -> void:
	var delta: Vector2 = touch_pos - joy_center_screen
	if delta.length() > JOY_RADIUS:
		delta = delta.normalized() * JOY_RADIUS
	var norm := delta / JOY_RADIUS
	if norm.length() < 0.10:
		joy_vector = Vector2.ZERO
	else:
		joy_vector = norm
	joy_knob.position = Vector2(48, 48) + (norm * 44.0)


func _physics_process(delta: float) -> void:
	if not player:
		return

	# Typewriter effect & Cinematic Close-Up Camera during Dialogue
	if in_dialogue:
		if int(dialogue_char_count) < dialogue_full_text.length():
			dialogue_char_count = min(dialogue_char_count + delta * 36.0, float(dialogue_full_text.length()))
			cinema_text_lbl.text = dialogue_full_text.substr(0, int(dialogue_char_count))
			dialogue_type_tick += delta
			if dialogue_type_tick >= 0.065:
				dialogue_type_tick = 0.0
				_sfx_type()

		var mid: Vector3 = (player.global_position + partner_node.global_position) * 0.5 + Vector3(0, 1.45, 0)
		var dir_to_p: Vector3 = (partner_node.global_position - player.global_position).normalized()
		var side: Vector3 = Vector3(-dir_to_p.z, 0, dir_to_p.x)
		var target_cam_pos: Vector3 = mid + side * 2.1 + Vector3(0, 0.25, 0)
		camera.global_position = camera.global_position.lerp(target_cam_pos, 5.0 * delta)
		camera.look_at(mid, Vector3.UP)
		return

	if settings_open:
		return

	var input_dir := joy_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if is_driving and not active_vehicle.is_empty():
		_process_driving(delta, input_dir)
	else:
		_process_on_foot(delta, input_dir)

	# Context buttons
	if is_driving:
		btn_drive.visible = true
		btn_drive_label.text = "EXIT " + str(active_vehicle["name"]).to_upper()
		btn_talk.visible = false
	else:
		var near := _find_nearest_vehicle()
		if not near.is_empty():
			btn_drive.visible = true
			btn_drive_label.text = "DRIVE " + str(near["name"]).to_upper()
			btn_talk.visible = false
		else:
			btn_drive.visible = false
			var p_dist := player.global_position.distance_to(partner_node.global_position)
			btn_talk.visible = p_dist < 4.5
			if p_dist < 8.0:
				partner_node.look_at(Vector3(player.global_position.x, partner_node.global_position.y, player.global_position.z), Vector3.UP)

	# Close Over-The-Shoulder Camera (On-Foot) vs Follow Camera (Driving)
	var target_pivot_y := 1.48
	var target_cam_local := Vector3(0.42, 0.32, 2.85)
	if is_driving:
		target_pivot_y = 1.60
		target_cam_local = Vector3(0.0, 1.75, 5.4)
	elif stance == Stance.CROUCH:
		target_pivot_y = 1.05
		target_cam_local = Vector3(0.38, 0.25, 2.55)
	elif stance == Stance.PRONE:
		target_pivot_y = 0.58
		target_cam_local = Vector3(0.35, 0.35, 2.40)

	camera_pivot.position.y = lerp(camera_pivot.position.y, target_pivot_y, 10.0 * delta)
	camera_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	camera.position = camera.position.lerp(target_cam_local, 8.0 * delta)
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, 8.0 * delta)

	# Mini-map update
	minimap_player_dot.position = _world_to_minimap(player.global_position)
	minimap_bike_dot.position = _world_to_minimap(vehicles[0]["node"].global_position)
	minimap_car_dot.position = _world_to_minimap(vehicles[1]["node"].global_position)
	minimap_partner_dot.position = _world_to_minimap(partner_node.global_position)

	var mode_txt := "DRIVE" if is_driving else ("PRONE" if stance == Stance.PRONE else ("SIT" if stance == Stance.CROUCH else ("RUN" if is_sprinting else "WALK")))
	hud_label.text = "Street Zone v0.4 | %s | X:%d Z:%d" % [mode_txt, int(player.position.x), int(player.position.z)]


func _process_on_foot(delta: float, input_dir: Vector2) -> void:
	if player.is_on_floor():
		coyote_timer = 0.12
	else:
		coyote_timer = max(coyote_timer - delta, 0.0)
		player.velocity.y -= GRAVITY * delta

	if jump_buffer_timer > 0.0:
		jump_buffer_timer = max(jump_buffer_timer - delta, 0.0)
		if coyote_timer > 0.0:
			player.velocity.y = JUMP_VELOCITY
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			_sfx_jump()

	var speed := WALK_SPEED
	if stance == Stance.CROUCH:
		speed = CROUCH_SPEED
	elif stance == Stance.PRONE:
		speed = PRONE_SPEED
	elif is_sprinting:
		speed = SPRINT_SPEED

	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := cam_basis * Vector3(input_dir.x, 0, input_dir.y)
	var moving := move_dir.length() > 0.08

	if moving:
		move_dir = move_dir.normalized()
		player.velocity.x = move_dir.x * speed
		player.velocity.z = move_dir.z * speed
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		char_facing_yaw = lerp_angle(char_facing_yaw, target_yaw, 12.0 * delta)

		if player.is_on_floor():
			step_sound_timer += delta
			var step_gap := 0.28 if is_sprinting else 0.42
			if step_sound_timer >= step_gap:
				step_sound_timer = 0.0
				_sfx_step()
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, speed * 9.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, speed * 9.0 * delta)

	player.move_and_slide()

	if player.position.y < -4.0:
		player.position = Vector3(0, 2.0, 8)
		player.velocity = Vector3.ZERO

	_animate_character(delta, moving)


func _process_driving(delta: float, input_dir: Vector2) -> void:
	var v_node: CharacterBody3D = active_vehicle["node"]
	var max_spd: float = active_vehicle["max_speed"]
	var turn_spd: float = active_vehicle["turn_speed"]
	var seat: Vector3 = active_vehicle["seat_offset"]

	var throttle := 0.0
	if gas_held:
		throttle = 1.0
	elif brake_held:
		throttle = -0.60
	elif abs(input_dir.y) > 0.18:
		throttle = -input_dir.y

	if abs(throttle) > 0.05:
		vehicle_speed = move_toward(vehicle_speed, throttle * max_spd, 16.0 * delta)
	else:
		vehicle_speed = move_toward(vehicle_speed, 0.0, 10.0 * delta)

	# Smooth steering only when moving (no sideways crabbing!)
	if abs(vehicle_speed) > 0.5 and abs(input_dir.x) > 0.10:
		var steer_dir := 1.0 if vehicle_speed >= 0.0 else -1.0
		v_node.rotation.y -= input_dir.x * turn_spd * delta * steer_dir

	var forward := -v_node.global_transform.basis.z
	v_node.velocity.x = forward.x * vehicle_speed
	v_node.velocity.z = forward.z * vehicle_speed
	if not v_node.is_on_floor():
		v_node.velocity.y -= GRAVITY * delta
	v_node.move_and_slide()

	# Damp speed on wall collision so car doesn't slide sideways
	if v_node.is_on_wall():
		vehicle_speed *= 0.45

	if look_touch_id == -1 and abs(vehicle_speed) > 1.0:
		cam_yaw = lerp_angle(cam_yaw, v_node.rotation.y, 4.0 * delta)

	player.global_position = v_node.global_position + (v_node.global_transform.basis * seat)
	char_facing_yaw = v_node.rotation.y
	char_rig.rotation.y = char_facing_yaw
	body_root.rotation = Vector3.ZERO
	body_root.position = Vector3(0, -0.15, 0)
	left_leg.rotation.x = deg_to_rad(-65)
	right_leg.rotation.x = deg_to_rad(-65)
	left_arm.rotation.x = deg_to_rad(-45)
	right_arm.rotation.x = deg_to_rad(-45)


func _animate_character(delta: float, moving: bool) -> void:
	char_rig.rotation.y = char_facing_yaw

	if stance == Stance.PRONE:
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-86), 10.0 * delta)
		body_root.position.y = lerp(body_root.position.y, 0.18, 10.0 * delta)
		if moving:
			anim_time += delta * 6.5
			left_arm.rotation.x = deg_to_rad(155) + sin(anim_time) * 0.35
			right_arm.rotation.x = deg_to_rad(155) - sin(anim_time) * 0.35
			left_leg.rotation.x = sin(anim_time) * 0.18
			right_leg.rotation.x = -sin(anim_time) * 0.18
		else:
			left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(150), 8.0 * delta)
			right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(150), 8.0 * delta)
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 8.0 * delta)
			right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 8.0 * delta)
		return

	if stance == Stance.CROUCH:
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-18), 10.0 * delta)
		body_root.position.y = lerp(body_root.position.y, -0.35, 10.0 * delta)
		if moving:
			anim_time += delta * 7.5
			left_leg.rotation.x = deg_to_rad(-35) + sin(anim_time) * 0.45
			right_leg.rotation.x = deg_to_rad(-35) - sin(anim_time) * 0.45
			left_arm.rotation.x = -sin(anim_time) * 0.35
			right_arm.rotation.x = sin(anim_time) * 0.35
		else:
			left_leg.rotation.x = lerp(left_leg.rotation.x, deg_to_rad(-42), 10.0 * delta)
			right_leg.rotation.x = lerp(right_leg.rotation.x, deg_to_rad(-42), 10.0 * delta)
			left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-15), 10.0 * delta)
			right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-15), 10.0 * delta)
		return

	body_root.position.y = lerp(body_root.position.y, 0.0, 12.0 * delta)
	if not player.is_on_floor():
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-10), 10.0 * delta)
		left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-110), 10.0 * delta)
		right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-110), 10.0 * delta)
		left_leg.rotation.x = lerp(left_leg.rotation.x, deg_to_rad(-30), 10.0 * delta)
		right_leg.rotation.x = lerp(right_leg.rotation.x, deg_to_rad(25), 10.0 * delta)
	elif moving:
		var freq := 13.5 if is_sprinting else 8.5
		var amp := 0.85 if is_sprinting else 0.50
		var lean := deg_to_rad(-12) if is_sprinting else deg_to_rad(-4)
		anim_time += delta * freq
		body_root.rotation.x = lerp(body_root.rotation.x, lean, 10.0 * delta)
		left_leg.rotation.x = sin(anim_time) * amp
		right_leg.rotation.x = -sin(anim_time) * amp
		left_arm.rotation.x = -sin(anim_time) * amp * 0.85
		right_arm.rotation.x = sin(anim_time) * amp * 0.85
	else:
		body_root.rotation.x = lerp(body_root.rotation.x, 0.0, 10.0 * delta)
		left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 10.0 * delta)
		right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 10.0 * delta)
		left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, 10.0 * delta)
		right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, 10.0 * delta)
