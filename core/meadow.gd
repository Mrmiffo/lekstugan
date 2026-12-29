extends CanvasLayer
## Autoload. The sky, grass, flowers and butterflies behind every screen.
## It lives outside the scenes, so new games get it without doing anything.
## MeadowTouch lets her play with it: move things around and blow wind.

const Kind := MeadowThing.Kind

const FLOWERS: Array[Texture2D] = [
	preload("res://core/meadow/flower_1.svg"), preload("res://core/meadow/flower_2.svg"),
	preload("res://core/meadow/flower_3.svg"), preload("res://core/meadow/flower_4.svg"),
]
const BUTTERFLIES: Array[Texture2D] = [
	preload("res://core/meadow/butterfly_1.svg"), preload("res://core/meadow/butterfly_2.svg"),
	preload("res://core/meadow/butterfly_3.svg"),
]
const GRASS := preload("res://core/meadow/grass.svg")
const CLOUD := preload("res://core/meadow/cloud.svg")
const SUN := preload("res://core/meadow/sun.svg")

const SKY_TOP := Color("7cc8f5")
const SKY_BOTTOM := Color("dff4ff")
const HILL_FAR := Color("c9ecab")
const HILL_BACK := Color("a5d977")
const HILL_FRONT := Color("7cc35a")

## Plants far away on the back hill are this much smaller.
const FAR_SCALE := 0.55
## Clouds disappear this far outside the screen before they come back on the other side.
const CLOUD_MARGIN := 300.0
## The sun and clouds stay above this part of the screen, or the hills would hide them.
const SKY_LIMIT := 0.52
const HELD_Z := 10
const MOST_MOVES := 200

const GUST_LIFE := 1.1
const MAX_GUSTS := 14


## A puff of wind travelling over the meadow.
class Gust:
	var at: Vector2
	var velocity: Vector2
	var strength: float
	var age := 0.0

	func power() -> float:
		return strength * (1.0 - age / GUST_LIFE)


signal changed

var things: Array[MeadowThing] = []
## Where her arrangement is kept between sessions.
var save_path := "user://meadow.cfg"
## True when something isn't where it was from the beginning.
var is_rearranged := false

## What she has moved, latest last: which thing, and where it was before as a share of the screen.
var _moves: Array[Vector3] = []
var _first_places: Array[Vector2] = []
var _moving_back: Tween

var _size := Vector2.ZERO
var _time := 0.0
var _content: Node2D
var _back_plants: Node2D
var _front_plants: Node2D
var _wind: Node2D
var _gusts: Array[Gust] = []


func _ready() -> void:
	layer = -10
	get_viewport().size_changed.connect(_build)
	_build()


func _process(delta: float) -> void:
	# After a pause or a hiccup, carry on calmly instead of jumping.
	delta = minf(delta, 0.04)
	_time += delta
	for gust in _gusts:
		gust.age += delta
		gust.at += gust.velocity * delta
	_gusts = _gusts.filter(func(gust: Gust) -> bool: return gust.age < GUST_LIFE)
	_wind.queue_redraw()

	for thing in things:
		thing.grow = lerpf(thing.grow, 1.25 if thing.held else 1.0, 1.0 - exp(-12.0 * delta))
		match thing.kind:
			Kind.SUN: _move_sun(thing, delta)
			Kind.CLOUD: _move_cloud(thing, delta)
			Kind.PLANT: _move_plant(thing, delta)
			Kind.BUTTERFLY: _move_butterfly(thing, delta)
		if thing.face:
			# Wheee!
			var flying := thing.held or thing.blown_speed.length() > 120.0
			thing.face.mood = Face.Mood.OPEN if flying else Face.Mood.SMILE


## The thing under a finger, nearest layer first.
func thing_at(point: Vector2) -> MeadowThing:
	var best: MeadowThing = null
	for thing in things:
		if thing.held or not thing.is_touched(point):
			continue
		if best == null or _is_in_front(thing, best, point):
			best = thing
	return best


