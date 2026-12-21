extends CharacterBody2D
class_name Fighter

@export var is_dummy := false
@export var max_health := 1000
@export var walk_speed := 340.0
@export var jump_velocity := -760.0
@export var gravity := 1900.0
@export var air_dash_speed := 760.0
@export var super_dash_speed := 1050.0

var health := 1000
var facing := 1
var air_dash_available := true
var super_dash_active := false
var hitstun_frames := 0
var attack_frames := 0
var attack_damage := 0
var attack_hitstun := 0
var attack_has_hit := false
var input_buffer: Array[Dictionary] = []
var input_buffer_limit := 10
var hitstop_frames := 0
var dummy_recovery := 0
var opponent
var flash_frames := 0
var body_visual: ColorRect
var health_label: Label
var hitbox: Area2D
var hitbox_shape: CollisionShape2D
var hurtbox: Area2D

func _ready() -> void:
	health = max_health
	add_to_group("fighters")
	_build_fighter_nodes()
	if is_dummy:
		add_to_group("dummy")
		body_visual.color = Color(1.0, 0.38, 0.12)
	else:
		add_to_group("player")
		body_visual.color = Color(0.12, 0.55, 1.0)

func _build_fighter_nodes() -> void:
	var body_shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 22.0
	capsule.height = 100.0
	body_shape.shape = capsule
	body_shape.position = Vector2(0, -50)
	add_child(body_shape)

	body_visual = ColorRect.new()
	body_visual.name = "BodyVisual"
	body_visual.position = Vector2(-24, -100)
	body_visual.size = Vector2(48, 100)
	body_visual.color = Color(0.12, 0.55, 1.0)
	body_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body_visual)

	var head := ColorRect.new()
	head.position = Vector2(-18, -128)
	head.size = Vector2(36, 30)
	head.color = Color(0.96, 0.78, 0.62)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)

	health_label = Label.new()
	health_label.position = Vector2(-35, -158)
	health_label.size = Vector2(70, 24)
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.add_theme_color_override("font_color", Color.WHITE)
	health_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	health_label.add_theme_constant_override("shadow_offset_x", 1)
	health_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(health_label)

	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 2
	hurtbox.collision_mask = 0
	hurtbox.monitorable = true
	hurtbox.position = Vector2(0, -55)
	add_child(hurtbox)
	var hurt_shape := CollisionShape2D.new()
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = Vector2(72, 105)
	hurt_shape.shape = hurt_rect
	hurtbox.add_child(hurt_shape)
	hurtbox.add_to_group("hurtboxes")

	hitbox = Area2D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 2
	hitbox.monitoring = false
	hitbox.position = Vector2(55, -60)
	add_child(hitbox)
	hitbox_shape = CollisionShape2D.new()
	var attack_rect := RectangleShape2D.new()
	attack_rect.size = Vector2(85, 58)
	hitbox_shape.shape = attack_rect
	hitbox_shape.disabled = true
	hitbox.add_child(hitbox_shape)
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	_update_health_label()

func set_opponent(value) -> void:
	opponent = value

func _physics_process(delta: float) -> void:
	if hitstop_frames > 0:
		hitstop_frames -= 1
		return
	if flash_frames > 0:
		flash_frames -= 1
		body_visual.color = Color(1.0, 0.8, 0.8) if flash_frames % 2 == 0 else (Color(1.0, 0.38, 0.12) if is_dummy else Color(0.12, 0.55, 1.0))
	if is_dummy:
		_process_dummy(delta)
	else:
		_process_player(delta)
	_update_facing()
	move_and_slide()
	if is_on_floor():
		air_dash_available = true
		super_dash_active = false

func _process_player(delta: float) -> void:
	_capture_inputs()
	if hitstun_frames > 0:
		hitstun_frames -= 1
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_apply_gravity(delta)
		return
	if attack_frames > 0:
		attack_frames -= 1
		if attack_frames == 0:
			_end_attack()
		_apply_gravity(delta)
		return

	if _consume("super_dash"):
		_start_super_dash()
	elif _consume("attack_h"):
		_start_attack("Heavy")
	elif _consume("attack_m"):
		_start_attack("Medium")
	elif _consume("attack_l"):
		_start_attack("Light")
	elif _consume("move_up") and is_on_floor():
		velocity.y = jump_velocity
	elif _consume_dash():
		_start_air_dash()

	if super_dash_active:
		_homing_steer(delta)
	elif not is_on_floor() and not air_dash_available:
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
	else:
		velocity.x = Input.get_axis("move_left", "move_right") * walk_speed
	_apply_gravity(delta)

