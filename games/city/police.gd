extends CityGame
## Catch the thief, or the one who drives too fast. The police car drives after her finger, along the way she draws,
## always at the same speed. They keep moving around the city, but never as fast as the police. There's no hurry.

## So that the car is as fast on the screen in every city.
const CAR_SPEED := 540.0
## How fast they are compared to the police, and how often they look out for the police at a crossing.
const RUNNERS: Dictionary[String, Array] = {
	"small": [0.36, 0.52, 0.0],
	"middle": [0.44, 0.6, 0.35],
	"large": [0.5, 0.66, 0.55],
}
const EXTRA: Dictionary[String, float] = {"small": 0.3, "middle": 0.25, "large": 0.22}
const CATCH := 0.72

var runner: CityRunner
## "robber" or "racer".
var target_kind := ""

var _kinds: Array[String] = []
var _wait := 0.0


func _ready() -> void:
	start_game("police")


func route_color() -> Color:
	return Color("3f8cff")


func make_map() -> CityMap:
	return CityMap.create(LEVELS[level], true, EXTRA[level])


func begin() -> void:
	if _kinds.is_empty():
		_kinds.assign(["robber", "racer"])
		_kinds.shuffle()
	target_kind = _kinds.pop_back()
	var start_at := Vector2i(randi() % LEVELS[level].x, randi() % LEVELS[level].y) * 2
	car = CityRunner.new()
	map.add_child(car)
	car.setup(map, start_at, "police_car", 0.95)
	car.add_lights(0.02)
	car.speed = CAR_SPEED / map.cell

	var far := map.distances(start_at)
	var places: Array = far.keys()
	places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] > far[b])
	runner = CityRunner.new()
	runner.z_index = 6
	map.add_child(runner)
	runner.setup(map, places[randi() % 6], target_kind, 0.95, target_kind == "racer")
	runner.speed = car.speed * RUNNERS[level][1 if target_kind == "racer" else 0]
	runner.chooses = _run_where
	_wait = 1.0


## Any street but the one it came from. Sometimes it looks where the police is first.
func _run_where() -> Vector2i:
	var ways := map.neighbours(runner.from)
	if ways.size() > 1:
		ways.erase(runner.chosen_from)
	var best: Vector2i = ways.pick_random()
	if randf() < RUNNERS[level][2]:
		for way in ways:
			if map.center(way).distance_to(car.position) > map.center(best).distance_to(car.position):
				best = way
	return best


func press(point: Vector2) -> void:
	if car.ahead.is_empty() and point.distance_to(car.position) < map.cell * 0.7:
		Sounds.play("horn")
		return
	_head_for(map.street_near(point, 1.6))


func drag(point: Vector2) -> void:
	var on_way := map.follow(car.rest()[-1], point)
	if not on_way.is_empty():
		for square in on_way:
			_go_on(square)
		return
	# Somewhere else altogether: the shortest way there.
	var here := map.square_at(point)
	if map.streets.has(here) and here != car.rest()[-1]:
		_head_for(here)


## One more square on the way she draws. Where it crosses itself, the loop is left out.
func _go_on(square: Vector2i) -> void:
	hide_hint()
	if car.from != car.to and square == car.from:
		car.go_to(square)
		return
	var at := car.rest().find(square)
	if at >= 0:
		car.ahead.resize(at)
	else:
		car.ahead.append(square)


func _head_for(square: Vector2i) -> void:
	if map.streets.has(square):
		hide_hint()
		car.go_to(square)


func _process(delta: float) -> void:
	if map == null or car == null or not _is_on:
		return
	var is_moving := car.travel(delta)
	var points := PackedVector2Array()
	if is_moving:
		car.blink()
		points.append(car.position)
		for square in car.rest():
			points.append(map.center(square))
	show_route(points)
	_wait -= delta
	if _wait < 0.0:
		runner.travel(delta)
	var far := car.position.distance_to(runner.position) / map.cell
	if is_moving:
		# Louder the closer they are.
		Sounds.hold("siren", clampf(1.0 - far / 9.0, 0.25, 0.8))
	if far < CATCH:
		_catch()


func _catch() -> void:
	_is_on = false
	_finger = -1
	show_route([])
	Sounds.play("right")
	runner.sprite.position = Vector2.ZERO
	runner.sprite.rotation = 0.0
	# Beside each other.
	var aside := runner.position - car.position
	aside = (Vector2.RIGHT if aside.length() < 1.0 else aside.normalized()) * map.cell * 0.95
	var inside := Rect2(Vector2.ZERO, Vector2(map.squares) * map.cell).grow(-map.cell * 0.4)
	if not inside.has_point(car.position + aside):
		# At the edge of the city: on the other side, or above or below.
		for other: Vector2 in [-aside, aside.orthogonal(), -aside.orthogonal()]:
			if inside.has_point(car.position + other):
				aside = other
				break
	runner.create_tween().tween_property(runner, "position", car.position + aside, 0.15)
	if target_kind == "robber":
		runner.sprite.texture = load(CityMap.ART % "robber_caught")
		runner.sprite.flip_h = false
		var sack := map.picture("sack", 1.0)
		sack.position = car.position
		sack.z_index = 9
		map.add_child(sack)
		sack.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
				.tween_property(sack, "position", (car.position - aside * 0.8).clamp(inside.position, inside.end), 0.4)
	else:
		var shake := runner.create_tween().set_loops(4)
		shake.tween_property(runner.sprite, "rotation", 0.12, 0.07)
		shake.tween_property(runner.sprite, "rotation", -0.12, 0.07)
	var stars := spray("puff", runner.position, Vector2.ZERO, 1.2)
	stars.texture = load("res://games/drawing/stamps/star.svg")
	stars.one_shot = true
	stars.explosiveness = 0.95
	stars.lifetime = 0.8
	stars.amount = 12
	stars.scale_amount_min = map.cell * 0.0008
	stars.scale_amount_max = map.cell * 0.0015
	if await pause(0.9):
		mission_done()
