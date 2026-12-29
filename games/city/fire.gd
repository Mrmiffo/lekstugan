extends CityGame
## Find the way through the city for the fire engine: draw it from the engine to the fire, or to the cat in the tree.
## When the route is there, the engine drives along it and helps. Wrong turns cost nothing: draw back, or go on from anywhere.

## How many squares the way should be, about. The longest there is would go through the whole city,
## with hardly any other streets to choose between.
const FAR: Dictionary[String, int] = {"small": 18, "middle": 28, "large": 38}
const DRIVE_SPEED := 5.0
## A long way goes faster, so that it never takes longer than this.
const DRIVE_TIME := 6.5

## The squares of the route, from the engine.
var route: Array[Vector2i] = []
## The last square before the target.
var goal := Vector2i.ZERO
var target_at := Vector2i.ZERO
## "fire" or "cat".
var target_kind := ""

var _start := Vector2i.ZERO
## Where on the route her finger is.
var _at := 0
var _target: Node2D
var _flames: Array[Sprite2D] = []
var _cat: Sprite2D
var _time := 0.0
var _is_driving := false
var _puts_out := false
var _kinds: Array[String] = []


func _ready() -> void:
	start_game("fire")


func route_color() -> Color:
	return Color("ff5d6e")


## The target is a good way off, and always at the end of a street.
func make_map() -> CityMap:
	var new_map := super()
	var ends := new_map.streets.keys().filter(func(at: Vector2i) -> bool: return new_map.neighbours(at).size() == 1)
	var least := 1000.0
	for one: Vector2i in ends:
		var far := new_map.distances(one)
		for other: Vector2i in ends:
			# A little chance, so that it isn't always the same kind.
			var miss := absi(far[other] - FAR[level]) + randf_range(0.0, 5.0)
			if other == one or miss >= least:
				continue
			if side_streets(new_map, new_map.way(one, other)) < 2:
				miss += 100.0
			if miss < least:
				least = miss
				_start = one
				target_at = other
	if least > 8.0:
		# Now and then there's no good way at all. Then it's another city.
		new_map.free()
		return make_map()
	goal = new_map.neighbours(target_at)[0]
	new_map.streets.erase(target_at)
	return new_map


## How many times she could go wrong.
static func side_streets(on: CityMap, way: Array[Vector2i]) -> int:
	var count := 0
	for at in way.slice(1, -1):
		count += on.neighbours(at).size() - 2
	return count


func keep_free() -> Array[Vector2i]:
	return [target_at]


func begin() -> void:
	_is_driving = false
	_puts_out = false
	_flames.clear()
	_cat = null
	if _kinds.is_empty():
		_kinds.assign(["fire", "cat"])
		_kinds.shuffle()
	target_kind = _kinds.pop_back()
	_target = Node2D.new()
	_target.position = map.center(target_at)
	_target.z_index = 4
	map.add_child(_target)
	# Easy to find in a large city.
	var glow := map.picture("puff", 1.5)
	glow.modulate = Color("ffe45c", 0.75)
	_target.add_child(glow)
	if target_kind == "fire":
		_target.add_child(map.picture(CityMap.HOUSES.pick_random(), 1.0))
		for spot: Array in [[-0.24, 0.02, 0.5], [0.24, -0.02, 0.5], [0.0, -0.32, 0.62]]:
			var flame := map.picture("flame", spot[2])
			flame.position = Vector2(spot[0], spot[1]) * map.cell
			_target.add_child(flame)
			_flames.append(flame)
	else:
		_target.add_child(map.picture("tree", 1.12))
		_cat = map.picture("cat", 0.56)
		_cat.position = Vector2(0, -0.2) * map.cell
		_target.add_child(_cat)
	var beat := _target.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	beat.tween_property(_target, "scale", Vector2.ONE * 1.1, 0.5)
	beat.tween_property(_target, "scale", Vector2.ONE, 0.5)
	_target.set_meta("beat", beat)
	car = CityRunner.new()
	map.add_child(car)
	car.setup(map, _start, "fire_engine", 1.08)
	car.add_lights(0.3)
	route = [_start]
	_at = 0
	_show()


func press(point: Vector2) -> void:
	# The end of the route comes first, then any other part of it.
	var best := -1
	var nearest := map.cell * 1.15
	for i in route.size():
		var far := map.center(route[i]).distance_to(point) - (map.cell * 0.5 if i == route.size() - 1 else 0.0)
		if far < nearest:
			nearest = far
			best = i
	if best == -1:
		_finger = -1
		return
	if route.size() == 1:
		Sounds.play("horn")
	_at = best


