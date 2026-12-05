extends Node3D

# Street Zone v0.7 - Living City NPCs/Traffic/Police + Character Creator (Cloud Save) + Live Admin Missions + Phone + Multiplayer

const SUPABASE_URL := "https://zypdbvfwdjgckkouwicm.supabase.co"
const SUPABASE_ANON_KEY := "sb_publishable_5urWULkdgd_J6RTpyWFQqg_C0pavvek"
const MP_PORT := 7777

enum Stance { STAND, CROUCH, PRONE }

# Player & Customizable Humanoid Rig
var player: CharacterBody3D
var player_col: CollisionShape3D
var char_rig: Node3D
var body_root: Node3D
var torso_mesh: MeshInstance3D
var left_sleeve_mesh: MeshInstance3D
var right_sleeve_mesh: MeshInstance3D
var head_mesh_ref: MeshInstance3D
var neck_mesh_ref: MeshInstance3D
var left_hand_mesh: MeshInstance3D
var right_hand_mesh: MeshInstance3D
var hair_mesh_ref: MeshInstance3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D

# Character Creator Values (Saved to Supabase `characters` table)
var char_height := 1.0
var char_build := 1.0
var skin_idx := 1
var hair_idx := 0
var skin_palette: Array[Color] = [
	Color(0.94, 0.78, 0.64), Color(0.82, 0.62, 0.46),
	Color(0.64, 0.44, 0.30), Color(0.42, 0.27, 0.18)
]
var hair_palette: Array[Color] = [
	Color(0.08, 0.07, 0.07), Color(0.32, 0.18, 0.08),
	Color(0.75, 0.56, 0.18), Color(0.65, 0.12, 0.16)
]
var current_shirt_color := Color(0.16, 0.46, 0.86)

var camera_pivot: Node3D
var camera: Camera3D
var sun_light: DirectionalLight3D
var world_env_res: Environment
var npc_manager: Node3D

# Movement & Stance
const WALK_SPEED := 5.5
const SPRINT_SPEED := 10.5
const CROUCH_SPEED := 3.0
const PRONE_SPEED := 1.7
const JUMP_VELOCITY := 7.4
const GRAVITY := 19.5
const ISLAND_LIMIT := 88.0

var stance: int = Stance.STAND
var is_sprinting := false
var anim_time := 0.0
var step_sound_timer := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var char_facing_yaw := 0.0
var current_wanted_stars := 0

# Account & Dual Currency
var is_logged_in := false
var is_guest := true
var auth_access_token := ""
var auth_user_id := ""
var player_username := "Guest"
var player_coins := 200
var special_coins := 0
var partner_happiness := 55
var owned_items: Array[String] = ["outfit_blue"]
var live_admin_missions: Array[Dictionary] = []
var http_req: HTTPRequest
var pending_http_action := ""

# Multiplayer (2-4 Friends via ENet)
var mp_active := false
var mp_sync_timer := 0.0
var remote_players: Dictionary = {}

# Parcel Delivery Job
var job_active := false
var job_target_name := ""
var job_target_pos := Vector3.ZERO
var job_beacon: MeshInstance3D
var gps_arrow: Node3D
var delivery_spots: Array[Dictionary] = [
	{"name": "DAS HOME", "pos": Vector3(-16, 0.1, -9)},
	{"name": "PAL VILLA", "pos": Vector3(17, 0.1, -9)},
	{"name": "PETROL PUMP", "pos": Vector3(-17, 0.1, 10)},
	{"name": "PHONE SHOP", "pos": Vector3(17, 0.1, 9)},
	{"name": "VIDYA PARA", "pos": Vector3(36, 0.1, 10)},
	{"name": "SAGAR BAZAR", "pos": Vector3(-34, 0.1, -9)}
]

# Settings & Custom HUD Editor
var settings_open := false
var phone_open := false
var hud_edit_mode := false
var sound_enabled := true
var graphics_level := 1
var time_of_day := 0
var cam_sens_level := 1
var look_sensitivity := 0.0052

var hud_custom_items: Dictionary = {}
var selected_hud_key := ""
var hud_drag_touch_id := -1
var hud_drag_offset := Vector2.ZERO
const HUD_SAVE_PATH := "user://street_zone_hud.json"
const SESSION_SAVE_PATH := "user://street_zone_session.json"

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
	{"speaker": "Partner", "text": "Hey! Ajke Nil Sagar Dwip-e onek lokjon ar traffic berieche!"},
	{"speaker": "Partner", "text": "Phone-e giye CHAR tab theke tomar look customize kore nao!"},
	{"speaker": "Partner", "text": "R haan, police-er theke sabdhan theko ar delivery kore coins kamao!"}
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
var coin_label: Label
var wanted_label: Label
var toast_label: Label
var toast_timer := 0.0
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
var btn_job: Panel
var btn_job_label: Label
var btn_phone: Panel
var btn_settings: Panel

# Login UI
var login_overlay: ColorRect
var email_input: LineEdit
var pass_input: LineEdit
var user_input: LineEdit
var login_status_lbl: Label

# In-Game Phone UI (4 Tabs: Partner, Store, Char Creator, Multiplayer)
var phone_overlay: ColorRect
var phone_tab_partner: Control
var phone_tab_store: Control
var phone_tab_char: Control
var phone_tab_mp: Control
var phone_happy_bar: ProgressBar
var phone_happy_lbl: Label
var phone_chat_log: Label
var phone_mission_lbl: Label
var phone_store_bal_lbl: Label
var phone_char_info_lbl: Label
var phone_mp_status_lbl: Label
var phone_mp_ip_input: LineEdit
var phone_mp_chat_input: LineEdit
var phone_mp_chat_log: Label

# Cinematic Dialogue UI
var cinema_top_bar: ColorRect
var cinema_bottom_panel: Panel
var cinema_speaker_lbl: Label
var cinema_text_lbl: Label
var cinema_hint_lbl: Label

# Settings & HUD Editor UI
var settings_panel: Panel
var set_gfx_btn: Panel
var set_sfx_btn: Panel
var set_time_btn: Panel
var set_cam_btn: Panel
var set_hud_edit_btn: Panel
var set_logout_btn: Panel
var set_close_btn: Panel

var hud_editor_bar: Panel
var he_title_lbl: Label
var he_size_minus: Panel
var he_size_plus: Panel
var he_alpha_minus: Panel
var he_alpha_plus: Panel
var he_vis_btn: Panel
var he_reset_btn: Panel
var he_save_btn: Panel

# Mini-map
var minimap_panel: Panel
var minimap_player_dot: ColorRect
var minimap_bike_dot: ColorRect
var minimap_car_dot: ColorRect
var minimap_partner_dot: ColorRect
var minimap_job_dot: ColorRect

const JOY_RADIUS := 72.0


func _ready() -> void:
	_setup_audio()
	_setup_http()
	_setup_multiplayer_signals()
	_build_environment()
	_build_nil_sagar_dwip()
	_build_vehicles()
	_build_partner_npc()
	_build_player()
	_setup_living_city_module()
	_build_job_markers()
	_build_mobile_hud()
	_build_phone_ui()
	_build_login_screen()
	_apply_graphics_setting()
	_apply_time_of_day()
	call_deferred("_init_custom_hud_layout")
	_try_auto_login()


func _setup_living_city_module() -> void:
	if ResourceLoader.exists("res://scripts/npc_traffic_manager.gd"):
		var scr := load("res://scripts/npc_traffic_manager.gd")
		if scr:
			npc_manager = Node3D.new()
			npc_manager.set_script(scr)
			add_child(npc_manager)
			npc_manager.call("setup", player)
			npc_manager.connect("wanted_changed", _on_wanted_changed)
			npc_manager.connect("police_arrested", _on_police_arrested)
			npc_manager.connect("city_alert", _show_toast)


func _on_wanted_changed(lvl: int) -> void:
	current_wanted_stars = lvl
	if wanted_label:
		wanted_label.text = "WANTED: " + "*".repeat(lvl) if lvl > 0 else ""


func _on_police_arrested(fine: int) -> void:
	player_coins = max(player_coins - fine, 0)
	_update_coin_labels()
	_sfx_horn()
	_show_toast("Caught by Police! Fine paid: -%d Coins" % fine)
	_supabase_sync_coins()



# ==========================================
# Local Session Auto-Login & Persistence
# ==========================================
func _save_local_session() -> void:
	var data := {
		"logged_in": is_logged_in,
		"is_guest": is_guest,
		"username": player_username,
		"access_token": auth_access_token,
		"user_id": auth_user_id,
		"coins": player_coins,
		"special_coins": special_coins,
		"happiness": partner_happiness,
		"owned_items": owned_items,
		"char_height": char_height,
		"char_build": char_build,
		"skin_idx": skin_idx,
		"hair_idx": hair_idx,
		"shirt_hex": current_shirt_color.to_html()
	}
	var f := FileAccess.open(SESSION_SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _try_auto_login() -> void:
	if not FileAccess.file_exists(SESSION_SAVE_PATH):
		return
	var f := FileAccess.open(SESSION_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not bool(data.get("logged_in", false)):
		return
	is_logged_in = true
	is_guest = bool(data.get("is_guest", true))
	player_username = str(data.get("username", "Guest"))
	auth_access_token = str(data.get("access_token", ""))
	auth_user_id = str(data.get("user_id", ""))
	player_coins = int(data.get("coins", 200))
	special_coins = int(data.get("special_coins", 0))
	partner_happiness = int(data.get("happiness", 55))
	char_height = float(data.get("char_height", 1.0))
	char_build = float(data.get("char_build", 1.0))
	skin_idx = int(data.get("skin_idx", 1))
	hair_idx = int(data.get("hair_idx", 0))
	var hex := str(data.get("shirt_hex", ""))
	if not hex.is_empty():
		_apply_outfit_color(Color.html(hex))
	var saved_owned = data.get("owned_items", [])
	if typeof(saved_owned) == TYPE_ARRAY:
		owned_items.clear()
		for it in saved_owned:
			owned_items.append(str(it))
	_apply_character_appearance()
	_update_coin_labels()
	if phone_happy_bar:
		phone_happy_bar.value = partner_happiness
		phone_happy_lbl.text = "Partner Happiness: %d%%" % partner_happiness
	if login_overlay:
		login_overlay.visible = false
	_show_toast("Welcome back, " + player_username + "!")


func _logout_account() -> void:
	is_logged_in = false
	is_guest = true
	auth_access_token = ""
	auth_user_id = ""
	if FileAccess.file_exists(SESSION_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_SAVE_PATH))
	settings_open = false
	settings_panel.visible = false
	login_overlay.visible = true
	login_status_lbl.text = "Logged out. Sign in again anytime."

# ==========================================
# Procedural Audio Synth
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
		buf[i] = Vector2(s * env, s * env)
	sfx_playback.push_buffer(buf)


func _sfx_click() -> void: _play_tone(640.0, 420.0, 0.045, 0.20)
func _sfx_jump() -> void: _play_tone(220.0, 520.0, 0.14, 0.24)
func _sfx_step() -> void: _play_tone(115.0, 62.0, 0.04, 0.14, 0.45)
func _sfx_type() -> void: _play_tone(780.0, 680.0, 0.018, 0.09)
func _sfx_horn() -> void: _play_tone(390.0, 385.0, 0.22, 0.28)
func _sfx_coin() -> void: _play_tone(587.0, 880.0, 0.18, 0.28)


# ==========================================
# Supabase Auth, Character Cloud Save & Live Admin Missions
# ==========================================
func _setup_http() -> void:
	http_req = HTTPRequest.new()
	add_child(http_req)
	http_req.request_completed.connect(_on_http_completed)


func _supabase_auth(is_signup: bool) -> void:
	var email := email_input.text.strip_edges()
	var pwd := pass_input.text.strip_edges()
	if email.is_empty() or pwd.length() < 6:
		login_status_lbl.text = "Enter valid email & password (min 6 chars)."
		return
	login_status_lbl.text = "Connecting to Supabase..."
	var endpoint := "/auth/v1/signup" if is_signup else "/auth/v1/token?grant_type=password"
	var headers := PackedStringArray(["apikey: " + SUPABASE_ANON_KEY, "Content-Type: application/json"])
	var body := JSON.stringify({"email": email, "password": pwd})
	pending_http_action = "signup" if is_signup else "login"
	http_req.request(SUPABASE_URL + endpoint, headers, HTTPClient.METHOD_POST, body)


func _supabase_sync_coins() -> void:
	if is_guest or auth_access_token.is_empty():
		return
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_ANON_KEY,
		"Authorization: Bearer " + auth_access_token,
		"Content-Type: application/json",
		"Prefer: resolution=merge-duplicates"
	])
	var body := JSON.stringify({
		"id": auth_user_id,
		"username": player_username,
		"display_name": player_username,
		"coins": player_coins,
		"special_coins": special_coins
	})
	pending_http_action = "sync_coins"
	http_req.request(SUPABASE_URL + "/rest/v1/players", headers, HTTPClient.METHOD_POST, body)


