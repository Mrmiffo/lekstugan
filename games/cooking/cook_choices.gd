class_name CookChoices
extends Node2D
## Things to pick from at the side: tap one and then the food, or drag it there.

const RADIUS := 95.0

var picked := ""
var tint := Color.WHITE

var _places: Dictionary[String, Vector2] = {}
var _carrying := false
var _finger := Vector2.ZERO


func setup(arts: Array, places: Array[Vector2]) -> void:
	for i in arts.size():
		_places[arts[i]] = places[i]
	picked = arts[0]


func place_of(art: String) -> Vector2:
	return _places[art]


func press(at: Vector2) -> bool:
	for art in _places:
		if at.distance_to(_places[art]) < RADIUS * 1.1:
			picked = art
			_carrying = true
			_finger = at
			queue_redraw()
			return true
	return false


func drag(at: Vector2) -> void:
	_finger = at
	queue_redraw()


## True if something was carried away from its place and let go.
func release(at: Vector2) -> bool:
	var carried := _carrying and at.distance_to(_places[picked]) > RADIUS * 1.3
	_carrying = false
	queue_redraw()
	return carried


func _draw() -> void:
	for art in _places:
		var is_picked := art == picked
		draw_circle(_places[art], RADIUS, CookArt.INK if is_picked else Color("c9a46f"))
		draw_circle(_places[art], RADIUS - (12 if is_picked else 5), Color("fff8ea"))
		CookArt.stamp(self, CookArt.texture(art), _places[art], 122, 0.0, tint)
	if _carrying and _finger.distance_to(_places[picked]) > 40.0:
		CookArt.stamp(self, CookArt.texture(picked), _finger, 150, 0.0, tint)
