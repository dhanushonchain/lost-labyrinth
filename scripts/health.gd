extends Node

signal changed(current: int, maximum: int)
signal depleted

@export var max_health := 5
var current := 0


func setup() -> void:
	current = max_health
	changed.emit(current, max_health)


func apply_damage(amount: int) -> bool:
	if current <= 0 or amount <= 0:
		return false
	current = maxi(current - amount, 0)
	changed.emit(current, max_health)
	if current == 0:
		depleted.emit()
		return true
	return false


func heal(amount: int) -> int:
	var before := current
	current = mini(current + amount, max_health)
	if current != before:
		changed.emit(current, max_health)
	return current - before
