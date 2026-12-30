extends CityDrive
## Somebody has hurt themselves. Drive the ambulance there, help them with what's in the bag, and take them to
## the hospital. The car drives after her finger. There's no hurry, and nothing can go wrong.

## How far it is at least, in squares, first to the person and then to the hospital.
const FAR: Dictionary[String, int] = {"small": 6, "middle": 9, "large": 12}
## How many things each person needs help with.
const SORES: Dictionary[String, int] = {"small": 1, "middle": 2, "large": 3}
const PEOPLE := 4

## Both stand beside a street, where there could have been a house.
var person_at := Vector2i.ZERO
var hospital_at := Vector2i.ZERO
## Where to go now: one of them.
var target_at := Vector2i.ZERO
## What this person needs help with.
var sores: Array[String] = []
var care: CareView

var _start := Vector2i.ZERO
var _who := 1
var _person: Sprite2D
var _hospital: Node2D
var _people: Array[int] = []
var _sores_left: Array[String] = []


func _ready() -> void:
	start_game("ambulance")


func route_color() -> Color:
	return Color("2fae8f")


func make_map() -> CityMap:
	var new_map := super()
	_start = Vector2i(randi() % LEVELS[level].x, randi() % LEVELS[level].y) * 2
	var places: Array[Vector2i] = []
	for y in new_map.squares.y:
		for x in new_map.squares.x:
			var at := Vector2i(x, y)
			if not new_map.streets.has(at) and not new_map.neighbours(at).is_empty():
				places.append(at)
	person_at = _far_from(new_map, [_start], places)
	places.erase(person_at)
	# The car can stop on any side of the person.
	hospital_at = _far_from(new_map, new_map.neighbours(person_at), places)
	return new_map


## Any place that is far enough away from all of these, or else the one that is furthest.
func _far_from(on: CityMap, from: Array[Vector2i], places: Array[Vector2i]) -> Vector2i:
	var far := on.distances(from[0])
	for other in from.slice(1):
		var steps := on.distances(other)
		for at: Vector2i in steps:
			far[at] = mini(far[at], steps[at])
	places.shuffle()
	var best := places[0]
	var most := -1
	for at in places:
		var steps: int = on.neighbours(at).map(func(beside: Vector2i) -> int: return far[beside]).min()
		if steps >= FAR[level]:
			return at
		if steps > most:
			most = steps
			best = at
	return best


func keep_free() -> Array[Vector2i]:
	return [person_at, hospital_at]


func begin() -> void:
	care = null
	if _people.is_empty():
		_people.assign(range(1, PEOPLE + 1))
		_people.shuffle()
	_who = _people.pop_back()
	sores.clear()
	while sores.size() < SORES[level]:
		if _sores_left.is_empty():
			_sores_left.assign(CareView.SORES.keys().filter(func(sore: String) -> bool: return not sore in sores))
			_sores_left.shuffle()
		sores.append(_sores_left.pop_back())

	_hospital = Node2D.new()
	_hospital.position = map.center(hospital_at)
	_hospital.add_child(map.picture("hospital", 1.0))
	map.add_child(_hospital)
	_person = map.picture("person_%d_sad" % _who, 0.68)
	_person.position = map.center(person_at)
	_person.z_index = 4
	map.add_child(_person)
	add_car(_start, "ambulance", 1.02, 0.36)
	_aim_for(person_at, _person)


## Makes it easy to see where to go.
func _aim_for(at: Vector2i, thing: Node2D) -> void:
	target_at = at
	thing.z_index = 4
	var glow := map.picture("puff", 1.6)
	glow.name = "Glow"
	glow.position = map.center(at)
	glow.modulate = Color("ffe45c", 0.8)
	glow.z_index = 3
	map.add_child(glow)
	var beat := glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	beat.tween_property(glow, "scale", glow.scale * 1.25, 0.5)
	beat.tween_property(glow, "scale", glow.scale, 0.5)
	thing.set_meta("glow", glow)
	var full := thing.scale
	var hop := thing.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	hop.tween_property(thing, "scale", full * 1.12, 0.5)
	hop.tween_property(thing, "scale", full, 0.5)
	thing.set_meta("hop", hop)


func _stop_aiming(thing: Node2D) -> void:
	(thing.get_meta("hop") as Tween).kill()
	(thing.get_meta("glow") as Node2D).queue_free()


func press(point: Vector2) -> void:
	if not _to_target(point):
		super(point)


func drag(point: Vector2) -> void:
	if not _to_target(point):
		super(point)


## The person and the hospital aren't on a street, but her finger goes all the way to them.
func _to_target(point: Vector2) -> bool:
	if map.square_at(point) != target_at:
		return false
	var beside := map.neighbours(target_at)
	if not car.rest()[-1] in beside:
		var far := map.distances(car.to)
		beside.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] < far[b])
		_head_for(beside[0])
	return true


func _process(delta: float) -> void:
	if map == null or car == null or not _is_on:
		return
	if drive(delta):
		Sounds.hold("siren", 0.55)
	if car.position.distance_to(map.center(target_at)) < map.cell * 1.06:
		_arrive()


func _arrive() -> void:
	_is_on = false
	_finger = -1
	car.ahead.clear()
	show_route([])
	Sounds.play("right")
	if target_at == person_at:
		_stop_aiming(_person)
		if await pause(0.5):
			_show_care()
	else:
		_stop_aiming(_hospital)
		_get_out()


func _show_care() -> void:
	care = CareView.create(_who, sores)
	care.name = "Care"
	board.add_child(care)
	map.hide()
	care.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	care.finished.connect(_get_in)


## All better. Now a ride in the ambulance.
func _get_in() -> void:
	care.queue_free()
	care = null
	map.show()
	_person.texture = load(CityMap.ART % ("person_%d_happy" % _who))
	_person.z_index = 9
	if not await pause(0.35):
		return
	Sounds.play("pop")
	var small := _person.scale
	var hop := _person.create_tween().set_trans(Tween.TRANS_SINE)
	hop.tween_property(_person, "position", car.position, 0.45)
	hop.parallel().tween_property(_person, "scale", small * 0.3, 0.45)
	if not await pause(0.5):
		return
	Sounds.play("door")
	_person.hide()
	_person.set_meta("full", small)
	_aim_for(hospital_at, _hospital)
	_hint = _ring(car.position)
	_is_on = true


func _get_out() -> void:
	Sounds.play("door")
	_person.position = car.position
	_person.show()
	var hop := _person.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hop.tween_property(_person, "position", map.center(hospital_at) + Vector2(0, map.cell * 0.12), 0.5)
	hop.parallel().tween_property(_person, "scale", _person.get_meta("full"), 0.5)
	if not await pause(0.55):
		return
	var hearts := spray("puff", _person.position, Vector2.ZERO, 1.1)
	hearts.texture = load("res://games/drawing/stamps/heart.svg")
	hearts.one_shot = true
	hearts.explosiveness = 0.9
	hearts.lifetime = 0.9
	hearts.amount = 10
	hearts.scale_amount_min = map.cell * 0.0008
	hearts.scale_amount_max = map.cell * 0.0014
	Sounds.play("sparkle")
	if await pause(0.9):
		mission_done()