func _supabase_save_character() -> void:
	_save_local_session()
	if is_guest or auth_access_token.is_empty():
		_show_toast("Look applied! Login to save permanently to cloud.")
		return
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_ANON_KEY,
		"Authorization: Bearer " + auth_access_token,
		"Content-Type: application/json",
		"Prefer: resolution=merge-duplicates"
	])
	var body := JSON.stringify({
		"player_id": auth_user_id,
		"face_values": {"skin_idx": skin_idx, "hair_idx": hair_idx},
		"body_sliders": {"height": char_height, "build": char_build},
		"equipped_items": {"shirt_hex": current_shirt_color.to_html()}
	})
	pending_http_action = "save_char"
	http_req.request(SUPABASE_URL + "/rest/v1/characters", headers, HTTPClient.METHOD_POST, body)


func _supabase_fetch_published_missions() -> void:
	var headers := PackedStringArray(["apikey: " + SUPABASE_ANON_KEY])
	if not auth_access_token.is_empty():
		headers.append("Authorization: Bearer " + auth_access_token)
	pending_http_action = "fetch_missions"
	http_req.request(SUPABASE_URL + "/rest/v1/missions?status=eq.published&order=created_at.desc&limit=3", headers, HTTPClient.METHOD_GET)


func _on_http_completed(_res: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if pending_http_action == "login" or pending_http_action == "signup":
		if code >= 200 and code < 300 and typeof(parsed) == TYPE_DICTIONARY:
			auth_access_token = str(parsed.get("access_token", ""))
			var user_obj = parsed.get("user", {})
			if typeof(user_obj) == TYPE_DICTIONARY:
				auth_user_id = str(user_obj.get("id", ""))
			if auth_access_token.is_empty():
				login_status_lbl.text = "Account created! Now tap LOGIN."
				return
			is_guest = false
			is_logged_in = true
			var u := user_input.text.strip_edges()
			player_username = u if not u.is_empty() else email_input.text.split("@")[0]
			login_overlay.visible = false
			_save_local_session()
			_show_toast("Welcome " + player_username + "!")
			_supabase_sync_coins()
		else:
			login_status_lbl.text = "Auth failed (" + str(code) + "). Check email/password or play Guest."
	elif pending_http_action == "save_char":
		if code >= 200 and code < 300:
			_show_toast("Character saved to Supabase Cloud!")
	elif pending_http_action == "fetch_missions":
		if code >= 200 and code < 300 and typeof(parsed) == TYPE_ARRAY and parsed.size() > 0:
			var latest: Dictionary = parsed[0]
			phone_mission_lbl.text = "LIVE ADMIN MISSION: %s (+%d Coins)\n%s" % [str(latest.get("title", "")), int(latest.get("reward_coins", 100)), str(latest.get("description", ""))]
		else:
			phone_mission_lbl.text = "No live admin missions yet — approve one in Admin Dashboard!"


# ==========================================
# Multiplayer (ENet 2-4 Friends)
# ==========================================
func _setup_multiplayer_signals() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_ok)
	multiplayer.connection_failed.connect(_on_connection_failed)


func _get_local_ip() -> String:
	for addr in IP.get_local_addresses():
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
	return "127.0.0.1"


func _mp_host_match() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(MP_PORT, 4)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		mp_active = true
		var ip := _get_local_ip()
		phone_mp_status_lbl.text = "HOSTING ON IP: %s (Port %d)\nFriends on same Wi-Fi/Hotspot can join!" % [ip, MP_PORT]
		_show_toast("Room Hosted: " + ip)
	else:
		phone_mp_status_lbl.text = "Could not host room (err " + str(err) + ")"


func _mp_join_match() -> void:
	var ip := phone_mp_ip_input.text.strip_edges()
	if ip.is_empty():
		phone_mp_status_lbl.text = "Enter Host's IP address first!"
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, MP_PORT)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		phone_mp_status_lbl.text = "Connecting to " + ip + "..."
	else:
		phone_mp_status_lbl.text = "Failed to connect (" + str(err) + ")"


func _on_peer_connected(id: int) -> void: _show_toast("Friend joined! (ID: " + str(id) + ")")
func _on_peer_disconnected(id: int) -> void:
	if remote_players.has(id):
		if is_instance_valid(remote_players[id]["root"]):
			remote_players[id]["root"].queue_free()
		remote_players.erase(id)
	_show_toast("Friend left match.")
func _on_connected_ok() -> void:
	mp_active = true
	phone_mp_status_lbl.text = "CONNECTED! Live in multiplayer!"
	_show_toast("Joined Multiplayer Room!")
func _on_connection_failed() -> void:
	mp_active = false
	phone_mp_status_lbl.text = "Connection failed. Check IP & Wi-Fi."


@rpc("any_peer", "unreliable")
func _rpc_sync_player(pos: Vector3, yaw: float, uname: String, shirt_col: Color) -> void:
	var sid := multiplayer.get_remote_sender_id()
	if not remote_players.has(sid):
		var root := _create_remote_humanoid(uname, shirt_col)
		root.position = pos
		add_child(root)
		remote_players[sid] = {"root": root, "target_pos": pos, "target_yaw": yaw}
	else:
		remote_players[sid]["target_pos"] = pos
		remote_players[sid]["target_yaw"] = yaw


@rpc("any_peer", "call_local", "reliable")
func _rpc_group_chat(sender_name: String, msg: String) -> void:
	var line := sender_name + ": " + msg
	phone_mp_chat_log.text = (phone_mp_chat_log.text + "\n" + line).strip_edges()
	if not phone_open:
		_show_toast(line)


