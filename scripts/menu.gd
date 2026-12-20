extends Node2D

const TILES := preload("res://assets/tiles/dungeon.png")
const GLOW := preload("res://assets/lights/glow.png")
const TORCH_TEX := preload("res://assets/sprites/torch.png")
const TILE := 32


func _ready() -> void:
	_build_hall()
	_add_knight()
	RiftFont.paint($UI)
	$UI/Buttons/Continue.disabled = not SaveGame.has_save()
	$UI/Buttons/Play.grab_focus()
	$UI/Buttons/Play.pressed.connect(_play)
	$UI/Buttons/Continue.pressed.connect(_continue)
	$UI/Buttons/Multiplayer.pressed.connect(_multiplayer)


func _play() -> void:
	_fill_screen()
	SaveGame.clear()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _continue() -> void:
	if SaveGame.has_save():
		_fill_screen()
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func _fill_screen() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"document.documentElement.requestFullscreen && document.documentElement.requestFullscreen();"
			+ "if (screen.orientation && screen.orientation.lock) screen.orientation.lock('landscape').catch(function(){});",
			true
		)
	elif OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _multiplayer() -> void:
	$UI/Note.text = "Multiplayer is still sealed."
	$UI/Note.visible = true


func _build_hall() -> void:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = TILES
	atlas.texture_region_size = Vector2i(TILE, TILE)
	var source_id := tileset.add_source(atlas)
	for column in 8:
		atlas.create_tile(Vector2i(column, 0))
	var floor_layer := TileMapLayer.new()
	floor_layer.tile_set = tileset
	floor_layer.z_index = -10
	var wall_layer := TileMapLayer.new()
	wall_layer.tile_set = tileset
	wall_layer.z_index = -1
	add_child(floor_layer)
	add_child(wall_layer)
	for y in 12:
		for x in 20:
			var cell := Vector2i(x, y)
			if x == 0 or y == 0 or x == 19 or y == 11:
				wall_layer.set_cell(cell, source_id, Vector2i(6, 0))
			else:
				var variant := 0 if (x + y) % 3 else 1
				floor_layer.set_cell(cell, source_id, Vector2i(variant, 0))
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.36, 0.44, 0.48)
	add_child(ambient)
	_add_torch(Vector2(78, 78))
	_add_torch(Vector2(562, 78))


func _add_torch(at: Vector2) -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	frames.add_animation("burn")
	frames.set_animation_loop("burn", true)
	frames.set_animation_speed("burn", 8.0)
	for column in 4:
		var region := AtlasTexture.new()
		region.atlas = TORCH_TEX
		region.region = Rect2(column * 16, 0, 16, 24)
		frames.add_frame("burn", region)
	var torch := AnimatedSprite2D.new()
	torch.sprite_frames = frames
	torch.position = at
	torch.play("burn")
	var light := PointLight2D.new()
	light.texture = GLOW
	light.texture_scale = 2.8
	light.color = Color(1.0, 0.72, 0.42)
	light.energy = 1.55
	light.position = Vector2(0, -8)
	torch.add_child(light)
	add_child(torch)


func _add_knight() -> void:
	var knight := AnimatedSprite2D.new()
	knight.set_script(load("res://scripts/actor_visual.gd"))
	knight.sheet_path = "res://assets/sprites/player.png"
	knight.position = Vector2(320, 108)
	knight.scale = Vector2(2, 2)
	knight.modulate = Color(1.55, 1.42, 1.22)
	add_child(knight)
	var lamp := PointLight2D.new()
	lamp.texture = GLOW
	lamp.texture_scale = 3.1
	lamp.color = Color(1.0, 0.86, 0.62)
	lamp.energy = 1.7
	lamp.position = knight.position + Vector2(0, -16)
	add_child(lamp)
