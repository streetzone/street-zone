extends Node3D

# Street Zone v0.2 - Humanoid Character, Multi-Touch Controls (Jump/Run/Crouch/Prone) & Vehicles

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
var hud_label: Label

# Movement & Stance
const WALK_SPEED := 5.5
const SPRINT_SPEED := 10.0
const CROUCH_SPEED := 3.0
const PRONE_SPEED := 1.6
const JUMP_VELOCITY := 7.2
const GRAVITY := 19.0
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

# Multi-touch state
var joy_touch_id := -1
var joy_origin := Vector2.ZERO
var joy_vector := Vector2.ZERO
var look_touch_id := -1
var cam_yaw := 0.0
var cam_pitch := -0.32

# HUD elements
var joy_bg: Panel
var joy_knob: Panel
var btn_jump: Panel
var btn_run: Panel
var btn_crouch: Panel
var btn_prone: Panel
var btn_drive: Panel
var btn_drive_label: Label
const JOY_RADIUS := 75.0


func _ready() -> void:
	_build_environment()
	_build_starter_island()
	_build_vehicles()
	_build_player()
	_build_mobile_hud()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.68, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.92)
	env.ambient_light_energy = 0.38

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	add_child(sun)


func _make_mat(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _add_box_static(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = _make_mat(color)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	add_child(body)


func _add_house(pos: Vector3, size: Vector3, wall_color: Color, roof_color: Color) -> void:
	_add_box_static(pos, size, wall_color)
	# Roof slab
	_add_box_static(pos + Vector3(0, size.y * 0.5 + 0.25, 0), Vector3(size.x + 0.8, 0.5, size.z + 0.8), roof_color)
	# Door on front (+Z face)
	var door := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(1.4, 2.4, 0.15)
	door.mesh = d_mesh
	door.position = pos + Vector3(0, -size.y * 0.5 + 1.2, size.z * 0.5 + 0.05)
	door.material_override = _make_mat(Color(0.32, 0.20, 0.12))
	add_child(door)
	# Two windows
	for x_off in [-size.x * 0.28, size.x * 0.28]:
		var win := MeshInstance3D.new()
		var w_mesh := BoxMesh.new()
		w_mesh.size = Vector3(1.5, 1.3, 0.15)
		win.mesh = w_mesh
		win.position = pos + Vector3(x_off, 0.4, size.z * 0.5 + 0.05)
		win.material_override = _make_mat(Color(0.20, 0.45, 0.65), 0.2)
		add_child(win)


func _build_starter_island() -> void:
	# Blue sea
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(700, 700)
	sea.mesh = sea_mesh
	sea.position = Vector3(0, -1.2, 0)
	sea.material_override = _make_mat(Color(0.08, 0.42, 0.72), 0.25)
	add_child(sea)

	# Beach & Island ground
	_add_box_static(Vector3(0, -0.75, 0), Vector3(140, 0.5, 140), Color(0.84, 0.75, 0.50))
	_add_box_static(Vector3(0, -0.5, 0), Vector3(120, 1.0, 120), Color(0.22, 0.52, 0.24))

	# Roads
	_add_box_static(Vector3(0, 0.02, 0), Vector3(10, 0.06, 105), Color(0.22, 0.23, 0.26))
	_add_box_static(Vector3(0, 0.02, 0), Vector3(105, 0.06, 10), Color(0.22, 0.23, 0.26))

	# Buildings (Das Home, Pal Villa, Petrol Pump, Phone Shop, Market, Megh Chuda Pahar)
	_add_house(Vector3(-15, 2.5, -15), Vector3(10, 5, 10), Color(0.82, 0.72, 0.56), Color(0.55, 0.24, 0.18))
	_add_house(Vector3(16, 4.5, -16), Vector3(12, 9, 12), Color(0.86, 0.66, 0.70), Color(0.42, 0.22, 0.30))
	_add_house(Vector3(-16, 2.0, 15), Vector3(12, 4, 8), Color(0.78, 0.28, 0.22), Color(0.90, 0.78, 0.20))
	_add_house(Vector3(16, 2.5, 15), Vector3(10, 5, 10), Color(0.26, 0.52, 0.74), Color(0.18, 0.32, 0.48))
	_add_house(Vector3(-28, 2.5, -3), Vector3(8, 5, 14), Color(0.72, 0.54, 0.34), Color(0.45, 0.32, 0.18))
	_add_box_static(Vector3(0, 8.0, -52), Vector3(40, 16, 18), Color(0.30, 0.42, 0.28))


func _make_box_mesh(size: Vector3, pos: Vector3, color: Color, roughness: float = 0.7) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _make_mat(color, roughness)
	return m


func _build_vehicles() -> void:
	# 1. Red Motorbike parked at (3.2, 0.05, 0)
	var bike := CharacterBody3D.new()
	bike.position = Vector3(3.2, 0.1, 0)
	var bike_col := CollisionShape3D.new()
	var b_shape := BoxShape3D.new()
	b_shape.size = Vector3(0.8, 1.0, 2.1)
	bike_col.shape = b_shape
	bike_col.position = Vector3(0, 0.55, 0)
	bike.add_child(bike_col)

	bike.add_child(_make_box_mesh(Vector3(0.45, 0.45, 1.6), Vector3(0, 0.65, 0), Color(0.85, 0.14, 0.14), 0.3))
	bike.add_child(_make_box_mesh(Vector3(0.35, 0.2, 0.8), Vector3(0, 0.92, 0.25), Color(0.15, 0.15, 0.18))) # Seat
	bike.add_child(_make_box_mesh(Vector3(0.85, 0.1, 0.12), Vector3(0, 1.05, -0.65), Color(0.75, 0.75, 0.78), 0.2)) # Handlebar
	bike.add_child(_make_box_mesh(Vector3(0.22, 0.58, 0.58), Vector3(0, 0.32, -0.72), Color(0.10, 0.10, 0.12))) # Front wheel
	bike.add_child(_make_box_mesh(Vector3(0.24, 0.58, 0.58), Vector3(0, 0.32, 0.72), Color(0.10, 0.10, 0.12)))  # Back wheel
	add_child(bike)
	vehicles.append({"node": bike, "name": "Bike", "max_speed": 18.0, "turn_speed": 2.6, "seat_offset": Vector3(0, 0.55, 0.15)})

	# 2. Yellow Taxi / Car parked at (-3.5, 0.1, -4)
	var car := CharacterBody3D.new()
	car.position = Vector3(-3.5, 0.1, -4)
	var car_col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.9, 1.4, 3.8)
	car_col.shape = c_shape
	car_col.position = Vector3(0, 0.75, 0)
	car.add_child(car_col)

	car.add_child(_make_box_mesh(Vector3(1.85, 0.65, 3.7), Vector3(0, 0.65, 0), Color(0.92, 0.72, 0.12), 0.35)) # Lower body
	car.add_child(_make_box_mesh(Vector3(1.6, 0.55, 1.9), Vector3(0, 1.22, 0.15), Color(0.18, 0.22, 0.28), 0.2)) # Cabin/Glass
	for wx in [-0.92, 0.92]:
		for wz in [-1.2, 1.2]:
			car.add_child(_make_box_mesh(Vector3(0.28, 0.62, 0.62), Vector3(wx, 0.32, wz), Color(0.10, 0.10, 0.12)))
	add_child(car)
	vehicles.append({"node": car, "name": "Car", "max_speed": 22.0, "turn_speed": 2.0, "seat_offset": Vector3(0, 0.45, 0.1)})


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.0, 6)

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

	# Torso (Shirt)
	body_root.add_child(_make_box_mesh(Vector3(0.48, 0.58, 0.26), Vector3(0, 1.12, 0), shirt))
	# Hips (Pants)
	body_root.add_child(_make_box_mesh(Vector3(0.44, 0.22, 0.25), Vector3(0, 0.74, 0), pants))

	# Head (Proper round sphere: height = 2 * radius)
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

	# Hair cap
	head_node.add_child(_make_box_mesh(Vector3(0.36, 0.14, 0.36), Vector3(0, 0.14, 0.02), hair))
	# Sunglasses (faces -Z forward)
	head_node.add_child(_make_box_mesh(Vector3(0.28, 0.07, 0.06), Vector3(0, 0.02, -0.17), Color(0.08, 0.08, 0.10), 0.1))

	# Left & Right Arms (pivoted at shoulders)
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

	# Left & Right Legs (pivoted at hips)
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

	# Camera Pivot
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.65, 0)
	player.add_child(camera_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.2, 5.0)
	camera.current = true
	camera_pivot.add_child(camera)

	add_child(player)