func _create_remote_humanoid(uname: String, shirt_col: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(_make_capsule_mesh(0.22, 0.62, Vector3(0, 1.12, 0), shirt_col))
	n.add_child(_make_capsule_mesh(0.20, 0.30, Vector3(0, 0.76, 0), Color(0.16, 0.20, 0.30)))
	n.add_child(_make_capsule_mesh(0.08, 0.56, Vector3(-0.12, 0.38, 0), Color(0.16, 0.20, 0.30)))
	n.add_child(_make_capsule_mesh(0.08, 0.56, Vector3(0.12, 0.38, 0), Color(0.16, 0.20, 0.30)))
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.185
	sph.height = 0.37
	head.mesh = sph
	head.position = Vector3(0, 1.60, 0)
	head.material_override = _make_mat(Color(0.82, 0.62, 0.46))
	n.add_child(head)
	var tag := Label3D.new()
	tag.text = uname
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 42
	tag.modulate = Color(0.45, 0.95, 1.0)
	tag.outline_size = 8
	n.add_child(tag)
	return n


# ==========================================
# Helpers & 3D World
# ==========================================
func _make_mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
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


func _paint_glb_vehicle(node: Node, body_color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var nm := mi.name.to_lower()
		if nm.contains("wheel") or nm.contains("tire"):
			mi.material_override = _make_mat(Color(0.10, 0.10, 0.12), 0.85, 0.1)
		elif nm.contains("glass") or nm.contains("window") or nm.contains("windshield"):
			mi.material_override = _make_mat(Color(0.12, 0.24, 0.36), 0.12, 0.5)
		elif nm.contains("light") or nm.contains("lamp"):
			var lm := _make_mat(Color(1.0, 0.95, 0.70), 0.1)
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.92, 0.60)
			mi.material_override = lm
		else:
			mi.material_override = _make_mat(body_color, 0.28, 0.35)
	for child in node.get_children():
		_paint_glb_vehicle(child, body_color)


func _try_load_glb(res_path: String, scale_vec: Vector3, rot_y: float = PI) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var scene := load(res_path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst:
		inst.scale = scale_vec
		inst.rotation.y = rot_y
	return inst


func _build_environment() -> void:
	world_env_res = Environment.new()
	world_env_res.background_mode = Environment.BG_COLOR
	world_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world_env := WorldEnvironment.new()
	world_env.environment = world_env_res
	add_child(world_env)
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-46, 35, 0)
	sun_light.shadow_enabled = true
	add_child(sun_light)


func _apply_time_of_day() -> void:
	var labels := ["DAY", "SUNSET", "NIGHT"]
	if set_time_btn:
		_set_btn_text(set_time_btn, "Time of Day: " + labels[time_of_day])
	if time_of_day == 0:
		world_env_res.background_color = Color(0.42, 0.69, 0.94)
		world_env_res.ambient_light_color = Color(0.75, 0.82, 0.92)
		world_env_res.ambient_light_energy = 0.38
		sun_light.light_color = Color(1.0, 0.96, 0.88)
		sun_light.light_energy = 0.85
		sun_light.rotation_degrees = Vector3(-46, 35, 0)
	elif time_of_day == 1:
		world_env_res.background_color = Color(0.88, 0.46, 0.32)
		world_env_res.ambient_light_color = Color(0.92, 0.58, 0.42)
		world_env_res.ambient_light_energy = 0.32
		sun_light.light_color = Color(1.0, 0.68, 0.40)
		sun_light.light_energy = 0.72
		sun_light.rotation_degrees = Vector3(-16, 55, 0)
	else:
		world_env_res.background_color = Color(0.05, 0.08, 0.18)
		world_env_res.ambient_light_color = Color(0.18, 0.24, 0.40)
		world_env_res.ambient_light_energy = 0.28
		sun_light.light_color = Color(0.55, 0.68, 0.95)
		sun_light.light_energy = 0.32
		sun_light.rotation_degrees = Vector3(-60, -25, 0)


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


func _add_invisible_wall(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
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
	var bulb := _make_box_mesh(Vector3(0.55, 0.22, 0.55), pos + Vector3(0, 4.55, 0), Color(1.0, 0.94, 0.65), 0.1)
	var bmat := bulb.material_override as StandardMaterial3D
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.92, 0.55)
	bmat.emission_energy_multiplier = 1.4
	add_child(bulb)


func _build_nil_sagar_dwip() -> void:
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(900, 900)
	sea.mesh = sea_mesh
	sea.position = Vector3(0, -1.2, 0)
	sea.material_override = _make_mat(Color(0.07, 0.40, 0.70), 0.2)
	add_child(sea)

	_add_box_static(Vector3(0, -0.75, 0), Vector3(210, 0.5, 210), Color(0.86, 0.77, 0.52))
	_add_box_static(Vector3(0, -0.5, 0), Vector3(185, 1.0, 185), Color(0.22, 0.52, 0.24))

	_add_invisible_wall(Vector3(0, 12, -ISLAND_LIMIT), Vector3(200, 30, 2))
	_add_invisible_wall(Vector3(0, 12, ISLAND_LIMIT), Vector3(200, 30, 2))
	_add_invisible_wall(Vector3(-ISLAND_LIMIT, 12, 0), Vector3(2, 30, 200))
	_add_invisible_wall(Vector3(ISLAND_LIMIT, 12, 0), Vector3(2, 30, 200))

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

	for i in range(-58, 60, 8):
		if abs(i) > 7:
			add_child(_make_box_mesh(Vector3(0.25, 0.01, 3.2), Vector3(0, 0.024, i), Color(0.92, 0.92, 0.92)))
			add_child(_make_box_mesh(Vector3(3.2, 0.01, 0.25), Vector3(i, 0.024, 0), Color(0.92, 0.92, 0.92)))

	for z_pos in [-40, -20, 20, 40]:
		_add_street_lamp(Vector3(6.6, 0, z_pos))
		_add_street_lamp(Vector3(-6.6, 0, z_pos))

	_add_house(Vector3(-16, 2.5, -16), Vector3(10, 5, 10), Color(0.84, 0.74, 0.58), Color(0.55, 0.24, 0.18), "DAS HOME")
	_add_house(Vector3(17, 4.5, -17), Vector3(12, 9, 12), Color(0.88, 0.68, 0.72), Color(0.45, 0.22, 0.32), "PAL VILLA")
	_add_house(Vector3(-17, 2.0, 16), Vector3(12, 4, 8), Color(0.80, 0.28, 0.22), Color(0.92, 0.78, 0.18), "PETROL PUMP")
	_add_house(Vector3(17, 2.5, 16), Vector3(10, 5, 10), Color(0.26, 0.52, 0.74), Color(0.18, 0.32, 0.48), "PHONE SHOP")
	_add_house(Vector3(-34, 2.5, -16), Vector3(12, 5, 10), Color(0.76, 0.58, 0.36), Color(0.45, 0.32, 0.18), "SAGAR BAZAR")
	_add_house(Vector3(36, 3.0, 18), Vector3(14, 6, 10), Color(0.86, 0.80, 0.62), Color(0.24, 0.40, 0.58), "VIDYA PARA")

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

	for layer in [
		{"pos": Vector3(0, 7, -64), "r_bot": 24.0, "r_top": 10.0, "h": 14.0, "col": Color(0.26, 0.42, 0.24)},
		{"pos": Vector3(0, 17, -64), "r_bot": 11.0, "r_top": 2.5, "h": 8.0, "col": Color(0.34, 0.46, 0.30)},
		{"pos": Vector3(19, 5.5, -62), "r_bot": 15.0, "r_top": 4.0, "h": 11.0, "col": Color(0.28, 0.44, 0.26)},
		{"pos": Vector3(-19, 5.5, -62), "r_bot": 15.0, "r_top": 4.0, "h": 11.0, "col": Color(0.24, 0.40, 0.22)}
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
	_add_signboard(Vector3(0, 23, -64), "MEGH CHUDA PAHAR")

	for t_pos in [
		Vector3(-12, 0, -30), Vector3(-26, 0, -30), Vector3(12, 0, -32), Vector3(28, 0, -28),
		Vector3(30, 0, -10), Vector3(32, 0, 8), Vector3(-26, 0, 26), Vector3(-56, 0, 28),
		Vector3(-28, 0, 48), Vector3(-50, 0, 52), Vector3(14, 0, 34), Vector3(28, 0, 38),
		Vector3(-14, 0, 38), Vector3(48, 0, -18), Vector3(-48, 0, -6)
	]:
		_add_tree(t_pos, 1.0)


func _build_vehicles() -> void:
	var bike := CharacterBody3D.new()
	bike.position = Vector3(3.4, 0.1, 0)
	bike.floor_max_angle = deg_to_rad(42)
	var bike_col := CollisionShape3D.new()
	var b_shape := CapsuleShape3D.new()
	b_shape.radius = 0.55
	b_shape.height = 1.6
	bike_col.shape = b_shape
	bike_col.position = Vector3(0, 0.65, 0)
	bike.add_child(bike_col)
	var bike_glb := _try_load_glb("res://assets/models/bike.glb", Vector3(1.1, 1.1, 1.1), PI)
	if bike_glb:
		_paint_glb_vehicle(bike_glb, Color(0.86, 0.12, 0.14))
		bike.add_child(bike_glb)
	else:
		bike.add_child(_make_box_mesh(Vector3(0.42, 0.42, 1.65), Vector3(0, 0.62, 0), Color(0.86, 0.14, 0.14), 0.3))
	add_child(bike)
	vehicles.append({"node": bike, "glb": bike_glb, "name": "Bike", "max_speed": 22.0, "turn_speed": 2.5, "seat_offset": Vector3(0, 0.48, 0.15), "hide_driver": false, "spawn": Vector3(3.4, 0.2, 0)})

	var car := CharacterBody3D.new()
	car.position = Vector3(-3.6, 0.1, -6)
	car.floor_max_angle = deg_to_rad(42)
	var car_col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.9, 1.4, 3.8)
	car_col.shape = c_shape
	car_col.position = Vector3(0, 0.75, 0)
	car.add_child(car_col)
	var car_glb := _try_load_glb("res://assets/models/car.glb", Vector3(1.15, 1.15, 1.15), PI)
	if car_glb:
		_paint_glb_vehicle(car_glb, Color(0.95, 0.72, 0.10))
		car.add_child(car_glb)
	else:
		car.add_child(_make_box_mesh(Vector3(1.95, 0.66, 3.9), Vector3(0, 0.64, 0), Color(0.94, 0.74, 0.12), 0.32))
	add_child(car)
	vehicles.append({"node": car, "glb": car_glb, "name": "Car", "max_speed": 26.0, "turn_speed": 2.0, "seat_offset": Vector3(0, 0.45, 0.1), "hide_driver": true, "spawn": Vector3(-3.6, 0.2, -6)})


func _build_partner_npc() -> void:
	partner_node = Node3D.new()
	partner_node.position = Vector3(13.0, 0.0, -9.5)
	var skin := Color(0.86, 0.68, 0.54)
	var dress := Color(0.86, 0.22, 0.45)
	var hair := Color(0.08, 0.06, 0.06)
	partner_node.add_child(_make_capsule_mesh(0.18, 0.60, Vector3(0, 1.12, 0), dress))
	var skirt := MeshInstance3D.new()
	var s_cone := CylinderMesh.new()
	s_cone.top_radius = 0.19
	s_cone.bottom_radius = 0.31
	s_cone.height = 0.56
	skirt.mesh = s_cone
	skirt.position = Vector3(0, 0.58, 0)
	skirt.material_override = _make_mat(Color(0.74, 0.16, 0.36))
	partner_node.add_child(skirt)
	partner_node.add_child(_make_capsule_mesh(0.06, 0.50, Vector3(-0.25, 1.12, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.06, 0.50, Vector3(0.25, 1.12, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.068, 0.36, Vector3(-0.10, 0.18, 0), skin))
	partner_node.add_child(_make_capsule_mesh(0.068, 0.36, Vector3(0.10, 0.18, 0), skin))
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.175
	sph.height = 0.35
	head.mesh = sph
	head.position = Vector3(0, 1.58, 0)
	head.material_override = _make_mat(skin)
	partner_node.add_child(head)
	var h_cap := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.19
	hs.height = 0.35
	h_cap.mesh = hs
	h_cap.position = Vector3(0, 1.62, 0.04)
	h_cap.material_override = _make_mat(hair)
	partner_node.add_child(h_cap)
	partner_node.add_child(_make_capsule_mesh(0.13, 0.44, Vector3(0, 1.38, 0.14), hair))
	var tag := Label3D.new()
	tag.text = "Partner"
	tag.position = Vector3(0, 2.18, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 40
	tag.modulate = Color(1.0, 0.72, 0.84)
	tag.outline_size = 8
	partner_node.add_child(tag)
	add_child(partner_node)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.0, 8)
	player.floor_max_angle = deg_to_rad(42)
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

	var skin: Color = skin_palette[skin_idx]
	var hair: Color = hair_palette[hair_idx]
	var pants := Color(0.16, 0.20, 0.30)
	var shoes := Color(0.12, 0.12, 0.14)

	torso_mesh = _make_capsule_mesh(0.21, 0.62, Vector3(0, 1.12, 0), current_shirt_color)
	body_root.add_child(torso_mesh)
	body_root.add_child(_make_box_mesh(Vector3(0.14, 0.40, 0.27), Vector3(0, 1.12, -0.08), Color(0.94, 0.95, 0.98)))
	neck_mesh_ref = _make_capsule_mesh(0.075, 0.20, Vector3(0, 1.44, 0), skin)
	body_root.add_child(neck_mesh_ref)
	body_root.add_child(_make_capsule_mesh(0.19, 0.30, Vector3(0, 0.76, 0), pants))

	head_mesh_ref = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	head_mesh_ref.mesh = sph
	head_mesh_ref.position = Vector3(0, 1.60, 0)
	head_mesh_ref.material_override = _make_mat(skin)
	body_root.add_child(head_mesh_ref)

	hair_mesh_ref = MeshInstance3D.new()
	var h_sph := SphereMesh.new()
	h_sph.radius = 0.19
	h_sph.height = 0.29
	hair_mesh_ref.mesh = h_sph
	hair_mesh_ref.position = Vector3(0, 1.67, 0.03)
	hair_mesh_ref.material_override = _make_mat(hair)
	body_root.add_child(hair_mesh_ref)
	body_root.add_child(_make_box_mesh(Vector3(0.24, 0.055, 0.05), Vector3(0, 1.62, -0.165), Color(0.08, 0.08, 0.10), 0.15))

	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.27, 1.35, 0)
	left_sleeve_mesh = _make_capsule_mesh(0.072, 0.32, Vector3(0, -0.14, 0), current_shirt_color)
	left_arm.add_child(left_sleeve_mesh)
	left_hand_mesh = _make_capsule_mesh(0.06, 0.28, Vector3(0, -0.39, 0), skin)
	left_arm.add_child(left_hand_mesh)
	body_root.add_child(left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.27, 1.35, 0)
	right_sleeve_mesh = _make_capsule_mesh(0.072, 0.32, Vector3(0, -0.14, 0), current_shirt_color)
	right_arm.add_child(right_sleeve_mesh)
	right_hand_mesh = _make_capsule_mesh(0.06, 0.28, Vector3(0, -0.39, 0), skin)
	right_arm.add_child(right_hand_mesh)
	body_root.add_child(right_arm)

	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.115, 0.68, 0)
	left_leg.add_child(_make_capsule_mesh(0.085, 0.58, Vector3(0, -0.28, 0), pants))
	left_leg.add_child(_make_box_mesh(Vector3(0.15, 0.11, 0.24), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(left_leg)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.115, 0.68, 0)
	right_leg.add_child(_make_capsule_mesh(0.085, 0.58, Vector3(0, -0.28, 0), pants))
	right_leg.add_child(_make_box_mesh(Vector3(0.15, 0.11, 0.24), Vector3(0, -0.62, -0.04), shoes))
	body_root.add_child(right_leg)

	gps_arrow = Node3D.new()
	gps_arrow.position = Vector3(0, 2.45, 0)
	var arrow_mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.20
	cone.height = 0.60
	arrow_mesh.mesh = cone
	arrow_mesh.rotation_degrees.x = -90
	var gmat := _make_mat(Color(0.10, 0.96, 0.85), 0.15)
	gmat.emission_enabled = true
	gmat.emission = Color(0.10, 0.96, 0.85)
	arrow_mesh.material_override = gmat
	gps_arrow.add_child(arrow_mesh)
	gps_arrow.visible = false
	player.add_child(gps_arrow)

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.48, 0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = 66.0
	camera.position = Vector3(0.42, 0.32, 2.85)
	camera.current = true
	camera_pivot.add_child(camera)
	add_child(player)


func _apply_character_appearance() -> void:
	char_rig.scale = Vector3(char_build, char_height, char_build)
	var smat := _make_mat(skin_palette[skin_idx])
	head_mesh_ref.material_override = smat
	neck_mesh_ref.material_override = smat
	left_hand_mesh.material_override = smat
	right_hand_mesh.material_override = smat
	hair_mesh_ref.material_override = _make_mat(hair_palette[hair_idx])
	if phone_char_info_lbl:
		phone_char_info_lbl.text = "Height: %.2fx  |  Build: %.2fx  |  Skin #%d  |  Hair #%d" % [char_height, char_build, skin_idx + 1, hair_idx + 1]


func _apply_outfit_color(col: Color) -> void:
	current_shirt_color = col
	var mat := _make_mat(col, 0.72)
	torso_mesh.material_override = mat
	left_sleeve_mesh.material_override = mat
	right_sleeve_mesh.material_override = mat


func _build_job_markers() -> void:
	job_beacon = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.4
	cyl.bottom_radius = 1.4
	cyl.height = 14.0
	job_beacon.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.12, 0.95, 0.78, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.95, 0.78)
	job_beacon.material_override = mat
	job_beacon.visible = false
	add_child(job_beacon)


func _start_or_cancel_job() -> void:
	_sfx_click()
	if job_active:
		job_active = false
		job_beacon.visible = false
		gps_arrow.visible = false
		minimap_job_dot.visible = false
		btn_job_label.text = "JOB"
		_show_toast("Delivery cancelled.")
		return
	var spot: Dictionary = delivery_spots[randi() % delivery_spots.size()]
	job_active = true
	job_target_name = str(spot["name"])
	job_target_pos = spot["pos"]
	job_beacon.position = job_target_pos + Vector3(0, 7.0, 0)
	job_beacon.visible = true
	gps_arrow.visible = true
	minimap_job_dot.visible = true
	btn_job_label.text = "CANCEL"
	_show_toast("Deliver Parcel to " + job_target_name + " (+150 Coins)!")


func _show_toast(msg: String) -> void:
	if toast_label:
		toast_label.text = msg
		toast_label.visible = true
		toast_timer = 3.5


# ==========================================
# In-Game Phone (4 Tabs: Partner, Store, Character Creator, Multiplayer)
# ==========================================
func _build_phone_ui() -> void:
	phone_overlay = ColorRect.new()
	phone_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	phone_overlay.color = Color(0.02, 0.04, 0.08, 0.80)
	phone_overlay.visible = false
	hud_root.add_child(phone_overlay)

	var frame := Panel.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -350
	frame.offset_right = 350
	frame.offset_top = -245
	frame.offset_bottom = 245
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.10, 0.16, 1.0)
	st.set_corner_radius_all(24)
	st.border_width_left = 3
	st.border_width_right = 3
	st.border_width_top = 3
	st.border_width_bottom = 3
	st.border_color = Color(0.35, 0.72, 1.0, 0.75)
	frame.add_theme_stylebox_override("panel", st)
	phone_overlay.add_child(frame)

	# 4 Tabs + Close
	var tab_specs := [
		{"t": "PARTNER", "x": 16, "w": 128, "i": 0},
		{"t": "STORE", "x": 152, "w": 115, "i": 1},
		{"t": "CHAR", "x": 275, "w": 115, "i": 2},
		{"t": "MULTI", "x": 398, "w": 130, "i": 3}
	]
	for ts in tab_specs:
		var tb := Button.new()
		tb.text = ts["t"]
		tb.position = Vector2(ts["x"], 16)
		tb.size = Vector2(ts["w"], 44)
		var ti: int = ts["i"]
		tb.pressed.connect(func(): _switch_phone_tab(ti))
		frame.add_child(tb)

	var b_x := Button.new()
	b_x.text = "CLOSE"
	b_x.position = Vector2(586, 16)
	b_x.size = Vector2(96, 44)
	b_x.pressed.connect(func():
		phone_open = false
		phone_overlay.visible = false
		_sfx_click()
	)
	frame.add_child(b_x)

	# --- TAB 0: PARTNER + LIVE ADMIN MISSIONS ---
	phone_tab_partner = Control.new()
	phone_tab_partner.position = Vector2(20, 74)
	phone_tab_partner.size = Vector2(660, 400)
	frame.add_child(phone_tab_partner)

	phone_happy_lbl = Label.new()
	phone_happy_lbl.text = "Partner Happiness: 55%"
	phone_happy_lbl.add_theme_font_size_override("font_size", 20)
	phone_happy_lbl.modulate = Color(1.0, 0.62, 0.80)
	phone_tab_partner.add_child(phone_happy_lbl)

	phone_happy_bar = ProgressBar.new()
	phone_happy_bar.position = Vector2(0, 30)
	phone_happy_bar.size = Vector2(660, 24)
	phone_happy_bar.value = partner_happiness
	phone_tab_partner.add_child(phone_happy_bar)

	phone_mission_lbl = Label.new()
	phone_mission_lbl.position = Vector2(0, 64)
	phone_mission_lbl.size = Vector2(510, 70)
	phone_mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_mission_lbl.modulate = Color(0.55, 0.95, 0.72)
	phone_mission_lbl.text = "Tap REFRESH to check approved missions from Admin Dashboard!"
	phone_tab_partner.add_child(phone_mission_lbl)

	var b_ref := Button.new()
	b_ref.text = "REFRESH"
	b_ref.position = Vector2(525, 68)
	b_ref.size = Vector2(135, 44)
	b_ref.pressed.connect(_supabase_fetch_published_missions)
	phone_tab_partner.add_child(b_ref)

	phone_chat_log = Label.new()
	phone_chat_log.position = Vector2(0, 146)
	phone_chat_log.size = Vector2(660, 105)
	phone_chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_chat_log.text = "Partner: Hey! Phone-e message korle ami reply debo!"
	phone_tab_partner.add_child(phone_chat_log)

	var r1 := Button.new()
	r1.text = "Kemon acho?"
	r1.position = Vector2(0, 265)
	r1.size = Vector2(205, 48)
	r1.pressed.connect(func(): _partner_chat("Kemon acho?", "Bhalo achi! Tomake miss korchilam! (+5%)", 5))
	phone_tab_partner.add_child(r1)

	var r2 := Button.new()
	r2.text = "Cholo date-e jai!"
	r2.position = Vector2(220, 265)
	r2.size = Vector2(205, 48)
	r2.pressed.connect(func(): _partner_chat("Cholo date-e jai!", "Darun idea! Darpan Jheel-e jabo! (+8%)", 8))
	phone_tab_partner.add_child(r2)

	var r3 := Button.new()
	r3.text = "SEND GIFT (100 Coins)"
	r3.position = Vector2(440, 265)
	r3.size = Vector2(220, 48)
	r3.pressed.connect(func():
		if player_coins < 100:
			_show_toast("Need 100 Coins!")
			return
		player_coins -= 100
		_update_coin_labels()
		_partner_chat("Sent a Surprise Gift!", "Aww thank you so much!! (+20% Happiness)", 20)
		_supabase_sync_coins()
	)
	phone_tab_partner.add_child(r3)

	# --- TAB 1: IN-GAME STORE ---
	phone_tab_store = Control.new()
	phone_tab_store.position = Vector2(20, 74)
	phone_tab_store.size = Vector2(660, 400)
	phone_tab_store.visible = false
	frame.add_child(phone_tab_store)

	phone_store_bal_lbl = Label.new()
	phone_store_bal_lbl.add_theme_font_size_override("font_size", 20)
	phone_store_bal_lbl.modulate = Color(1.0, 0.88, 0.25)
	phone_tab_store.add_child(phone_store_bal_lbl)

	var store_catalog := [
		{"id": "outfit_red", "name": "Red Racing Jacket (150 Coins)", "price": 150, "type": "outfit", "col": Color(0.84, 0.16, 0.18)},
		{"id": "outfit_gold", "name": "Festive Gold Kurta (300 Coins)", "price": 300, "type": "outfit", "col": Color(0.92, 0.72, 0.16)},
		{"id": "outfit_black", "name": "Midnight Street Hoodie (250 Coins)", "price": 250, "type": "outfit", "col": Color(0.14, 0.14, 0.18)},
		{"id": "paint_car_cyan", "name": "Neon Cyan Car Paint (200 Coins)", "price": 200, "type": "car_paint", "col": Color(0.08, 0.78, 0.88)},
		{"id": "paint_bike_gold", "name": "Royal Gold Bike Paint (200 Coins)", "price": 200, "type": "bike_paint", "col": Color(0.96, 0.78, 0.12)}
	]
	for idx in range(store_catalog.size()):
		var item: Dictionary = store_catalog[idx]
		var btn := Button.new()
		btn.text = str(item["name"])
		btn.position = Vector2(0, 42 + idx * 62)
		btn.size = Vector2(660, 52)
		btn.pressed.connect(func(): _buy_or_equip_item(item))
		phone_tab_store.add_child(btn)

	# --- TAB 2: CHARACTER CREATOR (Phase 4 Body Sliders + Skin/Hair + Cloud Save) ---
	phone_tab_char = Control.new()
	phone_tab_char.position = Vector2(20, 74)
	phone_tab_char.size = Vector2(660, 400)
	phone_tab_char.visible = false
	frame.add_child(phone_tab_char)

	phone_char_info_lbl = Label.new()
	phone_char_info_lbl.add_theme_font_size_override("font_size", 20)
	phone_char_info_lbl.modulate = Color(0.65, 0.88, 1.0)
	phone_char_info_lbl.text = "Height: 1.00x  |  Build: 1.00x  |  Skin #2  |  Hair #1"
	phone_tab_char.add_child(phone_char_info_lbl)

	var c_btns := [
		{"t": "HEIGHT -", "x": 0, "y": 48, "w": 155, "fn": func(): char_height = clamp(char_height - 0.05, 0.85, 1.20); _apply_character_appearance(); _sfx_click()},
		{"t": "HEIGHT +", "x": 168, "y": 48, "w": 155, "fn": func(): char_height = clamp(char_height + 0.05, 0.85, 1.20); _apply_character_appearance(); _sfx_click()},
		{"t": "BUILD -", "x": 336, "y": 48, "w": 155, "fn": func(): char_build = clamp(char_build - 0.05, 0.85, 1.25); _apply_character_appearance(); _sfx_click()},
		{"t": "BUILD +", "x": 504, "y": 48, "w": 155, "fn": func(): char_build = clamp(char_build + 0.05, 0.85, 1.25); _apply_character_appearance(); _sfx_click()},
		{"t": "CHANGE SKIN TONE", "x": 0, "y": 120, "w": 323, "fn": func(): skin_idx = (skin_idx + 1) % skin_palette.size(); _apply_character_appearance(); _sfx_click()},
		{"t": "CHANGE HAIR COLOR", "x": 336, "y": 120, "w": 323, "fn": func(): hair_idx = (hair_idx + 1) % hair_palette.size(); _apply_character_appearance(); _sfx_click()},
		{"t": "SAVE CHARACTER TO SUPABASE CLOUD", "x": 0, "y": 210, "w": 660, "fn": func(): _sfx_coin(); _supabase_save_character()}
	]
	for cb in c_btns:
		var b := Button.new()
		b.text = cb["t"]
		b.position = Vector2(cb["x"], cb["y"])
		b.size = Vector2(cb["w"], 56)
		b.pressed.connect(cb["fn"])
		phone_tab_char.add_child(b)

	# --- TAB 3: MULTIPLAYER ---
	phone_tab_mp = Control.new()
	phone_tab_mp.position = Vector2(20, 74)
	phone_tab_mp.size = Vector2(660, 400)
	phone_tab_mp.visible = false
	frame.add_child(phone_tab_mp)

	phone_mp_status_lbl = Label.new()
	phone_mp_status_lbl.size = Vector2(660, 56)
	phone_mp_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_mp_status_lbl.text = "2-4 Friends Multiplayer (Same Wi-Fi / Mobile Hotspot)"
	phone_tab_mp.add_child(phone_mp_status_lbl)

	var b_host := Button.new()
	b_host.text = "HOST MATCH"
	b_host.position = Vector2(0, 62)
	b_host.size = Vector2(220, 48)
	b_host.pressed.connect(_mp_host_match)
	phone_tab_mp.add_child(b_host)

	phone_mp_ip_input = LineEdit.new()
	phone_mp_ip_input.placeholder_text = "Host IP (e.g. 192.168.1.5)"
	phone_mp_ip_input.position = Vector2(232, 62)
	phone_mp_ip_input.size = Vector2(280, 48)
	phone_tab_mp.add_child(phone_mp_ip_input)

	var b_join := Button.new()
	b_join.text = "JOIN"
	b_join.position = Vector2(524, 62)
	b_join.size = Vector2(136, 48)
	b_join.pressed.connect(_mp_join_match)
	phone_tab_mp.add_child(b_join)

	phone_mp_chat_log = Label.new()
	phone_mp_chat_log.position = Vector2(0, 125)
	phone_mp_chat_log.size = Vector2(660, 190)
	phone_mp_chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_mp_chat_log.text = "Group Chat: Connect with friends to chat live!"
	phone_tab_mp.add_child(phone_mp_chat_log)

	phone_mp_chat_input = LineEdit.new()
	phone_mp_chat_input.placeholder_text = "Type group chat message..."
	phone_mp_chat_input.position = Vector2(0, 330)
	phone_mp_chat_input.size = Vector2(525, 46)
	phone_tab_mp.add_child(phone_mp_chat_input)

	var b_send := Button.new()
	b_send.text = "SEND"
	b_send.position = Vector2(538, 330)
	b_send.size = Vector2(122, 46)
	b_send.pressed.connect(func():
		var m := phone_mp_chat_input.text.strip_edges()
		if m.is_empty(): return
		phone_mp_chat_input.text = ""
		if mp_active: _rpc_group_chat.rpc(player_username, m)
		else: _rpc_group_chat(player_username, m)
	)
	phone_tab_mp.add_child(b_send)