func _process_dummy(delta: float) -> void:
	if hitstun_frames > 0:
		hitstun_frames -= 1
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
	elif dummy_recovery > 0:
		dummy_recovery -= 1
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	_apply_gravity(delta)

func _capture_inputs() -> void:
	var actions := ["move_up", "attack_l", "attack_m", "attack_h", "super_dash"]
	for action_name in actions:
		if Input.is_action_just_pressed(action_name):
			input_buffer.push_front({"action": action_name, "frames": input_buffer_limit})
	for item in input_buffer:
		item["frames"] -= 1
	input_buffer = input_buffer.filter(func(item): return item["frames"] > 0)
	while input_buffer.size() > input_buffer_limit:
		input_buffer.pop_back()

func _consume(action_name: String) -> bool:
	for i in range(input_buffer.size()):
		if input_buffer[i]["action"] == action_name:
			input_buffer.remove_at(i)
			return true
	return false

func _consume_dash() -> bool:
	return air_dash_available and not is_on_floor() and (Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"))

func _start_air_dash() -> void:
	var direction := Input.get_axis("move_left", "move_right")
	if is_zero_approx(direction):
		direction = float(facing)
	velocity.x = signf(direction) * air_dash_speed
	velocity.y = 0.0
	air_dash_available = false

func _start_super_dash() -> void:
	if opponent == null:
		return
	super_dash_active = true
	air_dash_available = false
	attack_frames = 24
	attack_damage = 100
	attack_hitstun = 28
	attack_has_hit = false
	_set_hitbox_active(true)
	_homing_steer(0.0)

func _homing_steer(delta: float) -> void:
	if opponent == null or not is_instance_valid(opponent):
		return
	var direction: Vector2 = (opponent.global_position - global_position).normalized()
	velocity = velocity.lerp(direction * super_dash_speed, clampf(delta * 8.0, 0.0, 1.0))
	hitbox.position.x = 55.0 * facing

func _start_attack(kind: String) -> void:
	var data := {"Light":[45,13,8], "Medium":[80,18,12], "Heavy":[130,24,18]}
	var values: Array = data[kind]
	attack_damage = values[0]
	attack_frames = values[1]
	attack_hitstun = values[2]
	attack_has_hit = false
	velocity.x = 0.0
	hitbox.position.x = 55.0 * facing
	_set_hitbox_active(true)

func _set_hitbox_active(active: bool) -> void:
	hitbox_shape.set_deferred("disabled", not active)
	hitbox.set_deferred("monitoring", active)

func _end_attack() -> void:
	_set_hitbox_active(false)
	super_dash_active = false

func _on_hitbox_area_entered(area: Area2D) -> void:
	if attack_has_hit or not area.is_in_group("hurtboxes"):
		return
	var target = area.get_parent()
	if target == null or target == self or not target.has_method("take_hit"):
		return
	attack_has_hit = true
	target.take_hit(attack_damage, attack_hitstun, facing)
	_apply_hitstop(6)

func take_hit(damage: int, stun: int, direction: int) -> void:
	health = maxi(0, health - damage)
	hitstun_frames = stun
	dummy_recovery = 45
	velocity.x = float(direction) * 330.0
	velocity.y = -100.0
	flash_frames = 10
	if health <= 0:
		health = max_health
	_update_health_label()

func _apply_hitstop(frames: int) -> void:
	hitstop_frames = maxi(hitstop_frames, frames)
	if opponent != null and is_instance_valid(opponent):
		opponent.hitstop_frames = maxi(opponent.hitstop_frames, frames)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

func _update_facing() -> void:
	if opponent != null and is_instance_valid(opponent) and not super_dash_active and attack_frames == 0:
		facing = 1 if opponent.global_position.x > global_position.x else -1
		hitbox.position.x = 55.0 * facing

func _update_health_label() -> void:
	if is_instance_valid(health_label):
		health_label.text = str(health)
