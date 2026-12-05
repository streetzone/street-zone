extends Node3D

# Street Zone v0.3 - Anchored HUD, Driving Controls, Nil Sagar Dwip Landmarks, Mini-Map & Partner NPC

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
var hud_root: Control
var hud_label: Label

# Movement & Stance
const WALK_SPEED := 5.5
const SPRINT_SPEED := 10.5
const CROUCH_SPEED := 3.0
const PRONE_SPEED := 1.7
const JUMP_VELOCITY := 7.4
const GRAVITY := 19.5
const LOOK_SENSITIVITY := 0.0055

var stance: int = Stance.STAND
var is_sprinting := false
var anim_time := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var char_facing_yaw := 0.0

# Vehicles
var vehicles: Array[Dictionary] = []
var active_vehicle: Dictionary = {}
var is_driving := false
var vehicle_speed := 0.0
var gas_held := false
var brake_held := false
var gas_touch_id := -1
var brake_touch_id := -1

# Partner NPC
var partner_node: Node3D
var partner_dialog_idx := 0
var partner_lines: Array[String] = [
	"Partner: Hey! Nil Sagar Dwip-e ghurte beriecho naki?",
	"Partner: Cholo, bike niye Darpan Jheel-er pashe jai!",
	"Partner: Sagar Bazar-e kichu kaaj kore coins jomao, tarpor date-e jabo!"
]

# Multi-touch state
var joy_touch_id := -1
var joy_origin := Vector2.ZERO
var joy_vector := Vector2.ZERO
var look_touch_id := -1
var cam_yaw := 0.0
var cam_pitch := -0.30

# HUD controls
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
var btn_drive: Panel
var btn_drive_label: Label
var btn_talk: Panel
var dialog_box: Panel
var dialog_label: Label
var dialog_timer := 0.0

# Mini-map
var minimap_panel: Panel
var minimap_player_dot: ColorRect
var minimap_bike_dot: ColorRect
var minimap_car_dot: ColorRect
var minimap_partner_dot: ColorRect

const JOY_RADIUS := 75.0


func _ready() -> void:
	_build_environment()
	_build_nil_sagar_dwip()
	_build_vehicles()
	_build_partner_npc()
	_build_player()
	_build_mobile_hud()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.69, 0.94)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.92)
	env.ambient_light_energy = 0.36
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.80, 0.94)
	env.fog_density = 0.0022

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 35, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	add_child(sun)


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
	lbl.font_size = 56
	lbl.modulate = Color(1, 0.98, 0.85)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.08, 0.08, 0.12)
	add_child(lbl)


