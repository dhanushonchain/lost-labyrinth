extends Node

const PATH := "user://gate_hall.save"


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func clear() -> void:
	if has_save():
		DirAccess.open("user://").remove("gate_hall.save")


func write_data(data: Dictionary) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))


func read_data() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed
