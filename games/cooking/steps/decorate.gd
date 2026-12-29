extends CookStep
## Put things on top, as many as she likes. Options: food, toppings.

const MIDDLE := Vector2(1060, 600)
const SIZES := {"cake": 1.2, "muffins": 1.12, "pizza": 1.2, "cookies": 0.8}
const HEIGHTS := {"sprinkles": 110.0, "cheese_bits": 150.0, "candle": 150.0, "salami": 115.0, "paprika_ring": 130.0}
const MOST := 60

var _food: CookFood
var _choices: CookChoices
var _check: Node2D


func start() -> void:
	_food = CookFood.create(options["food"], dish)
	_food.in_form = options["food"] == "cookies"
	_food.position = MIDDLE
	_food.scale = Vector2.ONE * SIZES[options["food"]]
	add_child(_food)
	_choices = CookChoices.new()
	var places: Array[Vector2] = []
	for i in options["toppings"].size():
		places.append(Vector2(130 + 215 * (i % 2), 330 + 230 * (i / 2)))
	_choices.setup(options["toppings"], places)
	add_child(_choices)
	_check = add_check()


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	if is_check_touched(_check, at):
		finish()
	elif not _choices.press(at):
		_put(at)


func drag(at: Vector2) -> void:
	_choices.drag(at)


func release(at: Vector2) -> void:
	if _choices.release(at):
		_put(at)


func hint() -> PackedVector2Array:
	var count := dish.toppings.size()
	if count < 5:
		var toppings: Array = options["toppings"]
		var regions := _food.regions()
		var region := regions[count % regions.size()]
		var on_food := Vector2(region.x, region.y) + Vector2.from_angle(count * 2.4) * Vector2(region.z, region.w) * 0.5
		return [_choices.place_of(toppings[count % toppings.size()]), _food.position + on_food * _food.scale]
	return [CHECK_AT]


func _put(where: Vector2) -> void:
	var at := (where - _food.position) / _food.scale
	if is_done or dish.toppings.size() >= MOST or not _food.is_on_top(at):
		return
	var art := _choices.picked
	var height: float = HEIGHTS.get(art, 92.0)
	dish.toppings.append({
		"art": art,
		# Candles stand up.
		"at": at - Vector2(0, height * 0.4) if art == "candle" else at,
		"size": height,
		"turn": 0.0 if art == "candle" else randf_range(-0.5, 0.5),
	})
	Sounds.play("sparkle" if art in ["sprinkles", "candle"] else "pop")
	_food.queue_redraw()
	splash(where, Color("ffe169"), 5, 260)
	if not _check.visible:
		_check.show()
		pop(_check, 1.0)
