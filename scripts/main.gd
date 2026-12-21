extends Node2D

const FIGHTER_SCENE: PackedScene = preload("res://scenes/Fighter.tscn")
const STAGE_LEFT := -900.0
const STAGE_RIGHT := 900.0
const FLOOR_Y := 610.0

var player: Fighter
var dummy: Fighter
var camera: Camera2D
var camera_target := Vector2.ZERO
var touch_layer: CanvasLayer

func _ready() -> void:
	_build_stage()
	_spawn_fighters()
	_build_camera()
	_build_touch_controls()

func _build_stage() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.name = "Floor"
	floor_body.position = Vector2(0, FLOOR_Y + 40.0)
	add_child(floor_body)
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(2200, 80)
	floor_shape.shape = floor_rect
	floor_body.add_child(floor_shape)

	var floor_visual := Polygon2D.new()
	floor_visual.polygon = PackedVector2Array([Vector2(-1200, FLOOR_Y), Vector2(1200, FLOOR_Y), Vector2(1200, 760), Vector2(-1200, 760)])
	floor_visual.color = Color(0.12, 0.15, 0.22)
	add_child(floor_visual)

	for wall_x in [STAGE_LEFT, STAGE_RIGHT]:
		var wall := StaticBody2D.new()
		wall.position = Vector2(wall_x, 300)
		add_child(wall)
		var wall_shape := CollisionShape2D.new()
		var wall_rect := RectangleShape2D.new()
		wall_rect.size = Vector2(40, 700)
		wall_shape.shape = wall_rect
		wall.add_child(wall_shape)

	var backdrop := Polygon2D.new()
	backdrop.polygon = PackedVector2Array([Vector2(-1400, -100), Vector2(1400, -100), Vector2(1400, FLOOR_Y), Vector2(-1400, FLOOR_Y)])
	backdrop.color = Color(0.055, 0.075, 0.13)
	add_child(backdrop)
	move_child(backdrop, 0)

	for i in range(9):
		var pillar := Polygon2D.new()
		var x := -1000.0 + float(i) * 250.0
		pillar.polygon = PackedVector2Array([Vector2(x, 150), Vector2(x + 95, 150), Vector2(x + 95, FLOOR_Y), Vector2(x, FLOOR_Y)])
		pillar.color = Color(0.08, 0.12, 0.2) if i % 2 == 0 else Color(0.09, 0.14, 0.23)
		add_child(pillar)

func _spawn_fighters() -> void:
	player = FIGHTER_SCENE.instantiate() as Fighter
	player.name = "Player"
	player.position = Vector2(-220, FLOOR_Y)
	add_child(player)

	dummy = FIGHTER_SCENE.instantiate() as Fighter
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
	camera.position_smoothing_speed = 6.0
	camera.zoom = Vector2.ONE
	add_child(camera)
	camera.make_current()

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(dummy):
		return
	camera_target = (player.global_position + dummy.global_position) * 0.5
	camera_target.y -= 205.0
	camera.global_position = camera_target
	var distance := absf(player.global_position.x - dummy.global_position.x)
	var zoom_value := clampf(1.0 - maxf(0.0, distance - 300.0) / 1500.0, 0.62, 1.0)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom_value, 0.08)

func _build_touch_controls() -> void:
	touch_layer = CanvasLayer.new()
	touch_layer.name = "TouchControls"
	add_child(touch_layer)

	var controls := [
		{"label":"◀", "action":"move_left", "pos":Vector2(92, 610), "color":Color(0.18,0.35,0.55,0.82)},
		{"label":"▶", "action":"move_right", "pos":Vector2(202, 610), "color":Color(0.18,0.35,0.55,0.82)},
		{"label":"▲", "action":"move_up", "pos":Vector2(147, 535), "color":Color(0.18,0.35,0.55,0.82)},
		{"label":"L", "action":"attack_l", "pos":Vector2(1080, 610), "color":Color(0.12,0.48,0.78,0.9)},
		{"label":"M", "action":"attack_m", "pos":Vector2(1185, 555), "color":Color(0.18,0.58,0.42,0.9)},
		{"label":"H", "action":"attack_h", "pos":Vector2(1080, 500), "color":Color(0.78,0.28,0.22,0.9)},
		{"label":"SD", "action":"super_dash", "pos":Vector2(1185, 655), "color":Color(0.7,0.42,0.12,0.92)}
	]
	for item in controls:
		_add_touch_button(item.label, item.action, item.pos, item.color)

func _add_touch_button(button_text: String, action_name: String, button_pos: Vector2, tint: Color) -> void:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var center := Vector2(63.5, 63.5)
	for y in range(128):
		for x in range(128):
			var distance := Vector2(x, y).distance_to(center)
			if distance <= 60.0:
				var edge_alpha := 0.94 if distance < 55.0 else 0.72
				image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, tint.a * edge_alpha))
			elif distance <= 63.0:
				image.set_pixel(x, y, Color(0.8, 0.9, 1.0, 0.7))
	var texture := ImageTexture.create_from_image(image)

	var button := TouchScreenButton.new()
	button.name = "Touch_" + action_name
	button.action = action_name
	button.texture_normal = texture
	var circle := CircleShape2D.new()
	circle.radius = 62.0
	button.shape = circle
	button.position = button_pos
	touch_layer.add_child(button)

	var label := Label.new()
	label.text = button_text
	label.position = button_pos - Vector2(32, 22)
	label.size = Vector2(64, 44)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color(0,0,0,0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	touch_layer.add_child(label)