func _add_house(pos: Vector3, size: Vector3, wall_color: Color, roof_color: Color, label_text: String) -> void:
	_add_box_static(pos, size, wall_color)
	_add_box_static(pos + Vector3(0, size.y * 0.5 + 0.25, 0), Vector3(size.x + 0.9, 0.5, size.z + 0.9), roof_color)

	# Door
	add_child(_make_box_mesh(Vector3(1.5, 2.5, 0.16), pos + Vector3(0, -size.y * 0.5 + 1.25, size.z * 0.5 + 0.05), Color(0.32, 0.20, 0.12)))
	# Windows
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
	# Sea surrounding Nil Sagar Dwip
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(900, 900)
	sea.mesh = sea_mesh
	sea.position = Vector3(0, -1.2, 0)
	sea.material_override = _make_mat(Color(0.07, 0.40, 0.70), 0.2)
	add_child(sea)

	# Surjasto Saikat (Sandy Beach) & Island Terrain
	_add_box_static(Vector3(0, -0.75, 0), Vector3(190, 0.5, 190), Color(0.86, 0.77, 0.52))
	_add_box_static(Vector3(0, -0.5, 0), Vector3(165, 1.0, 165), Color(0.22, 0.52, 0.24))

	# Main Cross Roads (Sagar Bazar)
	_add_box_static(Vector3(0, 0.02, 0), Vector3(11, 0.06, 145), Color(0.22, 0.23, 0.26))
	_add_box_static(Vector3(0, 0.02, 0), Vector3(145, 0.06, 11), Color(0.22, 0.23, 0.26))

	# Road white lane markings
	for i in range(-65, 66, 8):
		if abs(i) > 7:
			add_child(_make_box_mesh(Vector3(0.25, 0.02, 3.2), Vector3(0, 0.06, i), Color(0.92, 0.92, 0.92)))
			add_child(_make_box_mesh(Vector3(3.2, 0.02, 0.25), Vector3(i, 0.06, 0), Color(0.92, 0.92, 0.92)))

	# Street lamps along the road
	for z_pos in [-40, -20, 20, 40]:
		_add_street_lamp(Vector3(6.2, 0, z_pos))
		_add_street_lamp(Vector3(-6.2, 0, z_pos))

	# Landmarks from GDD
	_add_house(Vector3(-16, 2.5, -16), Vector3(10, 5, 10), Color(0.84, 0.74, 0.58), Color(0.55, 0.24, 0.18), "DAS HOME")
	_add_house(Vector3(17, 4.5, -17), Vector3(12, 9, 12), Color(0.88, 0.68, 0.72), Color(0.45, 0.22, 0.32), "PAL VILLA")
	_add_house(Vector3(-17, 2.0, 16), Vector3(12, 4, 8), Color(0.80, 0.28, 0.22), Color(0.92, 0.78, 0.18), "PETROL PUMP")
	_add_house(Vector3(17, 2.5, 16), Vector3(10, 5, 10), Color(0.26, 0.52, 0.74), Color(0.18, 0.32, 0.48), "PHONE SHOP")
	_add_house(Vector3(-34, 2.5, -16), Vector3(12, 5, 10), Color(0.76, 0.58, 0.36), Color(0.45, 0.32, 0.18), "SAGAR BAZAR")
	_add_house(Vector3(36, 3.0, 18), Vector3(14, 6, 10), Color(0.86, 0.80, 0.62), Color(0.24, 0.40, 0.58), "VIDYA PARA")

	# Darpan Jheel (Lake) + Shapla Udyan (Garden)
	var lake := MeshInstance3D.new()
	var l_mesh := CylinderMesh.new()
	l_mesh.top_radius = 16.0
	l_mesh.bottom_radius = 16.0
	l_mesh.height = 0.12
	lake.mesh = l_mesh
	lake.position = Vector3(-42, 0.04, 38)
	lake.material_override = _make_mat(Color(0.12, 0.56, 0.82), 0.15)
	add_child(lake)
	_add_signboard(Vector3(-42, 3.5, 38), "DARPAN JHEEL")

	# Megh Chuda Pahar (Layered conical mountain in the North)
	for layer in [
		{"pos": Vector3(0, 7, -64), "r_bot": 28.0, "r_top": 12.0, "h": 14.0, "col": Color(0.26, 0.42, 0.24)},
		{"pos": Vector3(0, 18, -64), "r_bot": 13.0, "r_top": 3.0, "h": 10.0, "col": Color(0.34, 0.46, 0.30)},
		{"pos": Vector3(18, 6, -60), "r_bot": 18.0, "r_top": 5.0, "h": 12.0, "col": Color(0.28, 0.44, 0.26)},
		{"pos": Vector3(-19, 5.5, -58), "r_bot": 17.0, "r_top": 4.0, "h": 11.0, "col": Color(0.24, 0.40, 0.22)}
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
	_add_signboard(Vector3(0, 25, -64), "MEGH CHUDA PAHAR")

	# Trees around the island & Shapla Udyan
	var tree_spots: Array[Vector3] = [
		Vector3(-10, 0, -28), Vector3(-24, 0, -28), Vector3(10, 0, -30), Vector3(28, 0, -28),
		Vector3(30, 0, -10), Vector3(32, 0, 8), Vector3(-26, 0, 26), Vector3(-56, 0, 28),
		Vector3(-28, 0, 48), Vector3(-50, 0, 52), Vector3(14, 0, 34), Vector3(28, 0, 38),
		Vector3(-14, 0, 38), Vector3(48, 0, -18), Vector3(-48, 0, -6)
	]
	for t_pos in tree_spots:
		_add_tree(t_pos, 1.0)


func _build_vehicles() -> void:
	# 1. Red Motorbike
	var bike := CharacterBody3D.new()
	bike.position = Vector3(3.4, 0.1, 0)
	var bike_col := CollisionShape3D.new()
	var b_shape := BoxShape3D.new()
	b_shape.size = Vector3(0.8, 1.0, 2.2)
	bike_col.shape = b_shape
	bike_col.position = Vector3(0, 0.55, 0)
	bike.add_child(bike_col)

	bike.add_child(_make_box_mesh(Vector3(0.45, 0.45, 1.65), Vector3(0, 0.65, 0), Color(0.86, 0.14, 0.14), 0.3))
	bike.add_child(_make_box_mesh(Vector3(0.36, 0.18, 0.85), Vector3(0, 0.92, 0.25), Color(0.14, 0.14, 0.16)))
	bike.add_child(_make_box_mesh(Vector3(0.88, 0.1, 0.12), Vector3(0, 1.08, -0.65), Color(0.80, 0.80, 0.85), 0.2))
	bike.add_child(_make_box_mesh(Vector3(0.24, 0.58, 0.58), Vector3(0, 0.32, -0.74), Color(0.10, 0.10, 0.12)))
	bike.add_child(_make_box_mesh(Vector3(0.26, 0.58, 0.58), Vector3(0, 0.32, 0.74), Color(0.10, 0.10, 0.12)))
	bike.add_child(_make_box_mesh(Vector3(0.28, 0.22, 0.12), Vector3(0, 0.85, -0.84), Color(1.0, 0.95, 0.65), 0.1)) # Headlight
	add_child(bike)
	vehicles.append({"node": bike, "name": "Bike", "max_speed": 20.0, "turn_speed": 2.6, "seat_offset": Vector3(0, 0.52, 0.18), "hide_driver": false})

	# 2. Yellow Car / Taxi
	var car := CharacterBody3D.new()
	car.position = Vector3(-3.6, 0.1, -6)
	var car_col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(2.0, 1.5, 4.0)
	car_col.shape = c_shape
	car_col.position = Vector3(0, 0.78, 0)
	car.add_child(car_col)

	car.add_child(_make_box_mesh(Vector3(1.95, 0.68, 3.9), Vector3(0, 0.66, 0), Color(0.94, 0.74, 0.12), 0.32))
	car.add_child(_make_box_mesh(Vector3(1.72, 0.68, 2.0), Vector3(0, 1.30, 0.15), Color(0.14, 0.18, 0.24), 0.15))
	car.add_child(_make_box_mesh(Vector3(1.76, 0.12, 1.85), Vector3(0, 1.66, 0.15), Color(0.94, 0.74, 0.12), 0.32)) # Roof
	car.add_child(_make_box_mesh(Vector3(0.42, 0.22, 0.1), Vector3(-0.62, 0.72, -1.96), Color(1.0, 0.96, 0.72), 0.1))
	car.add_child(_make_box_mesh(Vector3(0.42, 0.22, 0.1), Vector3(0.62, 0.72, -1.96), Color(1.0, 0.96, 0.72), 0.1))
	for wx in [-0.96, 0.96]:
		for wz in [-1.25, 1.25]:
			car.add_child(_make_box_mesh(Vector3(0.28, 0.64, 0.64), Vector3(wx, 0.32, wz), Color(0.10, 0.10, 0.12)))
	add_child(car)
	vehicles.append({"node": car, "name": "Car", "max_speed": 25.0, "turn_speed": 2.0, "seat_offset": Vector3(0, 0.45, 0.1), "hide_driver": true})


func _build_partner_npc() -> void:
	partner_node = Node3D.new()
	partner_node.position = Vector3(13.0, 0.0, -9.5)

	var skin := Color(0.86, 0.68, 0.54)
	var dress := Color(0.85, 0.22, 0.42)
	var hair := Color(0.08, 0.06, 0.06)

	partner_node.add_child(_make_box_mesh(Vector3(0.44, 0.62, 0.24), Vector3(0, 1.10, 0), dress))
	partner_node.add_child(_make_box_mesh(Vector3(0.50, 0.52, 0.30), Vector3(0, 0.56, 0), Color(0.75, 0.16, 0.35)))
	partner_node.add_child(_make_box_mesh(Vector3(0.14, 0.50, 0.14), Vector3(-0.30, 1.12, 0), skin))
	partner_node.add_child(_make_box_mesh(Vector3(0.14, 0.50, 0.14), Vector3(0.30, 1.12, 0), skin))
	partner_node.add_child(_make_box_mesh(Vector3(0.14, 0.35, 0.14), Vector3(-0.12, 0.18, 0), skin))
	partner_node.add_child(_make_box_mesh(Vector3(0.14, 0.35, 0.14), Vector3(0.12, 0.18, 0), skin))

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	head.mesh = sph
	head.position = Vector3(0, 1.56, 0)
	head.material_override = _make_mat(skin)
	partner_node.add_child(head)

	partner_node.add_child(_make_box_mesh(Vector3(0.36, 0.28, 0.36), Vector3(0, 1.62, 0.04), hair))
	partner_node.add_child(_make_box_mesh(Vector3(0.34, 0.35, 0.12), Vector3(0, 1.38, 0.16), hair)) # Long hair back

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

	player_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	player_col.shape = cap
	player_col.position = Vector3(0, 0.88, 0)
	player.add_child(player_col)

	char_rig = Node3D.new()
	player.add_child(char_rig)

	body_root = Node3D.new()
	char_rig.add_child(body_root)

	var skin := Color(0.82, 0.62, 0.46)
	var shirt := Color(0.16, 0.46, 0.86)
	var pants := Color(0.16, 0.20, 0.30)
	var shoes := Color(0.12, 0.12, 0.14)
	var hair := Color(0.10, 0.08, 0.08)

	body_root.add_child(_make_box_mesh(Vector3(0.48, 0.58, 0.26), Vector3(0, 1.12, 0), shirt))
	body_root.add_child(_make_box_mesh(Vector3(0.44, 0.22, 0.25), Vector3(0, 0.74, 0), pants))

	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.58, 0)
	body_root.add_child(head_node)

	var head_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.19
	sphere.height = 0.38
	head_mesh.mesh = sphere
	head_mesh.material_override = _make_mat(skin)
	head_node.add_child(head_mesh)

	head_node.add_child(_make_box_mesh(Vector3(0.36, 0.14, 0.36), Vector3(0, 0.14, 0.02), hair))
	head_node.add_child(_make_box_mesh(Vector3(0.28, 0.07, 0.06), Vector3(0, 0.02, -0.17), Color(0.08, 0.08, 0.10), 0.1))

	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.33, 1.36, 0)
	left_arm.add_child(_make_box_mesh(Vector3(0.15, 0.30, 0.15), Vector3(0, -0.14, 0), shirt))
	left_arm.add_child(_make_box_mesh(Vector3(0.13, 0.28, 0.13), Vector3(0, -0.40, 0), skin))
	body_root.add_child(left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.33, 1.36, 0)
	right_arm.add_child(_make_box_mesh(Vector3(0.15, 0.30, 0.15), Vector3(0, -0.14, 0), shirt))
	right_arm.add_child(_make_box_mesh(Vector3(0.13, 0.28, 0.13), Vector3(0, -0.40, 0), skin))
	body_root.add_child(right_arm)

	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.13, 0.68, 0)
	left_leg.add_child(_make_box_mesh(Vector3(0.18, 0.56, 0.18), Vector3(0, -0.28, 0), pants))
	left_leg.add_child(_make_box_mesh(Vector3(0.19, 0.12, 0.26), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(left_leg)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.13, 0.68, 0)
	right_leg.add_child(_make_box_mesh(Vector3(0.18, 0.56, 0.18), Vector3(0, -0.28, 0), pants))
	right_leg.add_child(_make_box_mesh(Vector3(0.19, 0.12, 0.26), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(right_leg)

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.65, 0)
	player.add_child(camera_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.25, 5.2)
	camera.current = true
	camera_pivot.add_child(camera)

	add_child(player)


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


func _set_btn_color(panel: Panel, color: Color) -> void:
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style.bg_color = color


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud_root)

	hud_label = Label.new()
	hud_label.position = Vector2(22, 14)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.text = "Street Zone v0.3 | Nil Sagar Dwip"
	hud_root.add_child(hud_label)

	# Mini-Map (pinned top-right)
	minimap_panel = Panel.new()
	minimap_panel.anchor_left = 1.0
	minimap_panel.anchor_right = 1.0
	minimap_panel.anchor_top = 0.0
	minimap_panel.anchor_bottom = 0.0
	minimap_panel.offset_left = -168
	minimap_panel.offset_right = -18
	minimap_panel.offset_top = 18
	minimap_panel.offset_bottom = 168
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

	# Road cross inside mini-map
	var r_v := ColorRect.new()
	r_v.color = Color(0.25, 0.25, 0.28)
	r_v.position = Vector2(71, 8)
	r_v.size = Vector2(8, 134)
	minimap_panel.add_child(r_v)
	var r_h := ColorRect.new()
	r_h.color = Color(0.25, 0.25, 0.28)
	r_h.position = Vector2(8, 71)
	r_h.size = Vector2(134, 8)
	minimap_panel.add_child(r_h)

	minimap_bike_dot = _make_map_dot(Color(1.0, 0.25, 0.25), 7)
	minimap_car_dot = _make_map_dot(Color(1.0, 0.85, 0.15), 8)
	minimap_partner_dot = _make_map_dot(Color(1.0, 0.45, 0.75), 8)
	minimap_player_dot = _make_map_dot(Color(1.0, 1.0, 1.0), 9)

	# Virtual Joystick (pinned bottom-left)
	joy_bg = Panel.new()
	joy_bg.anchor_left = 0.0
	joy_bg.anchor_right = 0.0
	joy_bg.anchor_top = 1.0
	joy_bg.anchor_bottom = 1.0
	joy_bg.offset_left = 44
	joy_bg.offset_right = 204
	joy_bg.offset_top = -204
	joy_bg.offset_bottom = -44
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var j_style := StyleBoxFlat.new()
	j_style.bg_color = Color(0.1, 0.1, 0.12, 0.42)
	j_style.set_corner_radius_all(80)
	j_style.border_width_left = 2
	j_style.border_width_right = 2
	j_style.border_width_top = 2
	j_style.border_width_bottom = 2
	j_style.border_color = Color(1, 1, 1, 0.42)
	joy_bg.add_theme_stylebox_override("panel", j_style)
	hud_root.add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(64, 64)
	joy_knob.position = Vector2(48, 48)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_style := StyleBoxFlat.new()
	k_style.bg_color = Color(1, 1, 1, 0.88)
	k_style.set_corner_radius_all(32)
	joy_knob.add_theme_stylebox_override("panel", k_style)
	joy_bg.add_child(joy_knob)

	# On-foot Buttons (pinned cleanly to bottom-right edge!)
	btn_jump = _make_anchored_btn("JUMP", 32, 140, Vector2(106, 106), Color(0.12, 0.14, 0.18, 0.68))
	btn_run = _make_anchored_btn("RUN", 156, 150, Vector2(96, 82), Color(0.12, 0.14, 0.18, 0.68))
	btn_crouch = _make_anchored_btn("SIT", 156, 44, Vector2(96, 82), Color(0.12, 0.14, 0.18, 0.68))
	btn_prone = _make_anchored_btn("LIE", 32, 44, Vector2(106, 82), Color(0.12, 0.14, 0.18, 0.68))
	foot_btns_group = [btn_jump, btn_run, btn_crouch, btn_prone]

	# Driving Pedals (shown only when driving!)
	btn_gas = _make_anchored_btn("GAS", 32, 44, Vector2(115, 130), Color(0.14, 0.60, 0.24, 0.80))
	btn_brake = _make_anchored_btn("BRAKE", 165, 44, Vector2(105, 95), Color(0.75, 0.20, 0.20, 0.80))
	btn_gas.visible = false
	btn_brake.visible = false
	drive_btns_group = [btn_gas, btn_brake]

	# Context Buttons (Drive / Exit & Talk)
	btn_drive = _make_anchored_btn("DRIVE", 44, 268, Vector2(165, 68), Color(0.15, 0.58, 0.25, 0.88))
	btn_drive_label = btn_drive.get_child(0) as Label
	btn_drive.visible = false

	btn_talk = _make_anchored_btn("TALK", 44, 268, Vector2(150, 68), Color(0.85, 0.28, 0.52, 0.90))
	btn_talk.visible = false

	# Dialogue Banner (top-center)
	dialog_box = Panel.new()
	dialog_box.anchor_left = 0.5
	dialog_box.anchor_right = 0.5
	dialog_box.anchor_top = 0.0
	dialog_box.anchor_bottom = 0.0
	dialog_box.offset_left = -280
	dialog_box.offset_right = 280
	dialog_box.offset_top = 56
	dialog_box.offset_bottom = 122
	dialog_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d_style := StyleBoxFlat.new()
	d_style.bg_color = Color(0.08, 0.08, 0.12, 0.85)
	d_style.set_corner_radius_all(16)
	dialog_box.add_theme_stylebox_override("panel", d_style)
	dialog_label = Label.new()
	dialog_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialog_label.add_theme_font_size_override("font_size", 20)
	dialog_box.add_child(dialog_label)
	dialog_box.visible = false
	hud_root.add_child(dialog_box)


func _make_map_dot(col: Color, sz: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.size = Vector2(sz, sz)
	minimap_panel.add_child(r)
	return r


func _world_to_minimap(world_pos: Vector3) -> Vector2:
	var nx: float = clamp((world_pos.x + 85.0) / 170.0, 0.05, 0.95)
	var nz: float = clamp((world_pos.z + 85.0) / 170.0, 0.05, 0.95)
	return Vector2(nx * 142.0, nz * 142.0)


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
		return
	jump_buffer_timer = 0.16


func _toggle_drive() -> void:
	if is_driving:
		var v_node: CharacterBody3D = active_vehicle["node"]
		player.global_position = v_node.global_position + v_node.global_transform.basis.x * -2.0 + Vector3(0, 0.4, 0)
		player.velocity = Vector3.ZERO
		player_col.disabled = false
		char_rig.visible = true
		is_driving = false
		active_vehicle = {}
		vehicle_speed = 0.0
		gas_held = false
		brake_held = false
		camera.position = Vector3(0, 1.25, 5.2)
	else:
		var nearest := _find_nearest_vehicle()
		if not nearest.is_empty():
			active_vehicle = nearest
			is_driving = true
			_set_stance(Stance.STAND)
			player_col.disabled = true
			char_rig.visible = not bool(active_vehicle["hide_driver"])
			vehicle_speed = 0.0
			camera.position = Vector3(0, 2.2, 6.8)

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
	var half_w := get_viewport().get_visible_rect().size.x * 0.5

	if event is InputEventScreenTouch:
		if event.pressed:
			if _hit_btn(btn_drive, event.position):
				_toggle_drive()
				return
			if _hit_btn(btn_talk, event.position):
				dialog_label.text = partner_lines[partner_dialog_idx % partner_lines.size()]
				partner_dialog_idx += 1
				dialog_box.visible = true
				dialog_timer = 4.0
				return

			if is_driving:
				if _hit_btn(btn_gas, event.position):
					gas_held = true
					gas_touch_id = event.index
					return
				if _hit_btn(btn_brake, event.position):
					brake_held = true
					brake_touch_id = event.index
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
					return
				if _hit_btn(btn_crouch, event.position):
					_set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)
					return
				if _hit_btn(btn_prone, event.position):
					_set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)
					return

			if event.position.x < half_w and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_origin = event.position
			elif event.position.x >= half_w and look_touch_id == -1:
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
		if event.index == joy_touch_id:
			var delta: Vector2 = event.position - joy_origin
			if delta.length() > JOY_RADIUS:
				delta = delta.normalized() * JOY_RADIUS
			joy_vector = delta / JOY_RADIUS
			joy_knob.position = Vector2(48, 48) + (joy_vector * 44.0)
		elif event.index == look_touch_id:
			cam_yaw -= event.relative.x * LOOK_SENSITIVITY
			cam_pitch = clamp(cam_pitch - event.relative.y * LOOK_SENSITIVITY, -1.05, 0.35)


