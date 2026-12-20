extends Node2D

# Pixel art lives in res://assets and is rebuilt by tools/build_art.py.
signal hint_changed(text: String)
signal reward_found(message: String)

const TILE := 32
const MAP_W := 24
const MAP_H := 15
const SKELETON_SCENE := preload("res://scenes/skeleton.tscn")
const TILES := preload("res://assets/tiles/dungeon.png")
const GLOW := preload("res://assets/lights/glow.png")
const TORCH_TEX := preload("res://assets/sprites/torch.png")
const STATUE_TEX := preload("res://assets/sprites/statue.png")

const SKELETON_SLOTS: Array[Vector2i] = [Vector2i(8, 6), Vector2i(15, 6)]

const PILLARS: Array[Vector2i] = [
	Vector2i(6, 4), Vector2i(12, 4), Vector2i(17, 4),
	Vector2i(6, 9), Vector2i(17, 9),
	Vector2i(9, 11), Vector2i(14, 11),
]

var _source_id := 0
var _alive := 0
var _hint := ""
var _time := 0.0
var _save_tick := 0.0
var _torch_frames: SpriteFrames
var _decor := {}


func _ready() -> void:
	y_sort_enabled = true
	_decor = {
		Vector2i(4, 12): Vector2i(3, 0),
		Vector2i(19, 12): Vector2i(3, 0),
		Vector2i(7, 7): Vector2i(3, 0),
		Vector2i(14, 5): Vector2i(3, 0),
		Vector2i(6, 10): Vector2i(4, 0),
		Vector2i(5, 10): Vector2i(4, 0),
		Vector2i(20, 8): Vector2i(4, 0),
		Vector2i(16, 10): Vector2i(5, 0),
		Vector2i(17, 10): Vector2i(5, 0),
		Vector2i(18, 10): Vector2i(5, 0),
		Vector2i(8, 5): Vector2i(2, 0),
		Vector2i(15, 8): Vector2i(2, 0),
	}
	_torch_frames = _make_torch_frames()
	_build_map()
	_add_ambient()
	for cell in PILLARS:
		_add_pillar(cell)
	_add_statue(Vector2i(4, 10))
	_add_statue(Vector2i(20, 7))
	# Keep the flame inside the room. A light sitting on a wall occluder never reaches the floor.
	for at in [
		Vector2(3 * TILE + 16, TILE + 14),
		Vector2(12 * TILE + 16, TILE + 14),
		Vector2(20 * TILE + 16, TILE + 14),
		Vector2(5 * TILE + 16, (MAP_H - 1) * TILE - 18),
		Vector2(12 * TILE + 16, (MAP_H - 1) * TILE - 18),
		Vector2(18 * TILE + 16, (MAP_H - 1) * TILE - 18),
		Vector2(TILE + 16, 7 * TILE + 16),
		Vector2((MAP_W - 1) * TILE - 16, 8 * TILE + 16),
		Vector2(8 * TILE + 16, 8 * TILE + 8),
		Vector2(16 * TILE + 16, 7 * TILE + 8),
	]:
		_add_torch(at)
	$Player.position = _feet(Vector2i(12, 12))
	$Chest.position = _feet(Vector2i(12, 8))
	$Chest.looted.connect(_on_looted)
	var saved := SaveGame.read_data()
	if saved.is_empty():
		_spawn_skeletons(SKELETON_SLOTS)
	else:
		_apply_save(saved)
	$Player.health_changed.connect(func(_current, _maximum): _autosave())
	_autosave()
	var camera := $Player/Camera2D as Camera2D
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_W * TILE
	camera.limit_bottom = MAP_H * TILE


func _process(delta: float) -> void:
	_time += delta
	for light in get_tree().get_nodes_in_group("torch_light"):
		var phase := float(light.get_meta("phase"))
		var wobble := sin(_time * 5.2 + phase) * 0.08
		if randf() < 0.012:
			wobble -= 0.22
		light.energy = 1.35 + wobble
	var next := ""
	if not $Player.is_down() and not $Chest.opened:
		if $Player.global_position.distance_to($Chest.global_position) < 42.0:
			next = "E  Open the chest" if $Chest.unlocked else "Something still holds the lock."
	if next != _hint:
		_hint = next
		hint_changed.emit(next)
	_save_tick += delta
	if _save_tick >= 2.0:
		_save_tick = 0.0
		_autosave()


func _on_skeleton_died() -> void:
	_alive -= 1
	if _alive <= 0:
		$Chest.unlock()
	_autosave()


func _on_looted(message: String) -> void:
	reward_found.emit(message)
	_autosave()


func _build_map() -> void:
	var tileset := _make_tileset()
	$Floor.tile_set = tileset
	$Walls.tile_set = tileset
	for y in MAP_H:
		for x in MAP_W:
			var cell := Vector2i(x, y)
			if x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1:
				$Walls.set_cell(cell, _source_id, Vector2i(6, 0))
			else:
				$Floor.set_cell(cell, _source_id, _floor_coords(cell))


