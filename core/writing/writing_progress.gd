class_name WritingProgress
## Remembers which level she plays the writing games on, and what she has finished on each.

static var save_path := "user://writing.cfg":
	set(value):
		save_path = value
		_file = null

static var _file: ConfigFile


## With help or on her own?
static func is_guided(game: String) -> bool:
	return _open().get_value(game, "guided", true) == true


static func set_guided(game: String, guided: bool) -> void:
	_open().set_value(game, "guided", guided)
	_save()


static func is_finished(game: String, item: String, guided: bool) -> bool:
	return _open().get_value(game, _key(item, guided), false) == true


static func finish(game: String, item: String, guided: bool) -> void:
	_open().set_value(game, _key(item, guided), true)
	_save()


static func _key(item: String, guided: bool) -> String:
	# Keys in the file can't hold å, ä and ö.
	return ("guided_" if guided else "alone_") + item.to_utf8_buffer().hex_encode()


static func _open() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(save_path)
	return _file


static func _save() -> void:
	var error := _file.save(save_path)
	if error != OK:
		push_warning("Could not save the writing progress: " + error_string(error))
