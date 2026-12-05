extends Node3D

# Street Zone - Phase 1 Starter World (Nil Sagar Dwip Prototype)
# Controls: Left side touch = Move Joystick, Right side touch = Look Around, Button = Jump

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var hud_label: Label

const MOVE_SPEED := 7.5
const JUMP_VELOCITY := 6.5
const GRAVITY := 18.0
const LOOK_SENSITIVITY := 0.005

var joy_touch_id := -1
var joy_origin := Vector2.ZERO
var joy_vector := Vector2.ZERO
var look_touch_id := -1
var cam_yaw := 0.0
var cam_pitch := -0.35

var joy_bg: Panel
var joy_knob: Panel
const JOY_RADIUS := 75.0


func _ready() -> void:
	_build_environment()
	_build_starter_island()
	_build_player()
	_build_mobile_hud()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.72, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.65

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)


func _make_material(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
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
	mesh_inst.material_override = _make_material(color)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	add_child(body)


func _build_starter_island() -> void:
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(600, 600)
	sea.mesh = sea_mesh
	sea.position = Vector3(0, -1.2, 0)
	sea.material_override = _make_material(Color(0.08, 0.42, 0.72), 0.25)
	add_child(sea)

	_add_box_static(Vector3(0, -0.75, 0), Vector3(130, 0.5, 130), Color(0.88, 0.80, 0.56))
	_add_box_static(Vector3(0, -0.5, 0), Vector3(110, 1.0, 110), Color(0.24, 0.58, 0.26))
	_add_box_static(Vector3(0, 0.02, 0), Vector3(10, 0.06, 95), Color(0.22, 0.23, 0.26))
	_add_box_static(Vector3(0, 0.02, 0), Vector3(95, 0.06, 10), Color(0.22, 0.23, 0.26))

	_add_box_static(Vector3(-14, 2.5, -14), Vector3(10, 5, 10), Color(0.92, 0.84, 0.70))
	_add_box_static(Vector3(16, 4.5, -16), Vector3(12, 9, 12), Color(0.95, 0.76, 0.80))
	_add_box_static(Vector3(-16, 2.0, 14), Vector3(12, 4, 8), Color(0.85, 0.35, 0.28))
	_add_box_static(Vector3(16, 2.5, 14), Vector3(10, 5, 10), Color(0.32, 0.62, 0.82))
	_add_box_static(Vector3(-28, 3.0, -4), Vector3(8, 6, 14), Color(0.76, 0.56, 0.36))
	_add_box_static(Vector3(0, 8.0, -48), Vector3(36, 16, 16), Color(0.36, 0.44, 0.34))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.5, 6)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	player.add_child(col)

	var body_mesh := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.38
	cap_mesh.height = 1.6
	body_mesh.mesh = cap_mesh
	body_mesh.position = Vector3(0, 0.9, 0)
	body_mesh.material_override = _make_material(Color(0.15, 0.45, 0.90))
	player.add_child(body_mesh)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	head.mesh = sphere
	head.position = Vector3(0, 1.85, 0)
	head.material_override = _make_material(Color(0.82, 0.62, 0.48))
	player.add_child(head)

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.8, 0)
	player.add_child(camera_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.4, 5.5)
	camera.current = true
	camera_pivot.add_child(camera)

	add_child(player)


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	hud_label = Label.new()
	hud_label.position = Vector2(24, 18)
	hud_label.add_theme_font_size_override("font_size", 24)
	hud_label.text = "Street Zone v0.1 | Nil Sagar Dwip"
	canvas.add_child(hud_label)

	joy_bg = Panel.new()
	joy_bg.size = Vector2(160, 160)
	joy_bg.position = Vector2(60, 500)
	joy_bg.modulate = Color(1, 1, 1, 0.35)
	canvas.add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(64, 64)
	joy_knob.position = Vector2(48, 48)
	joy_knob.modulate = Color(1, 1, 1, 0.85)
	joy_bg.add_child(joy_knob)

	var jump_btn := Button.new()
	jump_btn.text = "JUMP"
	jump_btn.size = Vector2(130, 130)
	jump_btn.position = Vector2(1090, 520)
	jump_btn.add_theme_font_size_override("font_size", 26)
	jump_btn.pressed.connect(_on_jump_pressed)
	canvas.add_child(jump_btn)


func _on_jump_pressed() -> void:
	if player and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _input(event: InputEvent) -> void:
	var half_w := get_viewport().get_visible_rect().size.x * 0.5

	if event is InputEventScreenTouch:
		if event.pressed:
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
			cam_pitch = clamp(cam_pitch - event.relative.y * LOOK_SENSITIVITY, -1.1, 0.45)


func _physics_process(delta: float) -> void:
	if not player:
		return

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta

	var input_dir := joy_vector
	if input_dir == Vector2.ZERO:
		var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		input_dir = kb
		if Input.is_action_just_pressed("ui_accept") and player.is_on_floor():
			player.velocity.y = JUMP_VELOCITY

	camera_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)

	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := (cam_basis * Vector3(input_dir.x, 0, input_dir.y))
	if move_dir.length() > 0.05:
		move_dir = move_dir.normalized()
		player.velocity.x = move_dir.x * MOVE_SPEED
		player.velocity.z = move_dir.z * MOVE_SPEED
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, MOVE_SPEED * 8.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, MOVE_SPEED * 8.0 * delta)

	player.move_and_slide()

	if player.position.y < -4.0:
		player.position = Vector3(0, 2.0, 6)
		player.velocity = Vector3.ZERO

	if hud_label:
		hud_label.text = "Street Zone v0.1 | Nil Sagar Dwip | X: %d  Z: %d" % [int(player.position.x), int(player.position.z)]
