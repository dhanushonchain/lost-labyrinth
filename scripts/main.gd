extends Node2D

func _ready() -> void:
	var player = $Room/Player
	var hud = $HUD
	player.health_changed.connect(hud.update_health)
	player.died.connect(hud.show_game_over)
	player.died.connect(SaveGame.clear)
	player.hurt.connect(Callable(player.get_node("Camera2D"), "kick"))
	$Room.hint_changed.connect(hud.show_hint)
	$Room.reward_found.connect(hud.show_reward)
	hud.update_health(player.hp(), player.max_hp())
	RiftFont.paint(hud)
	hud.show_hint("")
