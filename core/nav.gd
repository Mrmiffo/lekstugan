extends Node
## Autoload. Switches between the menu and the games, and handles Android's back button.

const MENU := "res://menu/menu.tscn"


func open(scene_path: String) -> void:
	# Deferred: the back button arrives while the scene tree is locked.
	get_tree().change_scene_to_file.call_deferred(scene_path)


func home() -> void:
	open(MENU)


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	# A scene can define go_back() to save or close a popup first.
	if scene.has_method("go_back"):
		scene.call("go_back")
	else:
		home()