func _switch_phone_tab(idx: int) -> void:
	_sfx_click()
	phone_tab_partner.visible = (idx == 0)
	phone_tab_store.visible = (idx == 1)
	phone_tab_char.visible = (idx == 2)
	phone_tab_mp.visible = (idx == 3)
	_update_coin_labels()


func _partner_chat(you_msg: String, reply: String, delta_happy: int) -> void:
	_sfx_coin()
	partner_happiness = clamp(partner_happiness + delta_happy, 0, 100)
	phone_happy_bar.value = partner_happiness
	phone_happy_lbl.text = "Partner Happiness: %d%%" % partner_happiness
	phone_chat_log.text = "You: %s\nPartner: %s" % [you_msg, reply]


func _buy_or_equip_item(item: Dictionary) -> void:
	var id := str(item["id"])
	if not owned_items.has(id):
		var price := int(item["price"])
		if player_coins < price:
			_show_toast("Not enough Coins! Do Parcel Deliveries!")
			return
		player_coins -= price
		owned_items.append(id)
		_sfx_coin()
		_supabase_sync_coins()
	else:
		_sfx_click()
	var tp := str(item["type"])
	if tp == "outfit":
		_apply_outfit_color(item["col"])
		_show_toast("Equipped " + str(item["name"]).split("(")[0] + "!")
	elif tp == "car_paint" and vehicles.size() > 1 and vehicles[1]["glb"] != null:
		_paint_glb_vehicle(vehicles[1]["glb"], item["col"])
		_show_toast("Car Repainted!")
	elif tp == "bike_paint" and vehicles.size() > 0 and vehicles[0]["glb"] != null:
		_paint_glb_vehicle(vehicles[0]["glb"], item["col"])
		_show_toast("Bike Repainted!")
	_update_coin_labels()