func pick_up(thing: MeadowThing) -> void:
	_finish_moving_back()
	_moves.append(Vector3(thing.at.x / _size.x, thing.at.y / _size.y, things.find(thing)))
	if _moves.size() > MOST_MOVES:
		_moves.pop_front()
	thing.held = true
	thing.falling = false
	thing.blown = Vector2.ZERO
	thing.blown_speed = Vector2.ZERO
	thing.at = thing.node.position
	thing.node.z_index = HELD_Z


func move(thing: MeadowThing, to: Vector2) -> void:
	if not things.has(thing):
		return  # The meadow was rebuilt for a new screen size meanwhile.
	to = to.clamp(Vector2.ZERO, _size + Vector2(0, 200))
	if thing.kind == Kind.PLANT:
		# The flower head trails behind the hand.
		thing.bend_speed -= clampf((to.x - thing.at.x) * 0.02, -1.0, 1.0)
	thing.at = to


func drop(thing: MeadowThing) -> void:
	if not things.has(thing):
		return
	_settle(thing)
	_save()


## Moves the last thing she moved back to where it was.
func undo() -> void:
	_finish_moving_back()
	if not is_rearranged or things.any(func(thing: MeadowThing) -> bool: return thing.held):
		return
	if _moves.is_empty():
		# From before the moves were remembered.
		var lost := _furthest_from_home()
		if lost == -1:
			reset()
			return
		_moves.append(Vector3(_first_places[lost].x, _first_places[lost].y, lost))
	var move_back: Vector3 = _moves.pop_back()
	var thing := things[int(move_back.z)]
	var from := thing.at
	var to := Vector2(move_back.x, move_back.y) * _size
	thing.falling = false
	thing.blown = Vector2.ZERO
	thing.blown_speed = Vector2.ZERO
	thing.node.z_index = HELD_Z
	_moving_back = create_tween()
	_moving_back.tween_method(func(share: float) -> void: thing.at = from.lerp(to, share), 0.0, 1.0, 0.4) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_moving_back.tween_callback(func() -> void:
		thing.node.z_index = 0
		if thing.kind == Kind.PLANT:
			_settle(thing)
		if _moves.is_empty() and _furthest_from_home() == -1:
			_forget()
			changed.emit()
		else:
			_save())


func _finish_moving_back() -> void:
	if _moving_back and _moving_back.is_running():
		_moving_back.custom_step(1.0)


## Clouds don't have a home: they drift.
func _furthest_from_home() -> int:
	var found := -1
	var furthest := 0.02
	for i in things.size():
		var away := (things[i].at / _size).distance_to(_first_places[i])
		if things[i].kind != Kind.CLOUD and away > furthest:
			furthest = away
			found = i
	return found


func _forget() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_moves.clear()
	is_rearranged = false


## Puts everything back where it was from the beginning.
func reset() -> void:
	_finish_moving_back()
	_forget()
	things.clear()
	_size = Vector2.ZERO
	_build()
	changed.emit()


func _save() -> void:
	var places: Array[Vector2] = []
	for thing in things:
		places.append(thing.at / _size)
	var file := ConfigFile.new()
	file.set_value("meadow", "places", places)
	file.set_value("meadow", "moves", _moves)
	# Written beside the old one first, so a crash can't leave half a file.
	var error := file.save(save_path + ".new")
	if error == OK:
		error = DirAccess.rename_absolute(save_path + ".new", save_path)
	if error != OK:
		push_error("Could not save the meadow: %s" % error_string(error))
	is_rearranged = true
	changed.emit()


func _load() -> Array[Vector2]:
	var places: Array[Vector2] = []
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return places
	for place: Variant in file.get_value("meadow", "places", []):
		if place is Vector2 and place.is_finite():
			places.append(place)
	_moves.clear()
	for move_of: Variant in file.get_value("meadow", "moves", []):
		if move_of is Vector3 and move_of.is_finite() and move_of.z >= 0 and move_of.z < places.size():
			_moves.append(move_of)
	is_rearranged = true
	return places


func _settle(thing: MeadowThing) -> void:
	thing.held = false
	match thing.kind:
		Kind.PLANT:
			thing.at.x = clampf(thing.at.x, 40.0, _size.x - 40.0)
			thing.at.y = minf(thing.at.y, _size.y)
			thing.fall_speed = 0.0
			thing.falling = thing.at.y < _back_hill(thing.at.x)
			if not thing.falling:
				_plant(thing)
		Kind.BUTTERFLY:
			# Fly on from right here.
			thing.at -= _flight(thing)
			thing.node.z_index = 0
		_:
			thing.node.z_index = 0


