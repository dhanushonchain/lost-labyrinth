extends CharacterBody2D

# Shared facing presentation. Gameplay stays on the player and skeleton scripts.
func show_anim(state: String, facing: Vector2) -> void:
	var visual := $Visual as AnimatedSprite2D
	if visual == null or visual.sprite_frames == null:
		return
	if state == "death":
		visual.flip_h = false
		if visual.animation != "death":
			visual.play("death")
		return
	var dir := "side"
	if absf(facing.y) > absf(facing.x):
		dir = "down" if facing.y > 0.0 else "up"
	var anim := "%s_%s" % [state, dir]
	var flip := facing.x < 0.0
	if visual.flip_h != flip:
		visual.flip_h = flip
	if visual.animation != anim and visual.sprite_frames.has_animation(anim):
		visual.play(anim)
