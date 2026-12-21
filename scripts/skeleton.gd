extends "res://scripts/actor.gd"

signal died

const HealthScript = preload("res://scripts/health.gd")

@export var speed := 62.0
@export var attack_damage := 1
@export var aggro_range := 230.0
@export var strike_range := 30.0
const STRIKE_DELAY := 0.0001

var facing := Vector2.DOWN
var _dead := false
var _attacking := false
var _attack_time := 0.0
var _did_strike := false
var _flash := 0.0

@onready var health: HealthScript = $Health


func _ready() -> void:
	add_to_group("skeleton")
	motion_mode = MOTION_MODE_FLOATING
	health.changed.connect(func(_current, _maximum): queue_redraw())
	health.setup()


func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector2.ZERO
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.is_down():
		_attacking = false
		$Hitbox.monitoring = false
		velocity = Vector2.ZERO
		move_and_slide()
		show_anim("idle", facing)
		return
	var to: Vector2 = player.global_position - global_position
	var distance := to.length()
	if distance > 4.0:
		facing = to.normalized()
	if _attacking:
		_attack_time += delta
		velocity = Vector2.ZERO
		move_and_slide()
		if _attack_time >= STRIKE_DELAY and not _did_strike:
			_did_strike = true
			for body in $Hitbox.get_overlapping_bodies():
				if body.is_in_group("player"):
					body.call("take_damage", attack_damage)
			$Hitbox.monitoring = false
		if _attack_time >= 0.56:
			_attacking = false
			$Hitbox.monitoring = false
		show_anim("attack", facing)
		return
	if distance < strike_range:
		_attacking = true
		_attack_time = 0.0
		_did_strike = false
		$Hitbox.monitoring = true
		$Hitbox.position = facing * 18.0 + Vector2(0, -8)
		show_anim("attack", facing)
		velocity = Vector2.ZERO
		return
	if distance < aggro_range:
		velocity = (facing * speed + _separate()).limit_length(speed)
		move_and_slide()
		show_anim("walk", facing)
	else:
		velocity = Vector2.ZERO
		move_and_slide()
		show_anim("idle", facing)


func _process(delta: float) -> void:
	if _flash <= 0.0:
		return
	_flash = maxf(_flash - delta, 0.0)
	if _flash == 0.0:
		$Visual.modulate = Color.WHITE


func is_down() -> bool:
	return _dead


func export_state() -> Dictionary:
	return {
		"alive": not _dead,
		"health": health.current,
		"x": global_position.x,
		"y": global_position.y,
	}


func apply_state(health_value: int, at: Vector2) -> void:
	health.current = health_value
	global_position = at
	health.changed.emit(health.current, health.max_health)
	queue_redraw()


func take_damage(amount: int) -> void:
	if _dead or amount <= 0:
		return
	$Visual.modulate = Color(1.8, 1.45, 1.2)
	_flash = 0.08
	if health.apply_damage(amount):
		_die()


func _die() -> void:
	_dead = true
	_attacking = false
	velocity = Vector2.ZERO
	$Hitbox.monitoring = false
	$CollisionShape2D.set_deferred("disabled", true)
	show_anim("death", facing)
	died.emit()
	queue_redraw()
	await get_tree().create_timer(0.55).timeout
	queue_free()


func _separate() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("skeleton"):
		if other == self:
			continue
		var away: Vector2 = global_position - (other as Node2D).global_position
		if away.length() < 22.0 and away.length() > 0.1:
			push += away.normalized() * 48.0
	return push


func _draw() -> void:
	if _dead or health.current <= 0:
		return
	var ratio := float(health.current) / float(health.max_health)
	draw_rect(Rect2(-8, -46, 16, 3), Color(0.04, 0.05, 0.06, 0.9))
	draw_rect(Rect2(-8, -46, 16.0 * ratio, 3), Color(0.62, 0.2, 0.16, 1))