func _make_touch_btn(parent: Node, text: String, pos: Vector2, sz: Vector2, bg_color: Color) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = sz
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
	lbl.size = sz
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)

	parent.add_child(panel)
	return panel


func _set_btn_color(panel: Panel, color: Color) -> void:
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style.bg_color = color


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	hud_label = Label.new()
	hud_label.position = Vector2(24, 16)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.text = "Street Zone v0.2 | Nil Sagar Dwip"
	canvas.add_child(hud_label)

	# Virtual Joystick (bottom-left)
	joy_bg = Panel.new()
	joy_bg.size = Vector2(160, 160)
	joy_bg.position = Vector2(56, 505)
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var j_style := StyleBoxFlat.new()
	j_style.bg_color = Color(0.1, 0.1, 0.12, 0.4)
	j_style.set_corner_radius_all(80)
	j_style.border_width_left = 2
	j_style.border_width_right = 2
	j_style.border_width_top = 2
	j_style.border_width_bottom = 2
	j_style.border_color = Color(1, 1, 1, 0.4)
	joy_bg.add_theme_stylebox_override("panel", j_style)
	canvas.add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(64, 64)
	joy_knob.position = Vector2(48, 48)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_style := StyleBoxFlat.new()
	k_style.bg_color = Color(1, 1, 1, 0.85)
	k_style.set_corner_radius_all(32)
	joy_knob.add_theme_stylebox_override("panel", k_style)
	joy_bg.add_child(joy_knob)

	# Action Buttons (bottom-right arc — native multi-touch)
	btn_jump = _make_touch_btn(canvas, "JUMP", Vector2(1130, 445), Vector2(110, 110), Color(0.12, 0.14, 0.18, 0.65))
	btn_run = _make_touch_btn(canvas, "RUN", Vector2(1005, 455), Vector2(105, 85), Color(0.12, 0.14, 0.18, 0.65))
	btn_crouch = _make_touch_btn(canvas, "SIT", Vector2(1005, 565), Vector2(105, 85), Color(0.12, 0.14, 0.18, 0.65))
	btn_prone = _make_touch_btn(canvas, "LIE", Vector2(1130, 575), Vector2(110, 85), Color(0.12, 0.14, 0.18, 0.65))

	# Drive / Exit Vehicle Button
	btn_drive = _make_touch_btn(canvas, "DRIVE", Vector2(1060, 340), Vector2(150, 75), Color(0.15, 0.58, 0.25, 0.85))
	btn_drive_label = btn_drive.get_child(0) as Label
	btn_drive.visible = false


