extends CanvasLayer


var _open := false
var _hint_was_visible := false
var _reward_was_visible := false
var _fall_was_visible := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event is InputEventKey or not event.pressed:
		return
	if event.physical_keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if _open:
		_close()
	else:
		_open_menu()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.62)
	dim.offset_right = 640
	dim.offset_bottom = 360
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var knight := AnimatedSprite2D.new()
	knight.set_script(load("res://scripts/actor_visual.gd"))
	knight.sheet_path = "res://assets/sprites/player.png"
	knight.position = Vector2(320, 108)
	knight.scale = Vector2(2, 2)
	add_child(knight)

	var wordmark := Label.new()
	wordmark.name = "Wordmark"
	wordmark.text = "Lost\nLabyrinth"
	wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wordmark.offset_left = 40
	wordmark.offset_top = 148
	wordmark.offset_right = 600
	wordmark.offset_bottom = 222
	wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wordmark.add_theme_font_size_override("font_size", 30)
	wordmark.add_theme_color_override("font_color", Color(0.91, 0.77, 0.51))
	wordmark.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02))
	wordmark.add_theme_constant_override("outline_size", 2)
	add_child(wordmark)

	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.offset_left = 210
	buttons.offset_top = 236
	buttons.offset_right = 430
	buttons.offset_bottom = 356
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)

	var play := _button("New Game")
	play.name = "Play"
	var continue_run := _button("Continue")
	continue_run.name = "Continue"
	var multiplayer := _button("Multiplayer")
	buttons.add_child(play)
	buttons.add_child(continue_run)
	buttons.add_child(multiplayer)
	play.pressed.connect(_play)
	continue_run.pressed.connect(_close)
	multiplayer.pressed.connect(_multiplayer)

	var note := Label.new()
	note.name = "Note"
	note.visible = false
	note.offset_left = 80
	note.offset_top = 8
	note.offset_right = 560
	note.offset_bottom = 32
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 10)
	note.add_theme_color_override("font_color", Color(0.8, 0.74, 0.6))
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	note.add_theme_constant_override("outline_size", 2)
	add_child(note)
	RiftFont.paint(self)


func _button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(220, 34)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color(0.94, 0.88, 0.74))
	button.add_theme_color_override("font_hover_color", Color(1, 0.86, 0.55))
	button.add_theme_color_override("font_focus_color", Color(1, 0.9, 0.62))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.82, 0.45))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.38))
	button.add_theme_stylebox_override("normal", _style(Color(0.1, 0.13, 0.15, 0.94), Color(0.42, 0.38, 0.3)))
	button.add_theme_stylebox_override("hover", _style(Color(0.16, 0.18, 0.16, 0.96), Color(0.86, 0.62, 0.32)))
	button.add_theme_stylebox_override("focus", _style(Color(0.14, 0.16, 0.14, 0.96), Color(0.95, 0.74, 0.4)))
	button.add_theme_stylebox_override("pressed", _style(Color(0.22, 0.16, 0.1, 0.98), Color(0.95, 0.74, 0.4)))
	button.add_theme_stylebox_override("disabled", _style(Color(0.08, 0.09, 0.1, 0.8), Color(0.24, 0.24, 0.22)))
	return button


func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _open_menu() -> void:
	var alive := _player_alive()
	$Buttons/Continue.disabled = not alive
	$Note.visible = false
	_open = true
	visible = true
	get_tree().paused = true
	if alive:
		$Buttons/Continue.grab_focus()
	else:
		$Buttons/Play.grab_focus()
	_set_captions(false)
	var room := get_parent().get_node_or_null("Room")
	if room != null:
		room.call("_autosave")


func _close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	_set_captions(true)
	if _player_alive():
		get_tree().paused = false


func _play() -> void:
	get_tree().paused = false
	SaveGame.clear()
	get_tree().reload_current_scene()


func _multiplayer() -> void:
	$Note.text = "Multiplayer is still sealed."
	$Note.visible = true


func _set_captions(show: bool) -> void:
	var hud := get_parent().get_node_or_null("HUD")
	if hud == null:
		return
	var hint := hud.get_node("HintLabel")
	var reward := hud.get_node("RewardLabel")
	var fall := hud.get_node("GameOverLabel")
	if show:
		hint.visible = _hint_was_visible
		reward.visible = _reward_was_visible
		fall.visible = _fall_was_visible
	else:
		_hint_was_visible = hint.visible
		_reward_was_visible = reward.visible
		_fall_was_visible = fall.visible
		hint.visible = false
		reward.visible = false
		fall.visible = false


func _player_alive() -> bool:
	var player := get_parent().get_node_or_null("Room/Player")
	return player != null and not player.is_down() and player.hp() > 0