func _physics_process(delta: float) -> void:
	if not player:
		return

	if dialog_timer > 0.0:
		dialog_timer -= delta
		if dialog_timer <= 0.0:
			dialog_box.visible = false

	var input_dir := joy_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if is_driving and not active_vehicle.is_empty():
		_process_driving(delta, input_dir)
	else:
		_process_on_foot(delta, input_dir)

	# Context buttons (Drive / Talk)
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

	# Camera height & rotation
	var target_cam_y := 1.65
	if not is_driving:
		if stance == Stance.CROUCH:
			target_cam_y = 1.15
		elif stance == Stance.PRONE:
			target_cam_y = 0.65
	camera_pivot.position.y = lerp(camera_pivot.position.y, target_cam_y, 10.0 * delta)
	camera_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)

	# Update mini-map dots
	minimap_player_dot.position = _world_to_minimap(player.global_position)
	minimap_bike_dot.position = _world_to_minimap(vehicles[0]["node"].global_position)
	minimap_car_dot.position = _world_to_minimap(vehicles[1]["node"].global_position)
	minimap_partner_dot.position = _world_to_minimap(partner_node.global_position)

	var mode_txt := "DRIVE" if is_driving else ("PRONE" if stance == Stance.PRONE else ("SIT" if stance == Stance.CROUCH else ("RUN" if is_sprinting else "WALK")))
	hud_label.text = "Street Zone v0.3 | %s | X:%d Z:%d" % [mode_txt, int(player.position.x), int(player.position.z)]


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

	# Throttle from GAS/BRAKE pedals OR Joystick Up/Down
	var throttle := 0.0
	if gas_held:
		throttle = 1.0
	elif brake_held:
		throttle = -0.65
	elif abs(input_dir.y) > 0.12:
		throttle = -input_dir.y

	if abs(throttle) > 0.05:
		vehicle_speed = move_toward(vehicle_speed, throttle * max_spd, 16.0 * delta)
	else:
		vehicle_speed = move_toward(vehicle_speed, 0.0, 10.0 * delta)

	if abs(vehicle_speed) > 0.4:
		var steer_dir := 1.0 if vehicle_speed >= 0.0 else -1.0
		v_node.rotation.y -= input_dir.x * turn_spd * delta * steer_dir

	var forward := -v_node.global_transform.basis.z
	v_node.velocity.x = forward.x * vehicle_speed
	v_node.velocity.z = forward.z * vehicle_speed
	if not v_node.is_on_floor():
		v_node.velocity.y -= GRAVITY * delta
	v_node.move_and_slide()

	# Gently follow behind vehicle when player isn't manually rotating camera
	if look_touch_id == -1 and abs(vehicle_speed) > 1.0:
		cam_yaw = lerp_angle(cam_yaw, v_node.rotation.y, 3.0 * delta)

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
		# Face-down prone crawl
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
