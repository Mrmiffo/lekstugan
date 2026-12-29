extends Node
## Autoload. What the grown-ups have chosen in settings/, kept between sessions.

## All words in capital letters. She is learning those first.
var capitals := false:
	set(value):
		capitals = value
		_save()
var save_path := "user://settings.cfg"


func _ready() -> void:
	_load()


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("text", "capitals", capitals)
	var error := file.save(save_path)
	if error != OK:
		push_warning("Could not save the settings: " + error_string(error))


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) == OK:
		capitals = file.get_value("text", "capitals", false) == true
