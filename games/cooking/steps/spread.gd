extends CookStep
## Spread frosting or sauce all over. Options: food, colors to choose from.

const MIDDLE := Vector2(1000, 600)
const SIZES := {"cake": 1.2, "muffins": 1.2, "pizza": 1.2}

var _food: CookFood
var _spoon: Sprite2D
var _last := Vector2.ZERO
var _spreading := false


func start() -> void:
	_food = CookFood.create(options["food"], dish)
	_food.position = MIDDLE
	_food.scale = Vector2.ONE * SIZES[options["food"]]
	add_child(_food)
	_spoon = add_picture("spoon", Vector2(1680, 760), 430)
	_spoon.offset = Vector2(0, -_spoon.texture.get_height() * 0.36)
	dish.spots.clear()
	dish.frosted = false
	dish.frosting = options["colors"][0]


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	for i in options["colors"].size():
		if at.distance_to(_pot(i)) < 110.0 and options["colors"].size() > 1:
			dish.frosting = options["colors"][i]
			_food.queue_redraw()
			queue_redraw()
			return
	_spreading = true
	_last = at
	_spread(at)


func drag(at: Vector2) -> void:
	if not _spreading:
		return
	var steps := ceili(at.distance_to(_last) / 40.0)
	for i in steps:
		_spread(_last.lerp(at, (i + 1.0) / steps))
	_last = at


func release(_at: Vector2) -> void:
	_spreading = false


func hint() -> PackedVector2Array:
	var path := PackedVector2Array()
	for place in _food.bare_places():
		path.append(_food.position + place * _food.scale)
	if path.size() == 1:
		path.append(path[0] + Vector2(5, 0))
	return path


func _spread(at: Vector2) -> void:
	if is_done:
		return
	_spoon.position = at
	Sounds.hold("stir", 0.7)
	if not _food.spread((at - _food.position) / _food.scale):
		return
	if _food.bare_places().size() <= _food.regions().size():
		dish.frosted = true
		dish.spots.clear()
		_food.queue_redraw()
		splash(MIDDLE, dish.frosting, 24, 600)
		finish()


func _pot(i: int) -> Vector2:
	return Vector2(200, 270 + i * 215)


func _draw() -> void:
	var colors: Array = options["colors"]
	for i in colors.size():
		var ring := CookArt.INK if colors[i] == dish.frosting else Color("c9a46f")
		draw_circle(_pot(i), 100, ring)
		draw_circle(_pot(i), 88, Color("fff8ea"))
		draw_circle(_pot(i), 70, colors[i].darkened(0.12))
		draw_circle(_pot(i) - Vector2(8, 10), 54, colors[i])