## Sends a puff of wind from a point. Velocity is how fast the finger moved, per second.
func blow(from: Vector2, velocity: Vector2) -> void:
	var gust := Gust.new()
	gust.at = from
	gust.strength = clampf(velocity.length() / 1800.0, 0.25, 1.0)
	gust.velocity = velocity.normalized() * clampf(velocity.length(), 900.0, 2200.0)
	_gusts.append(gust)
	if _gusts.size() > MAX_GUSTS:
		_gusts.pop_front()
	var sideways := velocity.normalized().x * gust.strength
	for thing in things:
		if thing.kind == Kind.CLOUD:
			var near := 1.0 - 0.6 * absf(thing.at.y - from.y) / _size.y
			thing.blown_speed.x = clampf(thing.blown_speed.x + sideways * near * 110.0, -900.0, 900.0)


func _move_sun(thing: MeadowThing, delta: float) -> void:
	thing.node.rotation = _time * 0.05
	_stay_in_sky(thing, delta)
	thing.node.position = thing.at
	thing.node.scale = Vector2.ONE * thing.size * thing.grow


func _move_cloud(thing: MeadowThing, delta: float) -> void:
	if not thing.held:
		thing.at.x += (thing.speed + thing.blown_speed.x) * delta
		thing.at.x = fposmod(thing.at.x + CLOUD_MARGIN, _size.x + CLOUD_MARGIN * 2.0) - CLOUD_MARGIN
		thing.blown_speed.x *= exp(-0.9 * delta)
	_stay_in_sky(thing, delta)
	thing.node.position = thing.at
	thing.node.scale = Vector2.ONE * thing.size * thing.grow


func _stay_in_sky(thing: MeadowThing, delta: float) -> void:
	var lowest := _size.y * SKY_LIMIT
	if not thing.held and thing.at.y > lowest:
		thing.at.y = lerpf(thing.at.y, lowest, 1.0 - exp(-5.0 * delta))


func _move_plant(thing: MeadowThing, delta: float) -> void:
	if thing.falling:
		thing.fall_speed += 2600.0 * delta
		thing.at.y += thing.fall_speed * delta
		var ground := _back_hill(thing.at.x) + 8.0
		if thing.at.y >= ground:
			thing.at.y = ground
			thing.falling = false
			thing.bend_speed += 3.0
			Sounds.play("drop")
			_plant(thing)

	var push := 0.0
	if not thing.held:
		for gust in _gusts:
			var near := 1.0 - absf(gust.at.x - thing.at.x) / 280.0
			if near > 0.0:
				var level := 1.0 - 0.6 * minf(absf(gust.at.y - thing.at.y) / _size.y, 1.0)
				push += gust.velocity.normalized().x * gust.power() * near * level * 60.0
	push = clampf(push, -30.0, 30.0)
	# A springy stem: leans with the wind, swings back and settles.
	thing.bend_speed += (push - thing.bend * 60.0 - thing.bend_speed * 3.0) * delta
	thing.bend = clampf(thing.bend + thing.bend_speed * delta, -1.0, 1.0)

	# Neighbours sway one after the other, like wind passing over the meadow.
	var sway := sin(_time * thing.speed - thing.at.x * 0.004) * thing.amount
	thing.node.position = thing.at
	thing.node.rotation = sway + thing.bend
	thing.node.scale = Vector2.ONE * thing.size * _distance_scale(thing.at) * thing.grow


