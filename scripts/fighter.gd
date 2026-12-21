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
var grounded := false
var air_dash_available := true
var super_dash_active := false
var hitstun_frames := 0
var attack_frames := 0
var attack_name := ""
var attack_damage := 0
var attack_hitstun := 0
var attack_has_hit := false
var input_buffer: Array[Dictionary] = []
var input_buffer_limit := 10
var hitstop_frames := 0
var dummy_recovery := 0
var opponent: Fighter
var flash_frames := 0
var gravity_enabled := true

@onready var hitbox: Area2D = $Hitbox
@onready var hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var body_visual: Polygon2D = $BodyVisual
@onready var health_label: Label = $HealthLabel

func _ready() -> void:
	health = max_health
	add_to_group("fighters")
	if is_dummy:
		add_to_group("dummy")
		body_visual.color = Color(0.95, 0.34, 0.25)
	else:
		add_to_group("player")
		body_visual.color = Color(0.18, 0.68, 1.0)
	hitbox.monitoring = false
	hitbox_shape.disabled = true
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hurtbox.monitorable = true
	hurtbox.add_to_group("hurtboxes")
	_update_visual()

func set_opponent(value: Fighter) -> void:
	opponent = value

func _physics_process(delta: float) -> void:
	if hitstop_frames > 0:
		hitstop_frames -= 1
		return
	if flash_frames > 0:
		flash_frames -= 1
		body_visual.modulate = Color(1.0, 0.65, 0.65) if flash_frames % 2 == 0 else Color.WHITE
	else:
		body_visual.modulate = Color.WHITE

	if is_dummy:
		_process_dummy(delta)
	else:
		_process_player(delta)

	_update_facing()
	_update_visual()
	move_and_slide()
	grounded = is_on_floor()
	if grounded:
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
	elif _consume("move_up") and grounded:
		velocity.y = jump_velocity
		grounded = false
	elif _consume_dash():
		_start_air_dash()

	if super_dash_active:
		_homing_steer(delta)
	elif not grounded and air_dash_available == false:
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
	else:
		var axis := Input.get_axis("move_left", "move_right")
		velocity.x = axis * walk_speed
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
	for action in actions:
		if Input.is_action_just_pressed(action):
			input_buffer.push_front({"action": action, "frames": input_buffer_limit})
	for item in input_buffer:
		item["frames"] -= 1
	input_buffer = input_buffer.filter(func(item): return item["frames"] > 0)
	while input_buffer.size() > input_buffer_limit:
		input_buffer.pop_back()

func _consume(action: String) -> bool:
	for i in range(input_buffer.size()):
		if input_buffer[i]["action"] == action:
			input_buffer.remove_at(i)
			return true
	return false

func _consume_dash() -> bool:
	if not air_dash_available:
		return false
	if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
		return not grounded
	return false

func _start_air_dash() -> void:
	var axis := Input.get_axis("move_left", "move_right")
	if is_zero_approx(axis):
		axis = float(facing)
	velocity.x = sign(axis) * air_dash_speed
	velocity.y = 0.0
	air_dash_available = false

func _start_super_dash() -> void:
	if opponent == null:
		return
	super_dash_active = true
	hitbox.position.x = 52.0 * facing
	air_dash_available = false
	attack_frames = 24
	attack_name = "Super Dash"
	attack_damage = 100
	attack_hitstun = 28
	attack_has_hit = false
	hitbox_shape.disabled = false
	hitbox.monitoring = true
	_homing_steer(0.0)

func _homing_steer(delta: float) -> void:
	if opponent == null:
		return
	var direction := (opponent.global_position - global_position).normalized()
	velocity = velocity.lerp(direction * super_dash_speed, clampf(delta * 8.0, 0.0, 1.0))
	if global_position.distance_to(opponent.global_position) < 75.0 and not attack_has_hit:
		velocity *= 0.35

func _start_attack(kind: String) -> void:
	var data := {
		"Light": [45, 13, 8],
		"Medium": [80, 18, 12],
		"Heavy": [130, 24, 18]
	}
	var values: Array = data[kind]
	attack_name = kind
	attack_damage = values[0]
	attack_frames = values[1]
	attack_hitstun = values[2]
	attack_has_hit = false
	velocity.x = 0.0
	hitbox.position.x = 52.0 * facing
	hitbox_shape.disabled = false
	hitbox.monitoring = true

func _end_attack() -> void:
	hitbox.monitoring = false
	hitbox_shape.disabled = true
	super_dash_active = false
	attack_name = ""

func _on_hitbox_area_entered(area: Area2D) -> void:
	if attack_has_hit or not area.is_in_group("hurtboxes"):
		return
	var target := area.get_parent() as Fighter
	if target == null or target == self:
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
	health_label.text = str(health)

func _apply_hitstop(frames: int) -> void:
	hitstop_frames = maxi(hitstop_frames, frames)
	if opponent != null:
		opponent.hitstop_frames = maxi(opponent.hitstop_frames, frames)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

func _update_facing() -> void:
	if opponent != null and not super_dash_active and attack_frames == 0:
		facing = 1 if opponent.global_position.x > global_position.x else -1
		body_visual.scale.x = float(facing)

func _update_visual() -> void:
	health_label.text = str(health)
