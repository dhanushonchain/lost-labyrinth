extends AnimatedSprite2D

const Sheet = preload("res://scripts/sprite_sheet.gd")

@export var sheet_path := "res://assets/sprites/player.png"
@export var include_death := false

func _ready() -> void:
	var names: PackedStringArray = [
		"idle_down", "walk_down", "idle_up", "walk_up",
		"idle_side", "walk_side", "attack_down", "attack_up", "attack_side",
	]
	if include_death:
		names.append("death")
	sprite_frames = Sheet.build(sheet_path, names)
	play("idle_down")
