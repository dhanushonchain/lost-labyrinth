extends CanvasLayer

const Hearts = preload("res://scripts/hearts.gd")

@onready var hearts: Hearts = $Hearts
@onready var hint_label: Label = $HintLabel
@onready var reward_label: Label = $RewardLabel
@onready var game_over_label: Label = $GameOverLabel

var _controls := "WASD move     Space strike     E use     Esc menu"
var _show_controls := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game_over_label.visible = false
	reward_label.visible = false
	var touch := get_tree().get_first_node_in_group("touch_controls")
	if touch != null and touch.visible:
		_show_controls = false
	show_hint("")


func update_health(current: int, maximum: int) -> void:
	hearts.set_health(current, maximum)


func show_hint(text: String) -> void:
	if game_over_label.visible:
		return
	if text == "":
		hint_label.text = _controls if _show_controls else ""
		hint_label.visible = _show_controls
	else:
		hint_label.text = text
		hint_label.visible = true


func show_reward(text: String) -> void:
	reward_label.text = text
	reward_label.visible = true
	_show_controls = false
	if hint_label.text == _controls:
		hint_label.visible = false


func show_game_over() -> void:
	var touch := get_tree().get_first_node_in_group("touch_controls")
	if touch != null and touch.visible:
		game_over_label.text = "You fall\nTap to try again"
	game_over_label.visible = true
	hint_label.visible = false
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if not game_over_label.visible or event.is_echo():
		return
	var retry := false
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
		retry = true
	elif event is InputEventScreenTouch and event.pressed:
		retry = true
	if not retry:
		return
	get_viewport().set_input_as_handled()
	get_tree().paused = false
	get_tree().reload_current_scene()