func _update_coin_labels() -> void:
	coin_label.text = "Coins: %d | Special: %d" % [player_coins, special_coins]
	if phone_store_bal_lbl:
		phone_store_bal_lbl.text = "Coins: %d  |  Special Coins: %d" % [player_coins, special_coins]


# ==========================================
# Login, HUD, Custom HUD Editor & Loop
# ==========================================
func _build_login_screen() -> void:
	login_overlay = ColorRect.new()
	login_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	login_overlay.color = Color(0.05, 0.08, 0.14, 0.96)
	hud_root.add_child(login_overlay)
	var card := Panel.new()
	card.anchor_left = 0.5; card.anchor_right = 0.5; card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.offset_left = -250; card.offset_right = 250; card.offset_top = -225; card.offset_bottom = 225
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.13, 0.20, 1.0); st.set_corner_radius_all(20)
	card.add_theme_stylebox_override("panel", st)
	login_overlay.add_child(card)

	var title := Label.new()
	title.text = "STREET ZONE v0.7"
	title.position = Vector2(0, 18); title.size = Vector2(500, 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	card.add_child(title)

	user_input = LineEdit.new(); user_input.placeholder_text = "Username"; user_input.position = Vector2(45, 76); user_input.size = Vector2(410, 46); card.add_child(user_input)
	email_input = LineEdit.new(); email_input.placeholder_text = "Email"; email_input.position = Vector2(45, 134); email_input.size = Vector2(410, 46); card.add_child(email_input)
	pass_input = LineEdit.new(); pass_input.placeholder_text = "Password (min 6 chars)"; pass_input.secret = true; pass_input.position = Vector2(45, 192); pass_input.size = Vector2(410, 46); card.add_child(pass_input)

	var b_l := Button.new(); b_l.text = "LOGIN"; b_l.position = Vector2(45, 254); b_l.size = Vector2(198, 48); b_l.pressed.connect(func(): _supabase_auth(false)); card.add_child(b_l)
	var b_s := Button.new(); b_s.text = "SIGN UP"; b_s.position = Vector2(257, 254); b_s.size = Vector2(198, 48); b_s.pressed.connect(func(): _supabase_auth(true)); card.add_child(b_s)
	var b_g := Button.new(); b_g.text = "PLAY AS GUEST"; b_g.position = Vector2(45, 316); b_g.size = Vector2(410, 54)
	b_g.pressed.connect(func():
		is_guest = true; is_logged_in = true; player_username = "Guest"; login_overlay.visible = false; _save_local_session(); _sfx_click(); _show_toast("Welcome to Nil Sagar Dwip!")
	)
	card.add_child(b_g)
	login_status_lbl = Label.new(); login_status_lbl.position = Vector2(20, 384); login_status_lbl.size = Vector2(460, 48); login_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; login_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; login_status_lbl.modulate = Color(1.0, 0.85, 0.45); card.add_child(login_status_lbl)


func _make_hud_btn(key: String, text: String, sz: Vector2, bg_color: Color) -> Panel:
	var panel := Panel.new()
	panel.size = sz
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color; style.set_corner_radius_all(22)
	style.border_width_left = 2; style.border_width_right = 2; style.border_width_top = 2; style.border_width_bottom = 2
	style.border_color = Color(1, 1, 1, 0.45)
	panel.add_theme_stylebox_override("panel", style)
	var lbl := Label.new(); lbl.text = text; lbl.set_anchors_preset(Control.PRESET_FULL_RECT); lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; lbl.add_theme_font_size_override("font_size", 19); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	hud_root.add_child(panel)
	hud_custom_items[key] = {"panel": panel, "scale": 1.0, "alpha": 1.0, "hidden": false, "def_pos": Vector2.ZERO}
	return panel


func _make_settings_row_btn(parent: Control, text: String, pos: Vector2, sz: Vector2, bg: Color) -> Panel:
	var p := Panel.new(); p.position = pos; p.size = sz; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new(); st.bg_color = bg; st.set_corner_radius_all(12); p.add_theme_stylebox_override("panel", st)
	var l := Label.new(); l.text = text; l.set_anchors_preset(Control.PRESET_FULL_RECT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size", 18); p.add_child(l)
	parent.add_child(p)
	return p


func _set_btn_color(panel: Panel, color: Color) -> void:
	var st := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st: st.bg_color = color

func _set_btn_text(panel: Panel, text: String) -> void:
	var lbl := panel.get_child(0) as Label
	if lbl: lbl.text = text


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud_root)

	btn_settings = _make_settings_row_btn(hud_root, "SETTINGS", Vector2(16, 14), Vector2(118, 46), Color(0.10, 0.12, 0.16, 0.80))
	hud_label = Label.new(); hud_label.position = Vector2(146, 14); hud_label.add_theme_font_size_override("font_size", 18); hud_root.add_child(hud_label)
	coin_label = Label.new(); coin_label.position = Vector2(146, 38); coin_label.add_theme_font_size_override("font_size", 20); coin_label.modulate = Color(1.0, 0.88, 0.25); coin_label.text = "Coins: 200 | Special: 0"; hud_root.add_child(coin_label)
	wanted_label = Label.new(); wanted_label.position = Vector2(430, 14); wanted_label.add_theme_font_size_override("font_size", 24); wanted_label.modulate = Color(1.0, 0.25, 0.25); wanted_label.text = ""; hud_root.add_child(wanted_label)

	toast_label = Label.new(); toast_label.anchor_left = 0.5; toast_label.anchor_right = 0.5; toast_label.offset_left = -300; toast_label.offset_right = 300; toast_label.offset_top = 68; toast_label.offset_bottom = 104; toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; toast_label.add_theme_font_size_override("font_size", 22); toast_label.modulate = Color(1.0, 0.94, 0.35); toast_label.visible = false; hud_root.add_child(toast_label)

	minimap_panel = Panel.new(); minimap_panel.size = Vector2(138, 138); minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm_st := StyleBoxFlat.new(); mm_st.bg_color = Color(0.10, 0.28, 0.14, 0.80); mm_st.set_corner_radius_all(16); mm_st.border_width_left = 2; mm_st.border_width_right = 2; mm_st.border_width_top = 2; mm_st.border_width_bottom = 2; mm_st.border_color = Color(1, 1, 1, 0.55)
	minimap_panel.add_theme_stylebox_override("panel", mm_st); hud_root.add_child(minimap_panel)
	hud_custom_items["minimap"] = {"panel": minimap_panel, "scale": 1.0, "alpha": 1.0, "hidden": false, "def_pos": Vector2.ZERO}
	var r_v := ColorRect.new(); r_v.color = Color(0.25, 0.25, 0.28); r_v.position = Vector2(65, 8); r_v.size = Vector2(8, 122); minimap_panel.add_child(r_v)
	var r_h := ColorRect.new(); r_h.color = Color(0.25, 0.25, 0.28); r_h.position = Vector2(8, 65); r_h.size = Vector2(122, 8); minimap_panel.add_child(r_h)
	minimap_bike_dot = _make_map_dot(Color(1.0, 0.25, 0.25), 7)
	minimap_car_dot = _make_map_dot(Color(1.0, 0.85, 0.15), 8)
	minimap_partner_dot = _make_map_dot(Color(1.0, 0.45, 0.75), 8)
	minimap_job_dot = _make_map_dot(Color(0.20, 1.0, 0.35), 10); minimap_job_dot.visible = false
	minimap_player_dot = _make_map_dot(Color(1.0, 1.0, 1.0), 9)

	joy_bg = Panel.new(); joy_bg.size = Vector2(156, 156); joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var j_st := StyleBoxFlat.new(); j_st.bg_color = Color(0.1, 0.1, 0.12, 0.45); j_st.set_corner_radius_all(78); j_st.border_width_left = 2; j_st.border_width_right = 2; j_st.border_width_top = 2; j_st.border_width_bottom = 2; j_st.border_color = Color(1, 1, 1, 0.45)
	joy_bg.add_theme_stylebox_override("panel", j_st); hud_root.add_child(joy_bg)
	hud_custom_items["joy"] = {"panel": joy_bg, "scale": 1.0, "alpha": 1.0, "hidden": false, "def_pos": Vector2.ZERO}
	joy_knob = Panel.new(); joy_knob.size = Vector2(60, 60); joy_knob.position = Vector2(48, 48); joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_st := StyleBoxFlat.new(); k_st.bg_color = Color(1, 1, 1, 0.90); k_st.set_corner_radius_all(30); joy_knob.add_theme_stylebox_override("panel", k_st); joy_bg.add_child(joy_knob)

	btn_jump = _make_hud_btn("jump", "JUMP", Vector2(102, 102), Color(0.12, 0.14, 0.18, 0.70))
	btn_run = _make_hud_btn("run", "RUN", Vector2(92, 78), Color(0.12, 0.14, 0.18, 0.70))
	btn_crouch = _make_hud_btn("sit", "SIT", Vector2(92, 78), Color(0.12, 0.14, 0.18, 0.70))
	btn_prone = _make_hud_btn("lie", "LIE", Vector2(102, 78), Color(0.12, 0.14, 0.18, 0.70))
	foot_btns_group = [btn_jump, btn_run, btn_crouch, btn_prone]

	btn_gas = _make_hud_btn("gas", "GAS", Vector2(108, 124), Color(0.14, 0.60, 0.24, 0.84))
	btn_brake = _make_hud_btn("brake", "BRAKE", Vector2(98, 90), Color(0.75, 0.20, 0.20, 0.84))
	btn_horn = _make_hud_btn("horn", "HORN", Vector2(98, 60), Color(0.82, 0.56, 0.12, 0.84))
	btn_gas.visible = false; btn_brake.visible = false; btn_horn.visible = false
	drive_btns_group = [btn_gas, btn_brake, btn_horn]

	btn_drive = _make_hud_btn("drive", "DRIVE", Vector2(156, 62), Color(0.15, 0.58, 0.25, 0.90))
	btn_drive_label = btn_drive.get_child(0) as Label; btn_drive.visible = false
	btn_talk = _make_hud_btn("talk", "TALK", Vector2(142, 62), Color(0.85, 0.28, 0.52, 0.92)); btn_talk.visible = false
	btn_job = _make_hud_btn("job", "JOB", Vector2(108, 52), Color(0.88, 0.58, 0.10, 0.90))
	btn_job_label = btn_job.get_child(0) as Label
	btn_phone = _make_hud_btn("phone", "PHONE", Vector2(112, 52), Color(0.16, 0.52, 0.88, 0.92))

	cinema_top_bar = ColorRect.new(); cinema_top_bar.anchor_right = 1.0; cinema_top_bar.offset_bottom = 52; cinema_top_bar.color = Color(0, 0, 0, 0.88); cinema_top_bar.visible = false; hud_root.add_child(cinema_top_bar)
	cinema_bottom_panel = Panel.new(); cinema_bottom_panel.anchor_left = 0.05; cinema_bottom_panel.anchor_right = 0.95; cinema_bottom_panel.anchor_top = 1.0; cinema_bottom_panel.anchor_bottom = 1.0; cinema_bottom_panel.offset_top = -168; cinema_bottom_panel.offset_bottom = -20; cinema_bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_st := StyleBoxFlat.new(); c_st.bg_color = Color(0.05, 0.06, 0.10, 0.92); c_st.set_corner_radius_all(18); c_st.border_width_left = 2; c_st.border_width_right = 2; c_st.border_width_top = 2; c_st.border_width_bottom = 2; c_st.border_color = Color(0.95, 0.45, 0.68, 0.78)
	cinema_bottom_panel.add_theme_stylebox_override("panel", c_st)
	cinema_speaker_lbl = Label.new(); cinema_speaker_lbl.position = Vector2(24, 14); cinema_speaker_lbl.add_theme_font_size_override("font_size", 22); cinema_speaker_lbl.modulate = Color(1.0, 0.62, 0.80); cinema_bottom_panel.add_child(cinema_speaker_lbl)
	cinema_text_lbl = Label.new(); cinema_text_lbl.position = Vector2(24, 52); cinema_text_lbl.size = Vector2(900, 72); cinema_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cinema_text_lbl.add_theme_font_size_override("font_size", 24); cinema_bottom_panel.add_child(cinema_text_lbl)
	cinema_hint_lbl = Label.new(); cinema_hint_lbl.anchor_left = 1.0; cinema_hint_lbl.anchor_right = 1.0; cinema_hint_lbl.anchor_top = 1.0; cinema_hint_lbl.anchor_bottom = 1.0; cinema_hint_lbl.offset_left = -220; cinema_hint_lbl.offset_right = -20; cinema_hint_lbl.offset_top = -36; cinema_hint_lbl.offset_bottom = -10; cinema_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; cinema_hint_lbl.text = "TAP TO CONTINUE >"; cinema_hint_lbl.add_theme_font_size_override("font_size", 16); cinema_bottom_panel.add_child(cinema_hint_lbl)
	cinema_bottom_panel.visible = false; hud_root.add_child(cinema_bottom_panel)

	settings_panel = Panel.new(); settings_panel.anchor_left = 0.5; settings_panel.anchor_right = 0.5; settings_panel.anchor_top = 0.5; settings_panel.anchor_bottom = 0.5; settings_panel.offset_left = -240; settings_panel.offset_right = 240; settings_panel.offset_top = -230; settings_panel.offset_bottom = 230; settings_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_st := StyleBoxFlat.new(); sp_st.bg_color = Color(0.08, 0.10, 0.14, 0.96); sp_st.set_corner_radius_all(20); sp_st.border_width_left = 2; sp_st.border_width_right = 2; sp_st.border_width_top = 2; sp_st.border_width_bottom = 2; sp_st.border_color = Color(1, 1, 1, 0.4)
	settings_panel.add_theme_stylebox_override("panel", sp_st)
	var st_title := Label.new(); st_title.text = "STREET ZONE SETTINGS"; st_title.position = Vector2(0, 14); st_title.size = Vector2(480, 34); st_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; st_title.add_theme_font_size_override("font_size", 24); settings_panel.add_child(st_title)
	set_gfx_btn = _make_settings_row_btn(settings_panel, "Graphics: MEDIUM", Vector2(40, 62), Vector2(400, 50), Color(0.18, 0.26, 0.38))
	set_sfx_btn = _make_settings_row_btn(settings_panel, "Sound Effects: ON", Vector2(40, 122), Vector2(400, 50), Color(0.18, 0.36, 0.24))
	set_time_btn = _make_settings_row_btn(settings_panel, "Time of Day: DAY", Vector2(40, 182), Vector2(400, 50), Color(0.28, 0.24, 0.18))
	set_cam_btn = _make_settings_row_btn(settings_panel, "Camera Speed: NORMAL", Vector2(40, 242), Vector2(400, 50), Color(0.22, 0.22, 0.32))
	set_hud_edit_btn = _make_settings_row_btn(settings_panel, "CUSTOMIZE HUD (DRAG / SIZE / OPACITY)", Vector2(40, 302), Vector2(400, 56), Color(0.82, 0.44, 0.12))
	set_logout_btn = _make_settings_row_btn(settings_panel, "LOGOUT", Vector2(40, 376), Vector2(190, 48), Color(0.55, 0.20, 0.28))
	set_close_btn = _make_settings_row_btn(settings_panel, "CLOSE", Vector2(250, 376), Vector2(190, 48), Color(0.75, 0.22, 0.22))
	settings_panel.visible = false; hud_root.add_child(settings_panel)

	hud_editor_bar = Panel.new(); hud_editor_bar.anchor_left = 0.5; hud_editor_bar.anchor_right = 0.5; hud_editor_bar.offset_left = -380; hud_editor_bar.offset_right = 380; hud_editor_bar.offset_top = 12; hud_editor_bar.offset_bottom = 124; hud_editor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var he_st := StyleBoxFlat.new(); he_st.bg_color = Color(0.06, 0.08, 0.12, 0.94); he_st.set_corner_radius_all(16); he_st.border_width_left = 2; he_st.border_width_right = 2; he_st.border_width_top = 2; he_st.border_width_bottom = 2; he_st.border_color = Color(1.0, 0.85, 0.2, 0.85)
	hud_editor_bar.add_theme_stylebox_override("panel", he_st)
	he_title_lbl = Label.new(); he_title_lbl.position = Vector2(14, 8); he_title_lbl.size = Vector2(732, 30); he_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; he_title_lbl.add_theme_font_size_override("font_size", 18); hud_editor_bar.add_child(he_title_lbl)
	he_size_minus = _make_settings_row_btn(hud_editor_bar, "SIZE -", Vector2(14, 48), Vector2(92, 50), Color(0.22, 0.26, 0.36))
	he_size_plus = _make_settings_row_btn(hud_editor_bar, "SIZE +", Vector2(114, 48), Vector2(92, 50), Color(0.22, 0.26, 0.36))
	he_alpha_minus = _make_settings_row_btn(hud_editor_bar, "OPAC -", Vector2(216, 48), Vector2(98, 50), Color(0.26, 0.22, 0.36))
	he_alpha_plus = _make_settings_row_btn(hud_editor_bar, "OPAC +", Vector2(322, 48), Vector2(98, 50), Color(0.26, 0.22, 0.36))
	he_vis_btn = _make_settings_row_btn(hud_editor_bar, "HIDE", Vector2(430, 48), Vector2(96, 50), Color(0.45, 0.28, 0.18))
	he_reset_btn = _make_settings_row_btn(hud_editor_bar, "RESET", Vector2(536, 48), Vector2(98, 50), Color(0.65, 0.22, 0.22))
	he_save_btn = _make_settings_row_btn(hud_editor_bar, "SAVE", Vector2(644, 48), Vector2(102, 50), Color(0.16, 0.62, 0.28))
	hud_editor_bar.visible = false; hud_root.add_child(hud_editor_bar)


func _init_custom_hud_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var defaults := {
		"joy": Vector2(42, vp.y - 198), "jump": Vector2(vp.x - 130, vp.y - 236),
		"run": Vector2(vp.x - 240, vp.y - 222), "sit": Vector2(vp.x - 240, vp.y - 118),
		"lie": Vector2(vp.x - 130, vp.y - 118), "gas": Vector2(vp.x - 136, vp.y - 164),
		"brake": Vector2(vp.x - 252, vp.y - 130), "horn": Vector2(vp.x - 252, vp.y - 208),
		"drive": Vector2(vp.x - 192, vp.y - 318), "talk": Vector2(vp.x - 178, vp.y - 318),
		"job": Vector2(16, 76), "phone": Vector2(134, 76), "minimap": Vector2(vp.x - 154, 16)
	}
	for k in defaults:
		if hud_custom_items.has(k):
			hud_custom_items[k]["def_pos"] = defaults[k]
			hud_custom_items[k]["panel"].position = defaults[k]
	if FileAccess.file_exists(HUD_SAVE_PATH):
		var f := FileAccess.open(HUD_SAVE_PATH, FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			if typeof(data) == TYPE_DICTIONARY:
				for k in data:
					if hud_custom_items.has(k):
						var e: Dictionary = data[k]
						hud_custom_items[k]["scale"] = float(e.get("scale", 1.0))
						hud_custom_items[k]["alpha"] = float(e.get("alpha", 1.0))
						hud_custom_items[k]["hidden"] = bool(e.get("hidden", false))
						hud_custom_items[k]["panel"].position = Vector2(float(e.get("x", hud_custom_items[k]["panel"].position.x)), float(e.get("y", hud_custom_items[k]["panel"].position.y)))
						_apply_hud_item_visual(k)


func _apply_hud_item_visual(key: String) -> void:
	if not hud_custom_items.has(key): return
	var item: Dictionary = hud_custom_items[key]
	var p: Panel = item["panel"]
	p.scale = Vector2(item["scale"], item["scale"])
	if hud_edit_mode:
		p.modulate.a = 0.25 if item["hidden"] else item["alpha"]; p.visible = true
	else:
		p.modulate.a = item["alpha"]
		if key in ["joy", "minimap", "job", "phone"]: p.visible = not item["hidden"]


func _enter_hud_editor() -> void:
	settings_open = false; settings_panel.visible = false; hud_edit_mode = true; hud_editor_bar.visible = true; selected_hud_key = "jump"
	for k in hud_custom_items: _apply_hud_item_visual(k)
	_refresh_hud_editor_header()


func _exit_hud_editor(save_changes: bool) -> void:
	if save_changes:
		var out := {}
		for k in hud_custom_items:
			var it: Dictionary = hud_custom_items[k]; var p: Panel = it["panel"]
			out[k] = {"x": p.position.x, "y": p.position.y, "scale": it["scale"], "alpha": it["alpha"], "hidden": it["hidden"]}
		var f := FileAccess.open(HUD_SAVE_PATH, FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(out))
		_show_toast("Custom HUD Saved!")
	hud_edit_mode = false; hud_editor_bar.visible = false
	for k in hud_custom_items:
		var st := hud_custom_items[k]["panel"].get_theme_stylebox("panel") as StyleBoxFlat
		if st: st.border_color = Color(1, 1, 1, 0.45)
		_apply_hud_item_visual(k)
	_set_gameplay_hud_visible(true)


func _refresh_hud_editor_header() -> void:
	for k in hud_custom_items:
		var st := hud_custom_items[k]["panel"].get_theme_stylebox("panel") as StyleBoxFlat
		if st: st.border_color = Color(1.0, 0.90, 0.10, 1.0) if k == selected_hud_key else Color(1, 1, 1, 0.45)
	if hud_custom_items.has(selected_hud_key):
		var it: Dictionary = hud_custom_items[selected_hud_key]
		he_title_lbl.text = "EDITING: %s | Size: %.2fx | Opacity: %d%%" % [selected_hud_key.to_upper(), it["scale"], int(it["alpha"] * 100.0)]
		_set_btn_text(he_vis_btn, "SHOW" if it["hidden"] else "HIDE")


func _make_map_dot(col: Color, sz: float) -> ColorRect:
	var r := ColorRect.new(); r.color = col; r.size = Vector2(sz, sz); minimap_panel.add_child(r); return r


func _world_to_minimap(world_pos: Vector3) -> Vector2:
	return Vector2(clamp((world_pos.x + 95.0) / 190.0, 0.05, 0.95) * 128.0, clamp((world_pos.z + 95.0) / 190.0, 0.05, 0.95) * 128.0)


func _apply_graphics_setting() -> void:
	_set_btn_text(set_gfx_btn, "Graphics: " + ["LOW", "MEDIUM", "HIGH"][graphics_level])
	sun_light.shadow_enabled = graphics_level >= 1
	world_env_res.fog_enabled = graphics_level >= 2


func _start_cinematic_dialogue() -> void:
	_sfx_click(); in_dialogue = true; dialogue_idx = 0; joy_vector = Vector2.ZERO; joy_touch_id = -1
	_load_dialogue_line(); _set_gameplay_hud_visible(false); cinema_top_bar.visible = true; cinema_bottom_panel.visible = true


func _load_dialogue_line() -> void:
	var item: Dictionary = dialogue_story[dialogue_idx]
	cinema_speaker_lbl.text = str(item["speaker"]); dialogue_full_text = str(item["text"]); dialogue_char_count = 0.0; cinema_text_lbl.text = ""
	cinema_hint_lbl.text = "TAP TO FINISH" if dialogue_idx == dialogue_story.size() - 1 else "TAP TO CONTINUE >"


func _advance_dialogue() -> void:
	if int(dialogue_char_count) < dialogue_full_text.length():
		dialogue_char_count = float(dialogue_full_text.length()); cinema_text_lbl.text = dialogue_full_text; return
	_sfx_click(); dialogue_idx += 1
	if dialogue_idx >= dialogue_story.size():
		in_dialogue = false; cinema_top_bar.visible = false; cinema_bottom_panel.visible = false; _set_gameplay_hud_visible(true)
	else: _load_dialogue_line()


func _set_gameplay_hud_visible(vis: bool) -> void:
	btn_settings.visible = vis; hud_label.visible = vis; coin_label.visible = vis; wanted_label.visible = vis
	for k in ["joy", "minimap", "job", "phone"]: hud_custom_items[k]["panel"].visible = vis and not hud_custom_items[k]["hidden"]
	for k in ["jump", "run", "sit", "lie"]: hud_custom_items[k]["panel"].visible = vis and not is_driving and not hud_custom_items[k]["hidden"]
	for k in ["gas", "brake", "horn"]: hud_custom_items[k]["panel"].visible = vis and is_driving and not hud_custom_items[k]["hidden"]
	if not vis: btn_talk.visible = false; btn_drive.visible = false


func _update_button_highlights() -> void:
	_set_btn_color(btn_run, Color(0.90, 0.45, 0.10, 0.88) if is_sprinting else Color(0.12, 0.14, 0.18, 0.70))
	_set_btn_color(btn_crouch, Color(0.10, 0.62, 0.78, 0.88) if stance == Stance.CROUCH else Color(0.12, 0.14, 0.18, 0.70))
	_set_btn_color(btn_prone, Color(0.55, 0.28, 0.82, 0.88) if stance == Stance.PRONE else Color(0.12, 0.14, 0.18, 0.70))


func _set_stance(new_stance: int) -> void:
	stance = new_stance
	if stance != Stance.STAND: is_sprinting = false
	var cap := player_col.shape as CapsuleShape3D
	if stance == Stance.STAND: cap.height = 1.75; player_col.position.y = 0.88
	elif stance == Stance.CROUCH: cap.height = 1.15; player_col.position.y = 0.58
	else: cap.height = 0.75; player_col.position.y = 0.38
	_update_button_highlights()


func _trigger_jump() -> void:
	if is_driving: return
	if stance != Stance.STAND: _set_stance(Stance.STAND); _sfx_click(); return
	jump_buffer_timer = 0.16


func _toggle_drive() -> void:
	_sfx_click()
	if is_driving:
		var v_node: CharacterBody3D = active_vehicle["node"]
		player.global_position = v_node.global_position + v_node.global_transform.basis.x * -2.2 + Vector3(0, 0.4, 0)
		player.velocity = Vector3.ZERO; player_col.disabled = false; char_rig.visible = true; is_driving = false; active_vehicle = {}; vehicle_speed = 0.0; gas_held = false; brake_held = false
	else:
		var nearest := _find_nearest_vehicle()
		if not nearest.is_empty():
			active_vehicle = nearest; is_driving = true; _set_stance(Stance.STAND); player_col.disabled = true; char_rig.visible = not bool(active_vehicle["hide_driver"]); vehicle_speed = 0.0
	_set_gameplay_hud_visible(true)


func _find_nearest_vehicle() -> Dictionary:
	var best: Dictionary = {}; var best_dist := 4.4
	for v in vehicles:
		var d := player.global_position.distance_to(v["node"].global_position)
		if d < best_dist: best_dist = d; best = v
	return best


func _hit_btn(panel: Panel, pos: Vector2) -> bool:
	return panel.visible and panel.get_global_rect().has_point(pos)


func _input(event: InputEvent) -> void:
	if not is_logged_in or phone_open: return
	var vp_w := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if hud_edit_mode:
				if _hit_btn(he_save_btn, event.position): _sfx_click(); _exit_hud_editor(true); return
				if _hit_btn(he_reset_btn, event.position):
					_sfx_click()
					for k in hud_custom_items:
						hud_custom_items[k]["scale"] = 1.0; hud_custom_items[k]["alpha"] = 1.0; hud_custom_items[k]["hidden"] = false; hud_custom_items[k]["panel"].position = hud_custom_items[k]["def_pos"]; _apply_hud_item_visual(k)
					_refresh_hud_editor_header(); return
				if hud_custom_items.has(selected_hud_key):
					var it: Dictionary = hud_custom_items[selected_hud_key]
					if _hit_btn(he_size_minus, event.position): it["scale"] = clamp(it["scale"] - 0.1, 0.6, 1.6); _apply_hud_item_visual(selected_hud_key); _refresh_hud_editor_header(); _sfx_click(); return
					if _hit_btn(he_size_plus, event.position): it["scale"] = clamp(it["scale"] + 0.1, 0.6, 1.6); _apply_hud_item_visual(selected_hud_key); _refresh_hud_editor_header(); _sfx_click(); return
					if _hit_btn(he_alpha_minus, event.position): it["alpha"] = clamp(it["alpha"] - 0.15, 0.2, 1.0); _apply_hud_item_visual(selected_hud_key); _refresh_hud_editor_header(); _sfx_click(); return
					if _hit_btn(he_alpha_plus, event.position): it["alpha"] = clamp(it["alpha"] + 0.15, 0.2, 1.0); _apply_hud_item_visual(selected_hud_key); _refresh_hud_editor_header(); _sfx_click(); return
					if _hit_btn(he_vis_btn, event.position): it["hidden"] = not it["hidden"]; _apply_hud_item_visual(selected_hud_key); _refresh_hud_editor_header(); _sfx_click(); return
				for k in hud_custom_items:
					if hud_custom_items[k]["panel"].get_global_rect().has_point(event.position):
						selected_hud_key = k; hud_drag_touch_id = event.index; hud_drag_offset = hud_custom_items[k]["panel"].position - event.position; _refresh_hud_editor_header(); _sfx_click(); return
				return

			if in_dialogue: _advance_dialogue(); return
			if settings_open:
				if _hit_btn(set_gfx_btn, event.position): graphics_level = (graphics_level + 1) % 3; _apply_graphics_setting(); _sfx_click()
				elif _hit_btn(set_sfx_btn, event.position): sound_enabled = not sound_enabled; _set_btn_text(set_sfx_btn, "Sound Effects: " + ("ON" if sound_enabled else "OFF")); _sfx_click()
				elif _hit_btn(set_time_btn, event.position): time_of_day = (time_of_day + 1) % 3; _apply_time_of_day(); _sfx_click()
				elif _hit_btn(set_cam_btn, event.position): cam_sens_level = (cam_sens_level + 1) % 3; look_sensitivity = [0.0032, 0.0052, 0.0080][cam_sens_level]; _set_btn_text(set_cam_btn, "Camera Speed: " + ["LOW", "NORMAL", "HIGH"][cam_sens_level]); _sfx_click()
				elif _hit_btn(set_hud_edit_btn, event.position): _sfx_click(); _enter_hud_editor()
				elif _hit_btn(set_logout_btn, event.position): _sfx_click(); _logout_account()
				elif _hit_btn(set_close_btn, event.position) or not _hit_btn(settings_panel, event.position): settings_open = false; settings_panel.visible = false; _sfx_click()
				return

			if _hit_btn(btn_settings, event.position): settings_open = true; settings_panel.visible = true; joy_vector = Vector2.ZERO; joy_touch_id = -1; _sfx_click(); return
			if _hit_btn(btn_phone, event.position): phone_open = true; phone_overlay.visible = true; joy_vector = Vector2.ZERO; joy_touch_id = -1; _update_coin_labels(); _sfx_click(); return
			if _hit_btn(btn_job, event.position): _start_or_cancel_job(); return
			if _hit_btn(btn_drive, event.position): _toggle_drive(); return
			if _hit_btn(btn_talk, event.position): _start_cinematic_dialogue(); return

			if is_driving:
				if _hit_btn(btn_gas, event.position): gas_held = true; gas_touch_id = event.index; return
				if _hit_btn(btn_brake, event.position): brake_held = true; brake_touch_id = event.index; return
				if _hit_btn(btn_horn, event.position): _sfx_horn(); return
			else:
				if _hit_btn(btn_jump, event.position): _trigger_jump(); return
				if _hit_btn(btn_run, event.position):
					if stance != Stance.STAND: _set_stance(Stance.STAND)
					is_sprinting = not is_sprinting; _update_button_highlights(); _sfx_click(); return
				if _hit_btn(btn_crouch, event.position): _set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH); _sfx_click(); return
				if _hit_btn(btn_prone, event.position): _set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE); _sfx_click(); return

			if event.position.x < vp_w * 0.45 and joy_touch_id == -1:
				joy_touch_id = event.index; joy_center_screen = joy_bg.get_global_rect().get_center(); _update_joystick(event.position)
			elif event.position.x >= vp_w * 0.45 and look_touch_id == -1: look_touch_id = event.index
		else:
			if event.index == hud_drag_touch_id: hud_drag_touch_id = -1
			if event.index == joy_touch_id: joy_touch_id = -1; joy_vector = Vector2.ZERO; joy_knob.position = Vector2(48, 48)
			elif event.index == look_touch_id: look_touch_id = -1
			if event.index == gas_touch_id: gas_held = false; gas_touch_id = -1
			if event.index == brake_touch_id: brake_held = false; brake_touch_id = -1
	elif event is InputEventScreenDrag:
		if hud_edit_mode and event.index == hud_drag_touch_id and hud_custom_items.has(selected_hud_key):
			hud_custom_items[selected_hud_key]["panel"].position = event.position + hud_drag_offset; return
		if in_dialogue or settings_open: return
		if event.index == joy_touch_id: _update_joystick(event.position)
		elif event.index == look_touch_id:
			cam_yaw -= event.relative.x * look_sensitivity
			cam_pitch = clamp(cam_pitch - event.relative.y * look_sensitivity, -0.85, 0.35)


