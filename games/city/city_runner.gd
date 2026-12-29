class_name CityRunner
extends Node2D
## Something that moves along the streets at an even speed: a vehicle that turns, or somebody on foot who hops.

var map: CityMap
## Squares per second.
var speed := 4.0
## Between these two squares, and how far along.
var from := Vector2i.ZERO
var to := Vector2i.ZERO
var part := 0.0
## Where it goes after that.
var ahead: Array[Vector2i] = []
## Is asked for the next square when there is nothing ahead. Without it, it stops.
var chooses := Callable()
var is_vehicle := true
var sprite: Sprite2D

var _light: Node2D
var _time := 0.0


func setup(new_map: CityMap, at: Vector2i, art: String, wide: float, vehicle := true) -> void:
	map = new_map
	is_vehicle = vehicle
	from = at
	to = at
	sprite = map.picture(art, wide)
	add_child(sprite)
	position = map.center(at)
	if vehicle:
		var ways := map.neighbours(at)
		if not ways.is_empty():
			rotation = Vector2(ways[0] - at).angle()


## Two blue lights that take turns.
func add_lights(at: float) -> void:
	_light = Node2D.new()
	add_child(_light)
	for side in [-1, 1]:
		var glow := map.picture("puff", 0.2)
		glow.position = Vector2(at, side * 0.12) * map.cell
		glow.modulate = Color("2f7dff")
		_light.add_child(glow)


## Turns the lights on for as long as this is called.
func blink() -> void:
	if _light:
		for i in 2:
			var is_on := int(_time * 5.0) % 2 == i
			(_light.get_child(i) as Sprite2D).modulate = Color("7ad0ff") if is_on else Color("2f5fd0")


## Everything that remains, from the square it is heading for.
func rest() -> Array[Vector2i]:
	var all: Array[Vector2i] = [to]
	all.append_array(ahead)
	return all


## Returns whether it moved.
func travel(delta: float) -> bool:
	_time += delta
	var left := delta * speed
	var heading := Vector2.ZERO
	while left > 0.0001:
		if from == to:
			if ahead.is_empty() and chooses.is_valid():
				ahead.append(chooses.call())
			if ahead.is_empty():
				break
			to = ahead.pop_front()
			part = 0.0
			continue
		heading = Vector2(to - from)
		var step := minf(left, 1.0 - part)
		part += step
		left -= step
		if part > 0.9999:
			chosen_from = from
			from = to
			part = 0.0
	position = map.center(from).lerp(map.center(to), part)
	if heading == Vector2.ZERO:
		if not is_vehicle:
			sprite.position.y = lerpf(sprite.position.y, 0.0, minf(delta * 12.0, 1.0))
		return false
	if is_vehicle:
		rotation = lerp_angle(rotation, heading.angle(), minf(delta * 14.0, 1.0))
	else:
		sprite.position.y = -absf(sin(_time * 9.0)) * map.cell * 0.14
		sprite.rotation = sin(_time * 9.0) * 0.09
		if heading.x != 0.0:
			# The sack is always behind.
			sprite.flip_h = heading.x > 0.0
	return true


## The square it was in before this one, so that it doesn't have to turn around.
var chosen_from := Vector2i(-1, -1)


## Goes there the shortest way from here, turning around if that's shorter.
func go_to(goal: Vector2i) -> void:
	var forward := map.way(to, goal)
	var back := map.way(from, goal)
	if from != to and back.size() + part < forward.size() + 1.0 - part:
		var old := from
		from = to
		to = old
		part = 1.0 - part
		forward = back
	ahead = forward.slice(1)
