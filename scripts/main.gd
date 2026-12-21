extends Node2D

const FighterScript = preload("res://scripts/fighter.gd")
const STAGE_LEFT := -900.0
const STAGE_RIGHT := 900.0
const FLOOR_Y := 610.0

var player
var dummy
var camera: Camera2D
var touch_layer: CanvasLayer

func _ready() -> void:
	await _show_boot_sanity_check()
	_build_stage()
	_spawn_fighters()
	_build_camera()
	_build_touch_controls()

func _show_boot_sanity_check() -> void:
	var boot_layer := CanvasLayer.new()
	boot_layer.name = "BootSanityCheck"
	add_child(boot_layer)

	var green_background := ColorRect.new()
	green_background.name = "BootGreenBackground"
	green_background.color = Color(0.05, 0.85, 0.12, 1.0)
	green_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	green_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boot_layer.add_child(green_background)

	var boot_label := Label.new()
	boot_label.name = "BootStatus"
	boot_label.text = "ENGINE BOOTED OK"
	boot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boot_label.add_theme_font_size_override("font_size", 58)
	boot_label.add_theme_color_override("font_color", Color.WHITE)
	boot_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	boot_label.add_theme_constant_override("shadow_offset_x", 3)
	boot_label.add_theme_constant_override("shadow_offset_y", 3)
	boot_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boot_layer.add_child(boot_label)

	# Keep the diagnostic visible across two rendered frames before creating the game.
	await get_tree().process_frame
	await get_tree().process_frame
	boot_layer.queue_free()

func _build_stage() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.position = Vector2(-1400, -100)
	backdrop.size = Vector2(2800, FLOOR_Y + 100)
	backdrop.color = Color(0.035, 0.05, 0.095)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	for i in range(9):
		var pillar := ColorRect.new()
		pillar.position = Vector2(-1000.0 + float(i) * 250.0, 150)
		pillar.size = Vector2(95, FLOOR_Y - 150)
		pillar.color = Color(0.07, 0.105, 0.17) if i % 2 == 0 else Color(0.085, 0.12, 0.19)
		pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pillar)

	var floor_visual := ColorRect.new()
	floor_visual.name = "FloorVisual"
	floor_visual.position = Vector2(-1200, FLOOR_Y)
	floor_visual.size = Vector2(2400, 180)
	floor_visual.color = Color(0.12, 0.15, 0.22)
	floor_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(floor_visual)

	var floor_body := StaticBody2D.new()
	floor_body.name = "Floor"
	floor_body.position = Vector2(0, FLOOR_Y + 40.0)
	add_child(floor_body)
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(2400, 80)
	floor_shape.shape = floor_rect
	floor_body.add_child(floor_shape)

	for wall_x in [STAGE_LEFT, STAGE_RIGHT]:
		var wall := StaticBody2D.new()
		wall.position = Vector2(wall_x, 300)
		add_child(wall)
		var wall_shape := CollisionShape2D.new()
		var wall_rect := RectangleShape2D.new()
		wall_rect.size = Vector2(40, 700)
		wall_shape.shape = wall_rect
		wall.add_child(wall_shape)

func _spawn_fighters() -> void:
	player = FighterScript.new()
	player.name = "Player1"
	player.is_dummy = false
	player.position = Vector2(-220, FLOOR_Y)
	add_child(player)

	dummy = FighterScript.new()
	dummy.name = "TrainingDummy"
	dummy.is_dummy = true
	dummy.position = Vector2(220, FLOOR_Y)
	add_child(dummy)

	player.set_opponent(dummy)
	dummy.set_opponent(player)

func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "FightCamera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.zoom = Vector2.ONE
	add_child(camera)
	camera.make_current()

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(dummy):
		return
	var midpoint: Vector2 = (player.global_position + dummy.global_position) * 0.5
	camera.global_position = midpoint + Vector2(0, -205)
	var separation := absf(player.global_position.x - dummy.global_position.x)
	var zoom_value := clampf(1.0 - maxf(0.0, separation - 300.0) / 1500.0, 0.62, 1.0)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom_value, 0.08)

func _build_touch_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "TouchControls"
	add_child(touch_layer)

	var controls := [
		{"label":"◀", "action":"move_left", "pos":Vector2(55, 565), "color":Color(0.12,0.32,0.58)},
		{"label":"▶", "action":"move_right", "pos":Vector2(145, 565), "color":Color(0.12,0.32,0.58)},
		{"label":"▲", "action":"move_up", "pos":Vector2(100, 475), "color":Color(0.12,0.32,0.58)},
		{"label":"L", "action":"attack_l", "pos":Vector2(1080, 555), "color":Color(0.08,0.4,0.78)},
		{"label":"M", "action":"attack_m", "pos":Vector2(1170, 485), "color":Color(0.12,0.55,0.38)},
		{"label":"H", "action":"attack_h", "pos":Vector2(990, 475), "color":Color(0.72,0.2,0.18)},
		{"label":"SD", "action":"super_dash", "pos":Vector2(1170, 625), "color":Color(0.72,0.4,0.08)}
	]
	for item in controls:
		_add_control_button(item["label"], item["action"], item["pos"], item["color"])

func _add_control_button(caption: String, action_name: String, button_pos: Vector2, tint: Color) -> void:
	var button := Button.new()
	button.name = "Touch_" + action_name
	button.text = caption
	button.position = button_pos
	button.size = Vector2(78, 78)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(tint.r, tint.g, tint.b, 0.82)
	normal.border_color = Color(0.75, 0.88, 1.0, 0.8)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(18)
	button.add_theme_stylebox_override("normal", normal)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(tint.r * 1.3, tint.g * 1.3, tint.b * 1.3, 1.0)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover", normal)
	button.button_down.connect(_press_action.bind(action_name))
	button.button_up.connect(_release_action.bind(action_name))
	touch_layer.add_child(button)

func _press_action(action_name: String) -> void:
	Input.action_press(action_name)

func _release_action(action_name: String) -> void:
	Input.action_release(action_name)

func _exit_tree() -> void:
	for action_name in ["move_left", "move_right", "move_up", "attack_l", "attack_m", "attack_h", "super_dash"]:
		Input.action_release(action_name)
