extends StaticBody2D

signal looted(message: String)

var unlocked := false
var opened := false


func _ready() -> void:
	add_to_group("chest")


func unlock() -> void:
	if opened:
		return
	unlocked = true
	$Sprite.modulate = Color(1.2, 1.08, 0.82)


func apply_state(is_unlocked: bool, is_opened: bool) -> void:
	unlocked = is_unlocked
	opened = is_opened
	if opened:
		$Sprite.region_rect = Rect2(48, 0, 48, 32)
		$Sprite.modulate = Color.WHITE
	elif unlocked:
		$Sprite.modulate = Color(1.2, 1.08, 0.82)


func try_open(player) -> void:
	if opened or not unlocked or player.is_down():
		return
	opened = true
	$Sprite.region_rect = Rect2(48, 0, 48, 32)
	$Sprite.modulate = Color.WHITE
	looted.emit(player.claim_reward())
