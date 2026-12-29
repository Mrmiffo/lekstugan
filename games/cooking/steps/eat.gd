extends CookStep
## Tap to take bites. Options: food, or vessel and tool for things on a plate.

const MIDDLE := Vector2(960, 600)
const SIZES := {"cake": 1.15, "muffins": 1.15, "pizza": 1.15, "cookies": 0.85}
const SPOONFULS := 7
const PLATE := Color("fffdf8")

var _food: CookFood
## Holes in the food. What's under it isn't touched.
var _bites: Node2D
var _vessel: CookVessel
var _tool: Sprite2D
var _all := 0
var _lumps := 0
var _eaten := 0


func start() -> void:
	if options.has("food"):
		_food = CookFood.create(options["food"], dish)
		_food.position = MIDDLE
		_food.scale = Vector2.ONE * SIZES[options["food"]]
		# The food is put together by itself first, so that only the food gets holes.
		var whole := CanvasGroup.new()
		add_child(whole)
		whole.add_child(_food)
		_bites = Node2D.new()
		_bites.material = ShaderMaterial.new()
		_bites.material.shader = preload("res://games/cooking/cut_out.gdshader")
		_bites.draw.connect(func() -> void: _food.draw_bites(_bites))
		_food.add_child(_bites)
		_all = _food.leftovers().size()
	else:
		_vessel = add_vessel(options["vessel"], MIDDLE - Vector2(0, 40), 1.35)
		_vessel.view = 0.62
		_lumps = _vessel.contents.lumps.size()
		_tool = add_picture(options["tool"], Vector2(1640, 640), 460)
		_tool.offset = Vector2(0, _tool.texture.get_height() * (0.5 if options["tool"] == "fork" else -0.36))


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	if is_done or at.distance_to(MIDDLE) > 800.0:
		return
	if _food:
		_bite(at)
	else:
		_spoonful(at)


func hint() -> PackedVector2Array:
	if _food:
		return [_food.position + _food.leftovers()[0] * _food.scale]
	return [MIDDLE]


func _bite(at: Vector2) -> void:
	var where := (at - _food.position) / _food.scale
	var left := _food.leftovers()
	left.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_to(where) < b.distance_to(where))
	# Beside the food, or where it's eaten already: take the nearest piece.
	if left[0].distance_to(where) > _food.bite_size() * 0.8:
		where = left[0]
	dish.bites.append(where)
	Sounds.play("bite")
	show_bites()
	splash(_food.position + where * _food.scale, dish.dough.darkened(0.15), 12)
	if _food.leftovers().size() <= _all * 0.12:
		_food.hide()
		_yum()


func show_bites() -> void:
	_bites.queue_redraw()


func _spoonful(at: Vector2) -> void:
	_eaten += 1
	Sounds.play("bite" if options["tool"] == "fork" else "slurp")
	var contents := _vessel.contents
	_tool.position = (at - MIDDLE).limit_length(260.0) + MIDDLE
	var tween := create_tween()
	tween.tween_property(_tool, "position", Vector2(1640, 640), 0.35).set_delay(0.12)
	splash(at, contents.color, 8, 300)
	contents.level = 1.0 - 0.9 * _eaten / SPOONFULS
	contents.lumps.resize(roundi(_lumps * (1.0 - float(_eaten) / SPOONFULS)))
	if _eaten == SPOONFULS:
		contents.level = 0.0
		_yum()


func _yum() -> void:
	say("Mums!", MIDDLE, 200)
	for i in 6:
		splash(MIDDLE + Vector2((i - 2.5) * 240, 0), Color.from_hsv(i / 6.0, 0.6, 1.0), 14, 900)
	finish()


func _draw() -> void:
	if options.has("food"):
		CookArt.fill_oval(self, MIDDLE + Vector2(0, 14), 770, 436, Color(0, 0, 0, 0.12))
		CookArt.fill_oval(self, MIDDLE, 770, 430, Color("ffb9d2"), CookArt.LINE)
		for i in 44:
			CookArt.fill_oval(self, MIDDLE + Vector2.from_angle(TAU * i / 44.0) * Vector2(744, 412), 9, 8, Color.WHITE)
		CookArt.fill_oval(self, MIDDLE, 718, 392, PLATE)