func _move_butterfly(thing: MeadowThing, delta: float) -> void:
	var to := thing.at
	if not thing.held:
		for gust in _gusts:
			var near := 1.0 - gust.at.distance_to(thing.node.position) / 380.0
			if near > 0.0:
				thing.blown_speed += gust.velocity.normalized() * gust.power() * near * 3500.0 * delta
		thing.blown_speed += (-thing.blown * 3.0 - thing.blown_speed * 2.0) * delta
		thing.blown += thing.blown_speed * delta
		# Let go near an edge: come back so the whole round trip can be seen.
		var inside := thing.at.clamp(_size * Vector2(0.1, 0.2), _size * Vector2(0.9, 0.8))
		thing.at = thing.at.lerp(inside, 1.0 - exp(-0.8 * delta))
		to = thing.at + _flight(thing) + thing.blown
	var drift := to.x - thing.node.position.x
	thing.node.position = to
	thing.node.rotation = lerpf(thing.node.rotation, clampf(drift * 0.12, -0.45, 0.45), 0.05)
	var flap := 0.35 + 0.65 * absf(sin(_time * (14.0 if thing.held else 7.0) + thing.phase))
	thing.node.scale = Vector2(flap, 1.0) * thing.size * thing.grow


## Where on its round trip a butterfly is right now.
func _flight(thing: MeadowThing) -> Vector2:
	var t := _time * thing.speed + thing.phase
	return Vector2(sin(t) * 210.0 + sin(t * 2.3) * 70.0, cos(t * 1.4) * 110.0 + sin(t * 5.0) * 22.0)


## Puts a plant on the hill it was dropped on.
func _plant(thing: MeadowThing) -> void:
	var hill := _front_plants if thing.at.y >= _front_hill(thing.at.x) else _back_plants
	if thing.node.get_parent() != hill:
		thing.node.reparent(hill)
	thing.node.z_index = 0


func _distance_scale(at: Vector2) -> float:
	var closeness := inverse_lerp(_back_hill(at.x), _front_hill(at.x), at.y)
	return lerpf(FAR_SCALE, 1.0, clampf(closeness, 0.0, 1.0))


func _is_in_front(a: MeadowThing, b: MeadowThing, point: Vector2) -> bool:
	if a.kind != b.kind:
		return a.kind > b.kind
	if a.kind == Kind.PLANT:
		# They stand close together: take the one she aimed at.
		return absf(a.at.x - point.x) < absf(b.at.x - point.x)
	return a.node.position.distance_to(point) < b.node.position.distance_to(point)


func _draw_wind() -> void:
	for gust in _gusts:
		var along := gust.velocity.normalized()
		var across := along.orthogonal()
		var points := PackedVector2Array()
		for i in 17:
			var back := i * 17.0
			points.append(gust.at - along * back + across * sin(back * 0.025 + gust.age * 5.0) * 16.0)
		_wind.draw_polyline(points, Color(1, 1, 1, 0.75 * gust.power()), 7.0, true)


func _build() -> void:
	var size := get_viewport().get_visible_rect().size
	if size == _size:
		return
	_finish_moving_back()
	# Keep what she has moved: the same things are made in the same order every time.
	var kept: Array[Vector2] = []
	if things.is_empty():
		kept = _load()
	for thing in things:
		kept.append(thing.at / _size)
	_size = size
	if _content:
		_content.queue_free()
	things.clear()
	_gusts.clear()
	_content = Node2D.new()
	add_child(_content)

	# Same seed every time: the meadow starts out the same.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5

	_add_sky()
	var sun := _add_thing(Kind.SUN, SUN, Vector2(_size.x * 0.87, _size.y * 0.17), _content)
	sun.size = 0.85
	_add_face(sun, Vector2(0, -6), 3.0)
	sun.face.upright = true
	for i in 4:
		var at := Vector2((i + rng.randf() * 0.5) * _size.x / 3.5, _size.y * rng.randf_range(0.08, 0.36))
		if i == 3:
			at.y = _size.y * 0.4  # Below the sun, so that we see it smile.
		var cloud := _add_thing(Kind.CLOUD, CLOUD, at, _content)
		cloud.size = rng.randf_range(0.55, 1.0)
		cloud.speed = rng.randf_range(8, 18)
		cloud.node.modulate.a = 0.95
		if i % 2 == 0:
			_add_face(cloud, Vector2(14, 12), 2.1)

	_add_hill(HILL_FAR, _far_hill)
	_add_hill(HILL_BACK, _back_hill)
	_back_plants = _add_plant_layer()
	_add_plants(rng, 14, _back_hill, 20.0, _back_plants)
	_add_hill(HILL_FRONT, _front_hill)
	_front_plants = _add_plant_layer()
	_add_plants(rng, 20, _front_hill, 60.0, _front_plants)

	for i in 5:
		var at := Vector2(_size.x * (i + 0.5) / 5.0, _size.y * rng.randf_range(0.35, 0.7))
		var fly := _add_thing(Kind.BUTTERFLY, BUTTERFLIES[i % BUTTERFLIES.size()], at, _content)
		fly.phase = rng.randf() * TAU
		fly.speed = rng.randf_range(0.25, 0.4)
		fly.size = rng.randf_range(0.32, 0.48)

	_wind = Node2D.new()
	_wind.draw.connect(_draw_wind)
	_content.add_child(_wind)

	_first_places.clear()
	for thing in things:
		_first_places.append(thing.at / _size)
	if kept.size() != things.size():
		# Nothing saved, or saved by a version with another meadow.
		is_rearranged = false
		_moves.clear()
	else:
		for i in kept.size():
			things[i].at = kept[i] * _size
			if things[i].kind == Kind.PLANT:
				_settle(things[i])