func _update_button_highlights() -> void:
	_set_btn_color(btn_run, Color(0.90, 0.45, 0.10, 0.85) if is_sprinting else Color(0.12, 0.14, 0.18, 0.65))
	_set_btn_color(btn_crouch, Color(0.10, 0.62, 0.78, 0.85) if stance == Stance.CROUCH else Color(0.12, 0.14, 0.18, 0.65))
	_set_btn_color(btn_prone, Color(0.55, 0.28, 0.82, 0.85) if stance == Stance.PRONE else Color(0.12, 0.14, 0.18, 0.65))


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
		# Exit vehicle safely to the left side
		var v_node: CharacterBody3D = active_vehicle["node"]
		player.global_position = v_node.global_position + v_node.global_transform.basis.x * -1.8 + Vector3(0, 0.4, 0)
		player.velocity = Vector3.ZERO
		player_col.disabled = false
		is_driving = false
		active_vehicle = {}
		vehicle_speed = 0.0
		camera.position = Vector3(0, 1.2, 5.0)
	else:
		var nearest := _find_nearest_vehicle()
		if not nearest.is_empty():
			active_vehicle = nearest
			is_driving = true
			_set_stance(Stance.STAND)
			player_col.disabled = true
			vehicle_speed = 0.0
			camera.position = Vector3(0, 2.0, 6.5)