func _make_tileset() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = TILES
	atlas.texture_region_size = Vector2i(TILE, TILE)
	_source_id = tileset.add_source(atlas)
	for column in 8:
		atlas.create_tile(Vector2i(column, 0))
	var wall := atlas.get_tile_data(Vector2i(6, 0), 0)
	var quad := PackedVector2Array([
		Vector2(0, 0), Vector2(TILE, 0), Vector2(TILE, TILE), Vector2(0, TILE),
	])
	wall.add_collision_polygon(0)
	wall.set_collision_polygon_points(0, 0, quad)
	return tileset


func _floor_coords(cell: Vector2i) -> Vector2i:
	if _decor.has(cell):
		return _decor[cell]
	var n := absi(cell.x * 73856093 ^ cell.y * 19349663) % 100
	return Vector2i(0, 0) if n < 55 else Vector2i(1, 0)


func _add_ambient() -> void:
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.24, 0.32, 0.36)
	ambient.z_index = -20
	add_child(ambient)


func _add_pillar(cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.position = Vector2(cell.x * TILE + TILE * 0.5, (cell.y + 1) * TILE)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	shape.position = Vector2(0, -16)
	body.add_child(shape)
	var sprite := Sprite2D.new()
	sprite.texture = TILES
	sprite.region_enabled = true
	sprite.region_rect = Rect2(7 * TILE, 0, TILE, TILE)
	sprite.position = Vector2(0, -TILE * 0.5)
	body.add_child(sprite)
	add_child(body)


func _add_statue(cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.position = _feet(cell)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 10)
	shape.shape = rect
	shape.position = Vector2(0, -6)
	body.add_child(shape)
	var sprite := Sprite2D.new()
	sprite.texture = STATUE_TEX
	sprite.position = Vector2(0, -24)
	body.add_child(sprite)
	add_child(body)


func _add_torch(at: Vector2) -> void:
	var torch := AnimatedSprite2D.new()
	torch.sprite_frames = _torch_frames
	torch.position = at
	torch.play("burn")
	var light := PointLight2D.new()
	light.texture = GLOW
	light.texture_scale = 3.3
	light.color = Color(1.0, 0.68, 0.38)
	light.energy = 1.35
	light.position = Vector2(0, -8)
	# Pillar occluders were throwing full-height shadow strips across the hall.
	light.shadow_enabled = false
	light.set_meta("phase", randf() * TAU)
	light.add_to_group("torch_light")
	torch.add_child(light)
	add_child(torch)


func _make_torch_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	frames.add_animation("burn")
	frames.set_animation_loop("burn", true)
	frames.set_animation_speed("burn", 8.0)
	for column in 4:
		var atlas := AtlasTexture.new()
		atlas.atlas = TORCH_TEX
		atlas.region = Rect2(column * 16, 0, 16, 24)
		frames.add_frame("burn", atlas)
	return frames


func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE * 0.5, cell.y * TILE + TILE * 0.5)


func _spawn_skeletons(cells: Array) -> void:
	for slot in cells.size():
		var cell = cells[slot]
		var skeleton = SKELETON_SCENE.instantiate()
		skeleton.set_meta("slot", slot)
		skeleton.position = cell if cell is Vector2 else _feet(cell)
		add_child(skeleton)
		skeleton.died.connect(_on_skeleton_died)
		_alive += 1


func _apply_save(saved: Dictionary) -> void:
	$Player.apply_state(saved["player"])
	$Chest.apply_state(bool(saved["chest_unlocked"]), bool(saved["chest_opened"]))
	var slots: Array = saved["skeletons"]
	for entry in slots:
		if not bool(entry["alive"]):
			continue
		var skeleton = SKELETON_SCENE.instantiate()
		skeleton.set_meta("slot", int(entry["slot"]))
		add_child(skeleton)
		skeleton.apply_state(int(entry["health"]), Vector2(float(entry["x"]), float(entry["y"])))
		skeleton.died.connect(_on_skeleton_died)
		_alive += 1


func _autosave() -> void:
	if $Player.is_down() or $Player.hp() <= 0:
		SaveGame.clear()
		return
	SaveGame.write_data(_capture())


func _capture() -> Dictionary:
	var skeletons: Array = []
	for slot in SKELETON_SLOTS.size():
		var found = null
		for node in get_tree().get_nodes_in_group("skeleton"):
			if int(node.get_meta("slot")) == slot:
				found = node
				break
		if found == null or found.is_down():
			skeletons.append({"slot": slot, "alive": false})
		else:
			var state = found.export_state()
			state["slot"] = slot
			skeletons.append(state)
	return {
		"player": $Player.export_state(),
		"skeletons": skeletons,
		"chest_unlocked": $Chest.unlocked,
		"chest_opened": $Chest.opened,
	}