func drag(point: Vector2) -> void:
	for square in map.follow(route[_at], point):
		_go(square)
		if _is_driving:
			return


func _go(square: Vector2i) -> void:
	hide_hint()
	if _at + 1 < route.size() and route[_at + 1] == square:
		_at += 1
	else:
		route.resize(_at + 1)
		if _at > 0 and route[_at - 1] == square:
			route.pop_back()
			_at -= 1
		else:
			route.append(square)
			_at += 1
	Sounds.play("tick", 0.8 + 0.02 * mini(_at, 30))
	_show()
	if route[-1] == goal and _at == route.size() - 1:
		_drive()


func _show() -> void:
	var points := PackedVector2Array([car.position])
	for square in (car.rest() if _is_driving else route.slice(1)):
		points.append(map.center(square))
	show_route(points)


func _drive() -> void:
	_is_on = false
	_is_driving = true
	_finger = -1
	Sounds.play("right")
	car.ahead = route.slice(1)
	car.speed = maxf(DRIVE_SPEED, car.ahead.size() / DRIVE_TIME)


func _process(delta: float) -> void:
	if map == null or car == null:
		return
	_time += delta
	for i in _flames.size():
		_flames[i].rotation = sin(_time * 7.0 + i * 2.0) * 0.1
	if _puts_out:
		Sounds.hold("pour", 0.9)
	if _is_driving:
		car.blink()
		Sounds.hold("siren", 0.8)
		if not car.travel(delta):
			_is_driving = false
			show_route([])
			_help()
		else:
			_show()


func _help() -> void:
	var now := _round
	(_target.get_meta("beat") as Tween).kill()
	var glow := _target.get_child(0) as Sprite2D
	glow.create_tween().tween_property(glow, "modulate:a", 0.0, 0.4)
	_target.scale = Vector2.ONE
	var way := Vector2(target_at - goal)
	var turn := car.create_tween()
	turn.tween_property(car, "rotation", car.rotation + angle_difference(car.rotation, way.angle()), 0.2)
	await turn.finished
	if now != _round:
		return
	if target_kind == "fire":
		await _put_out(way)
	else:
		await _get_cat(way)
	if is_inside_tree() and now == _round:
		mission_done()


func _put_out(way: Vector2) -> void:
	var water := spray("drop", car.position + way * map.cell * 0.4, way, 0.75)
	_puts_out = true
	for flame in _flames:
		flame.create_tween().tween_property(flame, "scale", Vector2.ZERO, 1.6).set_delay(0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await pause(2.0):
		_puts_out = false
		return
	_puts_out = false
	water.emitting = false
	var steam := spray("puff", _target.position, Vector2.ZERO, 0.7)
	steam.one_shot = true
	steam.explosiveness = 0.9
	steam.lifetime = 0.9
	steam.amount = 12
	steam.modulate.a = 0.8
	steam.scale_amount_max = map.cell * 0.006
	Sounds.play("hiss")
	_flames.clear()
	await pause(0.7)


func _get_cat(way: Vector2) -> void:
	var ladder := map.picture("ladder", 1.0)
	ladder.position = car.position + way * map.cell * 0.1
	ladder.rotation = way.angle()
	ladder.offset.x = ladder.texture.get_width() / 2.0
	ladder.z_index = 7
	map.add_child(ladder)
	var full := ladder.scale
	ladder.scale.x = 0.05 * full.x
	var out := ladder.create_tween()
	out.tween_property(ladder, "scale:x", full.x, 0.7)
	Sounds.play("pop")
	if not await pause(0.8):
		return
	Sounds.play("meow")
	_cat.reparent(map)
	_cat.z_index = 9
	var down := _cat.create_tween().set_trans(Tween.TRANS_SINE)
	down.tween_property(_cat, "position", car.position, 1.0)
	down.parallel().tween_property(_cat, "scale", _cat.scale * 1.35, 1.0)
	if not await pause(1.1):
		return
	var hearts := spray("puff", car.position, Vector2.ZERO, 0.9)
	hearts.texture = load("res://games/drawing/stamps/heart.svg")
	hearts.one_shot = true
	hearts.explosiveness = 0.9
	hearts.lifetime = 0.9
	hearts.amount = 9
	hearts.scale_amount_min = map.cell * 0.0008
	hearts.scale_amount_max = map.cell * 0.0014
	Sounds.play("sparkle")
	await pause(0.7)