func _update_joystick(touch_pos: Vector2) -> void:
	var delta: Vector2 = touch_pos - joy_center_screen
	if delta.length() > JOY_RADIUS: delta = delta.normalized() * JOY_RADIUS
	var norm := delta / JOY_RADIUS
	joy_vector = Vector2.ZERO if norm.length() < 0.10 else norm
	joy_knob.position = Vector2(48, 48) + (norm * 44.0)


func _physics_process(delta: float) -> void:
	if not player or not is_logged_in: return
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0: toast_label.visible = false

	for sid in remote_players:
		var rp: Dictionary = remote_players[sid]
		if is_instance_valid(rp["root"]):
			rp["root"].position = rp["root"].position.lerp(rp["target_pos"], 12.0 * delta)
			rp["root"].rotation.y = lerp_angle(rp["root"].rotation.y, rp["target_yaw"], 12.0 * delta)

	if mp_active:
		mp_sync_timer += delta
		if mp_sync_timer >= 0.06:
			mp_sync_timer = 0.0
			_rpc_sync_player.rpc(player.global_position, char_facing_yaw, player_username, current_shirt_color)

	if in_dialogue:
		if int(dialogue_char_count) < dialogue_full_text.length():
			dialogue_char_count = min(dialogue_char_count + delta * 36.0, float(dialogue_full_text.length()))
			cinema_text_lbl.text = dialogue_full_text.substr(0, int(dialogue_char_count))
			dialogue_type_tick += delta
			if dialogue_type_tick >= 0.065: dialogue_type_tick = 0.0; _sfx_type()
		var mid: Vector3 = (player.global_position + partner_node.global_position) * 0.5 + Vector3(0, 1.45, 0)
		var dir_to_p: Vector3 = (partner_node.global_position - player.global_position).normalized()
		var side: Vector3 = Vector3(-dir_to_p.z, 0, dir_to_p.x)
		camera.global_position = camera.global_position.lerp(mid + side * 2.1 + Vector3(0, 0.25, 0), 5.0 * delta)
		camera.look_at(mid, Vector3.UP)
		return

	if settings_open or hud_edit_mode or phone_open: return

	var input_dir := joy_vector
	if input_dir == Vector2.ZERO: input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if is_driving and not active_vehicle.is_empty(): _process_driving(delta, input_dir)
	else: _process_on_foot(delta, input_dir)

	if job_active:
		gps_arrow.look_at(Vector3(job_target_pos.x, gps_arrow.global_position.y, job_target_pos.z), Vector3.UP)
		minimap_job_dot.position = _world_to_minimap(job_target_pos)
		if player.global_position.distance_to(job_target_pos) < 4.5:
			player_coins += 150; _update_coin_labels(); _sfx_coin()
			_show_toast("Delivered to " + job_target_name + "! +150 Coins!")
			job_active = false; job_beacon.visible = false; gps_arrow.visible = false; minimap_job_dot.visible = false; btn_job_label.text = "JOB"
			_save_local_session()
			_supabase_sync_coins()

	if is_driving:
		btn_drive.visible = not hud_custom_items["drive"]["hidden"]; btn_drive_label.text = "EXIT " + str(active_vehicle["name"]).to_upper(); btn_talk.visible = false
	else:
		var near := _find_nearest_vehicle()
		if not near.is_empty(): btn_drive.visible = not hud_custom_items["drive"]["hidden"]; btn_drive_label.text = "DRIVE " + str(near["name"]).to_upper(); btn_talk.visible = false
		else:
			btn_drive.visible = false
			var p_dist := player.global_position.distance_to(partner_node.global_position)
			btn_talk.visible = p_dist < 4.5 and not hud_custom_items["talk"]["hidden"]
			if p_dist < 8.0: partner_node.look_at(Vector3(player.global_position.x, partner_node.global_position.y, player.global_position.z), Vector3.UP)

	var target_pivot_y := 1.48; var target_cam_local := Vector3(0.42, 0.32, 2.85)
	if is_driving: target_pivot_y = 1.60; target_cam_local = Vector3(0.0, 1.75, 5.4)
	elif stance == Stance.CROUCH: target_pivot_y = 1.05; target_cam_local = Vector3(0.38, 0.25, 2.55)
	elif stance == Stance.PRONE: target_pivot_y = 0.58; target_cam_local = Vector3(0.35, 0.35, 2.40)
	camera_pivot.position.y = lerp(camera_pivot.position.y, target_pivot_y, 10.0 * delta)
	camera_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	camera.position = camera.position.lerp(target_cam_local, 8.0 * delta)
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, 8.0 * delta)

	minimap_player_dot.position = _world_to_minimap(player.global_position)
	minimap_bike_dot.position = _world_to_minimap(vehicles[0]["node"].global_position)
	minimap_car_dot.position = _world_to_minimap(vehicles[1]["node"].global_position)
	minimap_partner_dot.position = _world_to_minimap(partner_node.global_position)
	var mode_txt := "DRIVE" if is_driving else ("PRONE" if stance == Stance.PRONE else ("SIT" if stance == Stance.CROUCH else ("RUN" if is_sprinting else "WALK")))
	hud_label.text = "%s | %s | MP:%s" % [player_username, mode_txt, "ON" if mp_active else "OFF"]