func _far_hill(x: float) -> float:
	return _size.y * (0.625 + 0.035 * sin(x * 0.0051 + 2.4))


func _back_hill(x: float) -> float:
	return _size.y * (0.66 + 0.035 * sin(x * 0.0032 + 0.6))


func _front_hill(x: float) -> float:
	return _size.y * (0.8 + 0.03 * sin(x * 0.0026 + 3.0))


func _add_sky() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, SKY_TOP)
	gradient.set_color(1, SKY_BOTTOM)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 256
	texture.fill_to = Vector2(0, 1)
	var sky := Sprite2D.new()
	sky.texture = texture
	sky.centered = false
	sky.scale = Vector2(_size.x / 4.0, _size.y * 0.75 / 256.0)
	_content.add_child(sky)


func _add_hill(color: Color, height_at: Callable) -> void:
	var points := PackedVector2Array()
	for i in 41:
		var x := _size.x * i / 40.0
		points.append(Vector2(x, height_at.call(x)))
	points.append(_size)
	points.append(Vector2(0, _size.y))
	var hill := Polygon2D.new()
	hill.polygon = points
	hill.color = color
	hill.antialiased = true
	_content.add_child(hill)
	# Sunlight along the top.
	var light := Line2D.new()
	light.points = points.slice(0, 41)
	light.position.y = 9
	light.width = 12
	light.default_color = color.lightened(0.3)
	light.antialiased = true
	_content.add_child(light)


func _add_plant_layer() -> Node2D:
	var plants := Node2D.new()
	# Plants further down are closer, also after she has moved them.
	plants.y_sort_enabled = true
	_content.add_child(plants)
	return plants


func _add_plants(rng: RandomNumberGenerator, count: int, height_at: Callable, depth: float,
		parent: Node2D) -> void:
	for i in count:
		var x := _size.x * (i + rng.randf_range(0.15, 0.85)) / count
		var is_flower := i % 3 != 2
		var texture: Texture2D = FLOWERS[rng.randi() % FLOWERS.size()] if is_flower else GRASS
		var at := Vector2(x, height_at.call(x) + rng.randf_range(0.3, 1.0) * depth)
		var plant := _add_thing(Kind.PLANT, texture, at, parent)
		# Rooted at the bottom, so it sways from the ground.
		plant.node.offset = Vector2(0, -texture.get_height() / 2.0)
		plant.size = rng.randf_range(0.55, 0.8)
		plant.speed = rng.randf_range(1.1, 1.5)
		plant.amount = rng.randf_range(0.05, 0.1)


func _add_face(thing: MeadowThing, at: Vector2, face_size: float) -> void:
	thing.face = Face.create(at, face_size)
	thing.node.add_child(thing.face)


func _add_thing(kind: Kind, texture: Texture2D, at: Vector2, parent: Node2D) -> MeadowThing:
	var thing := MeadowThing.new()
	thing.kind = kind
	thing.at = at
	thing.node = Sprite2D.new()
	thing.node.texture = texture
	thing.node.position = at
	parent.add_child(thing.node)
	things.append(thing)
	return thing
