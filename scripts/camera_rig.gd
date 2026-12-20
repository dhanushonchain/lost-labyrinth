extends Camera2D

var _shake := 0.0


func _ready() -> void:
	make_current()


func kick() -> void:
	_shake = 0.14


func _process(delta: float) -> void:
	if _shake <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	_shake -= delta
	offset = Vector2(randi_range(-2, 2), randi_range(-2, 2))