func _process_on_foot(delta: float, input_dir: Vector2) -> void:
	if player.is_on_floor(): coyote_timer = 0.12
	else: coyote_timer = max(coyote_timer - delta, 0.0); player.velocity.y -= GRAVITY * delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = max(jump_buffer_timer - delta, 0.0)
		if coyote_timer > 0.0: player.velocity.y = JUMP_VELOCITY; coyote_timer = 0.0; jump_buffer_timer = 0.0; _sfx_jump()

	var speed := SPRINT_SPEED if is_sprinting else (CROUCH_SPEED if stance == Stance.CROUCH else (PRONE_SPEED if stance == Stance.PRONE else WALK_SPEED))
	var move_dir := Basis(Vector3.UP, cam_yaw) * Vector3(input_dir.x, 0, input_dir.y)
	var moving := move_dir.length() > 0.08
	if moving:
		move_dir = move_dir.normalized(); player.velocity.x = move_dir.x * speed; player.velocity.z = move_dir.z * speed
		char_facing_yaw = lerp_angle(char_facing_yaw, atan2(-move_dir.x, -move_dir.z), 12.0 * delta)
		if player.is_on_floor():
			step_sound_timer += delta
			if step_sound_timer >= (0.28 if is_sprinting else 0.42): step_sound_timer = 0.0; _sfx_step()
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, speed * 9.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, speed * 9.0 * delta)
	player.move_and_slide()
	if player.position.y < -0.65: player.position = Vector3(0, 1.5, 8); player.velocity = Vector3.ZERO; _show_toast("Back to safety on the road!")
	_animate_character(delta, moving)


