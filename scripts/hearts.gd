extends Control

const HEARTS := preload("res://assets/sprites/hearts.png")

var current := 6
var maximum := 6


func set_health(now: int, total: int) -> void:
	current = now
	maximum = total
	queue_redraw()


func _draw() -> void:
	for index in maximum:
		var filled := index < current
		var source := Rect2(0 if filled else 16, 0, 16, 16)
		var slot := Rect2(index * 18, 0, 16, 16)
		draw_texture_rect_region(HEARTS, Rect2(slot.position + Vector2(1, 1), slot.size), source, Color(0, 0, 0, 0.7))
		draw_texture_rect_region(HEARTS, slot, source)
