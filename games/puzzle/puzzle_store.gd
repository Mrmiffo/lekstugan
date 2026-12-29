class_name PuzzleStore
## Remembers unfinished puzzles, which ones she has finished, and what she chose last.
## A picture is called "art:castle", "stencil:castle" or "drawing:2026-12-29T10-00-00-123".

static var save_path := "user://puzzle.cfg":
	set(value):
		save_path = value
		_file = null

static var _file: ConfigFile


static func pictures(source: String) -> Array[String]:
	var names: Array = []
	match source:
		"art":
			names = StencilData.ALL.map(func(stencil: Dictionary) -> String: return stencil["id"])
		"stencil":
			names = StencilStore.list()
		"drawing":
			names = DrawingStore.list()
	var all: Array[String] = []
	all.assign(names.map(func(name: String) -> String: return source + ":" + name))
	return all


static func load_picture(picture: String) -> Texture2D:
	var name := _name(picture)
	match picture.get_slice(":", 0):
		"art":
			return load("res://games/puzzle/art/%s.svg" % name)
		"stencil":
			return _texture(StencilStore.load_picture(name))
	return _texture(DrawingStore.load_picture(name))


static func load_small(picture: String) -> Texture2D:
	var name := _name(picture)
	match picture.get_slice(":", 0):
		"art":
			return load("res://games/puzzle/art/%s_small.svg" % name)
		"stencil":
			return _texture(StencilStore.load_small(name))
	return _texture(DrawingStore.load_thumb(name))


static func _name(picture: String) -> String:
	return picture.substr(picture.find(":") + 1)


static func _texture(image: Image) -> Texture2D:
	return ImageTexture.create_from_image(image) if image else null


static func chosen(what: String, otherwise: Variant) -> Variant:
	var value: Variant = _open().get_value("chosen", what, otherwise)
	return value if typeof(value) == typeof(otherwise) else otherwise


static func choose(what: String, value: Variant) -> void:
	_open().set_value("chosen", what, value)
	_save()


static func is_finished(picture: String, count: int) -> bool:
	return _open().get_value("finished", _key(picture, count), false) == true


static func finish(picture: String, count: int) -> void:
	_open().set_value("finished", _key(picture, count), true)
	forget(picture, count)


## An unfinished puzzle, or nothing.
static func unfinished(picture: String, count: int) -> Dictionary:
	var saved: Variant = _open().get_value("unfinished", _key(picture, count), {})
	return saved if saved is Dictionary else {}


static func keep(picture: String, count: int, state: Dictionary) -> void:
	_open().set_value("unfinished", _key(picture, count), state)
	_save()


static func forget(picture: String, count: int) -> void:
	if _open().has_section_key("unfinished", _key(picture, count)):
		_open().erase_section_key("unfinished", _key(picture, count))
	_save()


static func _key(picture: String, count: int) -> String:
	return ("%s_%d" % [picture, count]).validate_filename().replace("@", "_")


static func _open() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(save_path)
	return _file


static func _save() -> void:
	var error := _file.save(save_path)
	if error != OK:
		push_warning("Could not save the puzzles: " + error_string(error))
