extends "res://scripts/actor.gd"

signal health_changed(current: int, maximum: int)
signal hurt
signal died

const HealthScript = preload("res://scripts/health.gd")

@export var speed := 140.0
@export var attack_damage := 1
@export var attack_cooldown := 0.46
@export var attack_duration := 0.34
@export var invuln_msec := 650

var facing := Vector2.DOWN
var _dead := false
var _attack_left := 0.0
var _strike_in := 0.0
var _did_strike := true
var _next_attack := 0.0
var _invuln_until_msec := 0

@onready var health: HealthScript = $Health


func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING
	health.changed.connect(_on_health_changed)
	health.setup()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var direction := _read_direction()
	var touch := get_tree().get_first_node_in_group("touch_controls")
	if touch != null and touch.visible:
		if touch.consume_attack():
			_begin_attack()
		if touch.consume_use():
			_try_use()
	var attacking := _attack_left > 0.0
	if direction != Vector2.ZERO and not attacking:
		facing = direction
	velocity = direction * (speed * (0.35 if attacking else 1.0))
	move_and_slide()
	if attacking:
		_attack_left = maxf(_attack_left - delta, 0.0)
		_strike_in -= delta
		if _strike_in <= 0.0 and not _did_strike:
			_did_strike = true
			_land_hit()
			$Hitbox.monitoring = false
		if _attack_left <= 0.0:
			$Hitbox.monitoring = false
	if attacking:
		show_anim("attack", facing)
	elif direction != Vector2.ZERO:
		show_anim("walk", facing)
	else:
		show_anim("idle", facing)


func _process(_delta: float) -> void:
	if _dead:
		return
	var blinking := Time.get_ticks_msec() < _invuln_until_msec and int(Time.get_ticks_msec() / 80) % 2 == 1
	$Visual.modulate.a = 0.35 if blinking else 1.0


func _unhandled_input(event: InputEvent) -> void:
	if _dead or event.is_echo():
		return
	if event.is_action_pressed("ui_accept"):
		_begin_attack()
	elif event is InputEventMouseButton and not _touch_on():
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			var aim := global_position.direction_to(get_global_mouse_position())
			if aim.length_squared() > 0.0001 and _attack_left <= 0.0:
				facing = aim
			_begin_attack()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_E:
		_try_use()


func take_damage(amount: int) -> void:
	if _dead or amount <= 0:
		return
	var now := Time.get_ticks_msec()
	if now < _invuln_until_msec:
		return
	_invuln_until_msec = now + invuln_msec
	health.apply_damage(amount)
	hurt.emit()
	if health.current == 0:
		_dead = true
		$Visual.visible = false
		$Hitbox.monitoring = false
		velocity = Vector2.ZERO
		set_physics_process(false)
		died.emit()


func claim_reward() -> String:
	if health.current < health.max_health:
		health.heal(3)
		return "A warm phial. You drink."
	attack_damage += 1
	return "A whetstone. Your strikes cut deeper."


func hp() -> int:
	return health.current


func max_hp() -> int:
	return health.max_health


func is_down() -> bool:
	return _dead


func export_state() -> Dictionary:
	return {
		"health": health.current,
		"max_health": health.max_health,
		"attack_damage": attack_damage,
		"x": global_position.x,
		"y": global_position.y,
		"facing_x": facing.x,
		"facing_y": facing.y,
	}


func apply_state(data: Dictionary) -> void:
	health.max_health = int(data["max_health"])
	health.current = int(data["health"])
	attack_damage = int(data["attack_damage"])
	facing = Vector2(float(data["facing_x"]), float(data["facing_y"]))
	global_position = Vector2(float(data["x"]), float(data["y"]))
	health.changed.emit(health.current, health.max_health)
	show_anim("idle", facing)


func _on_health_changed(current: int, maximum: int) -> void:
	health_changed.emit(current, maximum)


func _begin_attack() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_attack:
		return
	_next_attack = now + attack_cooldown
	_attack_left = attack_duration
	_strike_in = 0.12
	_did_strike = false
	var aim := facing if facing.length_squared() > 0.001 else Vector2.DOWN
	$Hitbox.position = aim.normalized() * 22.0 + Vector2(0, -10)
	$Hitbox.monitoring = true
	show_anim("attack", facing)


func _land_hit() -> void:
	for body in $Hitbox.get_overlapping_bodies():
		if body.is_in_group("skeleton"):
			body.call("take_damage", attack_damage)


func _try_use() -> void:
	var chest = get_tree().get_first_node_in_group("chest")
	if chest != null and global_position.distance_to(chest.global_position) < 42.0:
		chest.try_open(self)


func _touch_on() -> bool:
	var touch := get_tree().get_first_node_in_group("touch_controls")
	return touch != null and touch.visible


func _read_direction() -> Vector2:
	var x := Input.get_axis("ui_left", "ui_right")
	var y := Input.get_axis("ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		y += 1.0
	var direction := Vector2(x, y)
	var touch := get_tree().get_first_node_in_group("touch_controls")
	if touch != null and touch.visible:
		direction += touch.vector
	return direction.limit_length(1.0)