func _find_nearest_vehicle() -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 4.2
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
			# 1. Check multi-touch action buttons FIRST (works while holding joystick!)
			if _hit_btn(btn_jump, event.position):
				_trigger_jump()
				return
			if _hit_btn(btn_run, event.position):
				if not is_driving:
					if stance != Stance.STAND:
						_set_stance(Stance.STAND)
					is_sprinting = not is_sprinting
					_update_button_highlights()
				return
			if _hit_btn(btn_crouch, event.position):
				if not is_driving:
					_set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)
				return
			if _hit_btn(btn_prone, event.position):
				if not is_driving:
					_set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)
				return
			if _hit_btn(btn_drive, event.position):
				_toggle_drive()
				return

			# 2. Otherwise Joystick (left) or Camera Look (right)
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

	var input_dir := joy_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if is_driving and not active_vehicle.is_empty():
		_process_driving(delta, input_dir)
	else:
		_process_on_foot(delta, input_dir)

	# Show/Hide Drive button
	if is_driving:
		btn_drive.visible = true
		btn_drive_label.text = "EXIT " + str(active_vehicle["name"]).to_upper()
	else:
		var near := _find_nearest_vehicle()
		if not near.is_empty():
			btn_drive.visible = true
			btn_drive_label.text = "DRIVE " + str(near["name"]).to_upper()
		else:
			btn_drive.visible = false

	# Smooth camera height for stance
	var target_cam_y := 1.65
	if not is_driving:
		if stance == Stance.CROUCH:
			target_cam_y = 1.15
		elif stance == Stance.PRONE:
			target_cam_y = 0.70
	camera_pivot.position.y = lerp(camera_pivot.position.y, target_cam_y, 10.0 * delta)
	camera_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)

	# Update HUD text
	var mode_txt := "DRIVE" if is_driving else ("PRONE" if stance == Stance.PRONE else ("SIT" if stance == Stance.CROUCH else ("RUN" if is_sprinting else "WALK")))
	hud_label.text = "Street Zone v0.2 | %s | X:%d Z:%d" % [mode_txt, int(player.position.x), int(player.position.z)]


func _process_on_foot(delta: float, input_dir: Vector2) -> void:
	# Coyote time & Jump buffer so jump ALWAYS works while running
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
		player.position = Vector3(0, 2.0, 6)
		player.velocity = Vector3.ZERO

	_animate_character(delta, moving)


func _process_driving(delta: float, input_dir: Vector2) -> void:
	var v_node: CharacterBody3D = active_vehicle["node"]
	var max_spd: float = active_vehicle["max_speed"]
	var turn_spd: float = active_vehicle["turn_speed"]
	var seat: Vector3 = active_vehicle["seat_offset"]

	# Forward/Reverse (-input_dir.y is forward on joystick)
	var throttle := -input_dir.y
	if abs(throttle) > 0.08:
		vehicle_speed = move_toward(vehicle_speed, throttle * max_spd, 14.0 * delta)
	else:
		vehicle_speed = move_toward(vehicle_speed, 0.0, 12.0 * delta)

	# Steering
	if abs(vehicle_speed) > 0.4:
		var steer_dir := 1.0 if vehicle_speed >= 0.0 else -1.0
		v_node.rotation.y -= input_dir.x * turn_spd * delta * steer_dir

	var forward := -v_node.global_transform.basis.z
	v_node.velocity.x = forward.x * vehicle_speed
	v_node.velocity.z = forward.z * vehicle_speed
	if not v_node.is_on_floor():
		v_node.velocity.y -= GRAVITY * delta
	v_node.move_and_slide()

	# Keep player seated on vehicle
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
		# Lie flat horizontally on the ground
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-86), 10.0 * delta)
		body_root.position.y = lerp(body_root.position.y, 0.22, 10.0 * delta)
		if moving:
			anim_time += delta * 6.0
			left_arm.rotation.x = deg_to_rad(-150) + sin(anim_time) * 0.35
			right_arm.rotation.x = deg_to_rad(-150) - sin(anim_time) * 0.35
			left_leg.rotation.x = sin(anim_time) * 0.2
			right_leg.rotation.x = -sin(anim_time) * 0.2
		else:
			left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-140), 8.0 * delta)
			right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-140), 8.0 * delta)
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

	# STANDING / RUNNING / JUMPING
	body_root.position.y = lerp(body_root.position.y, 0.0, 12.0 * delta)
	if not player.is_on_floor():
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-10), 10.0 * delta)
		left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-120), 10.0 * delta)
		right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-120), 10.0 * delta)
		left_leg.rotation.x = lerp(left_leg.rotation.x, deg_to_rad(-30), 10.0 * delta)
		right_leg.rotation.x = lerp(right_leg.rotation.x, deg_to_rad(25), 10.0 * delta)
	elif moving:
		var freq := 13.0 if is_sprinting else 8.5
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
