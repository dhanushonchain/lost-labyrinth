extends CanvasLayer

var vector := Vector2.ZERO

var _stick := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _attack := false
var _use := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	add_to_group("touch_controls")
	_build()
	_apply_visibility()
	get_tree().root.size_changed.connect(_apply_visibility)
	RiftFont.paint(self)


func consume_attack() -> bool:
	var pressed := _attack
	_attack = false
	return pressed


func consume_use() -> bool:
	var pressed := _use
	_use = false
	return pressed


func _apply_visibility() -> void:
	var screen := DisplayServer.screen_get_size()
	var phone := OS.has_feature("mobile") or (OS.has_feature("web") and screen.y > 0 and screen.y < 820)
	visible = DisplayServer.is_touchscreen_available() or phone


func _build() -> void:
	var stick := Control.new()
	stick.name = "Stick"
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick.draw.connect(_draw_stick)
	add_child(stick)

	var menu := _round_button("Menu", 46)
	menu.offset_left = 586
	menu.offset_top = 8
	menu.offset_right = 632
	menu.offset_bottom = 54
	menu.pressed.connect(_toggle_menu)
	add_child(menu)

	var open := _round_button("Open", 46)
	open.offset_left = 574
	open.offset_top = 176
	open.offset_right = 620
	open.offset_bottom = 222
	open.pressed.connect(func() -> void: _use = true)
	add_child(open)

	var strike := _round_button("", 58)
	strike.offset_left = 560
	strike.offset_top = 246
	strike.offset_right = 618
	strike.offset_bottom = 304
	strike.pressed.connect(func() -> void: _attack = true)
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.draw.connect(func() -> void: _draw_sword(mark, strike.button_pressed))
	strike.button_down.connect(mark.queue_redraw)
	strike.button_up.connect(mark.queue_redraw)
	strike.add_child(mark)
	add_child(strike)


func _round_button(label: String, _diameter: int) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.86, 0.5))
	button.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.7))
	button.add_theme_stylebox_override("normal", _disc(Color(0.08, 0.1, 0.12, 0.82), Color(0.78, 0.6, 0.3)))
	button.add_theme_stylebox_override("pressed", _disc(Color(0.28, 0.18, 0.08, 0.94), Color(1, 0.78, 0.4)))
	button.add_theme_stylebox_override("hover", _disc(Color(0.14, 0.16, 0.14, 0.9), Color(0.9, 0.7, 0.36)))
	button.add_theme_stylebox_override("focus", _disc(Color(0.08, 0.1, 0.12, 0.82), Color(0.78, 0.6, 0.3)))
	return button


func _disc(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(40)
	return box


func _draw_sword(node: Control, pressed: bool) -> void:
	var center := node.size * 0.5
	if center == Vector2.ZERO:
		return
	var blade := Color(1, 0.9, 0.62) if pressed else Color(0.94, 0.88, 0.74)
	var guard := Color(0.86, 0.62, 0.28)
	var grip := Color(0.42, 0.28, 0.16)
	var tip := center + Vector2(11, -16)
	var hilt := center + Vector2(-7, 8)
	node.draw_line(hilt, tip, blade, 3.0)
	node.draw_line(hilt + Vector2(-8, -3), hilt + Vector2(6, 5), guard, 3.0)
	node.draw_line(hilt, hilt + Vector2(-5, 7), grip, 3.0)
	node.draw_circle(hilt + Vector2(-6, 9), 2.2, guard)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.position.x < 250.0 and touch.position.y > 150.0:
			_stick = touch.index
			_origin = touch.position
			_knob = touch.position
			vector = Vector2.ZERO
			$Stick.queue_redraw()
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _stick:
			_stick = -1
			vector = Vector2.ZERO
			$Stick.queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _stick:
		var pull: Vector2 = event.position - _origin
		vector = pull.limit_length(46.0) / 46.0
		_knob = _origin + pull.limit_length(46.0)
		$Stick.queue_redraw()
		get_viewport().set_input_as_handled()


func _draw_stick() -> void:
	if _stick < 0:
		var center := Vector2(78, 286)
		$Stick.draw_arc(center, 40, 0, TAU, 32, Color(0.91, 0.77, 0.51, 0.45), 2)
		$Stick.draw_circle(center, 10, Color(0.91, 0.77, 0.51, 0.7))
		return
	$Stick.draw_arc(_origin, 46, 0, TAU, 32, Color(0.91, 0.77, 0.51, 0.55), 2)
	$Stick.draw_circle(_knob, 14, Color(1, 0.84, 0.55, 0.9))


func _toggle_menu() -> void:
	var menu := get_parent().get_node_or_null("PauseMenu")
	if menu == null:
		return
	if menu._open:
		menu._close()
	else:
		menu._open_menu()
