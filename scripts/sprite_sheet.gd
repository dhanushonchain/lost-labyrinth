extends RefCounted

const FRAME := 48

# Rows are packed left to right, four frames each, in the order of `names`.
static func build(path: String, names: PackedStringArray) -> SpriteFrames:
	var texture := load(path) as Texture2D
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for row in names.size():
		var name := names[row]
		frames.add_animation(name)
		var speed := 8.0
		var loops := true
		if name.begins_with("attack"):
			speed = 12.0
			loops = false
		elif name == "death":
			speed = 8.0
			loops = false
		elif name.begins_with("idle"):
			speed = 5.0
		frames.set_animation_loop(name, loops)
		frames.set_animation_speed(name, speed)
		for col in 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
			frames.add_frame(name, atlas)
	return frames