func _process_driving(delta: float, input_dir: Vector2) -> void:
	var v_node: CharacterBody3D = active_vehicle["node"]
	var throttle := 1.0 if gas_held else (-0.60 if brake_held else (-input_dir.y if abs(input_dir.y) > 0.18 else 0.0))
	if abs(throttle) > 0.05: vehicle_speed = move_toward(vehicle_speed, throttle * float(active_vehicle["max_speed"]), 16.0 * delta)
	else: vehicle_speed = move_toward(vehicle_speed, 0.0, 10.0 * delta)
	if abs(vehicle_speed) > 0.5 and abs(input_dir.x) > 0.10:
		v_node.rotation.y -= input_dir.x * float(active_vehicle["turn_speed"]) * delta * (1.0 if vehicle_speed >= 0.0 else -1.0)
	var forward := -v_node.global_transform.basis.z
	v_node.velocity.x = forward.x * vehicle_speed; v_node.velocity.z = forward.z * vehicle_speed
	if not v_node.is_on_floor(): v_node.velocity.y -= GRAVITY * delta
	v_node.move_and_slide()
	if v_node.is_on_wall(): vehicle_speed *= 0.45
	if v_node.position.y < -0.65: v_node.position = active_vehicle["spawn"]; v_node.velocity = Vector3.ZERO; vehicle_speed = 0.0; _show_toast("Vehicle rescued!")
	if look_touch_id == -1 and abs(vehicle_speed) > 1.0: cam_yaw = lerp_angle(cam_yaw, v_node.rotation.y, 4.0 * delta)
	player.global_position = v_node.global_position + (v_node.global_transform.basis * Vector3(active_vehicle["seat_offset"]))
	player.velocity = v_node.velocity
	char_facing_yaw = v_node.rotation.y; char_rig.rotation.y = char_facing_yaw; body_root.rotation = Vector3.ZERO; body_root.position = Vector3(0, -0.15, 0)
	left_leg.rotation.x = deg_to_rad(-65); right_leg.rotation.x = deg_to_rad(-65); left_arm.rotation.x = deg_to_rad(-45); right_arm.rotation.x = deg_to_rad(-45)


func _animate_character(delta: float, moving: bool) -> void:
	char_rig.rotation.y = char_facing_yaw
	if stance == Stance.PRONE:
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-86), 10.0 * delta); body_root.position.y = lerp(body_root.position.y, 0.18, 10.0 * delta)
		if moving:
			anim_time += delta * 6.5; left_arm.rotation.x = deg_to_rad(155) + sin(anim_time) * 0.35; right_arm.rotation.x = deg_to_rad(155) - sin(anim_time) * 0.35; left_leg.rotation.x = sin(anim_time) * 0.18; right_leg.rotation.x = -sin(anim_time) * 0.18
		else:
			left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(150), 8.0 * delta); right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(150), 8.0 * delta); left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 8.0 * delta); right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 8.0 * delta)
		return
	if stance == Stance.CROUCH:
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-18), 10.0 * delta); body_root.position.y = lerp(body_root.position.y, -0.35, 10.0 * delta)
		if moving:
			anim_time += delta * 7.5; left_leg.rotation.x = deg_to_rad(-35) + sin(anim_time) * 0.45; right_leg.rotation.x = deg_to_rad(-35) - sin(anim_time) * 0.45; left_arm.rotation.x = -sin(anim_time) * 0.35; right_arm.rotation.x = sin(anim_time) * 0.35
		else:
			left_leg.rotation.x = lerp(left_leg.rotation.x, deg_to_rad(-42), 10.0 * delta); right_leg.rotation.x = lerp(right_leg.rotation.x, deg_to_rad(-42), 10.0 * delta); left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-15), 10.0 * delta); right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-15), 10.0 * delta)
		return
	body_root.position.y = lerp(body_root.position.y, 0.0, 12.0 * delta)
	if not player.is_on_floor():
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-10), 10.0 * delta); left_arm.rotation.x = lerp(left_arm.rotation.x, deg_to_rad(-110), 10.0 * delta); right_arm.rotation.x = lerp(right_arm.rotation.x, deg_to_rad(-110), 10.0 * delta); left_leg.rotation.x = lerp(left_leg.rotation.x, deg_to_rad(-30), 10.0 * delta); right_leg.rotation.x = lerp(right_leg.rotation.x, deg_to_rad(25), 10.0 * delta)
	elif moving:
		var freq := 13.5 if is_sprinting else 8.5; var amp := 0.85 if is_sprinting else 0.50; anim_time += delta * freq
		body_root.rotation.x = lerp(body_root.rotation.x, deg_to_rad(-12) if is_sprinting else deg_to_rad(-4), 10.0 * delta)
		left_leg.rotation.x = sin(anim_time) * amp; right_leg.rotation.x = -sin(anim_time) * amp; left_arm.rotation.x = -sin(anim_time) * amp * 0.85; right_arm.rotation.x = sin(anim_time) * amp * 0.85
	else:
		body_root.rotation.x = lerp(body_root.rotation.x, 0.0, 10.0 * delta); left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 10.0 * delta); right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 10.0 * delta); left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, 10.0 * delta); right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, 10.0 * delta)
