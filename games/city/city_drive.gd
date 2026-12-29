class_name CityDrive
extends CityGame
## An open city where the car drives after her finger, along the way she draws, always at the same speed.
## Shared by the police and the ambulance.

## So that the car is as fast on the screen in every city.
const CAR_SPEED := 540.0
const EXTRA: Dictionary[String, float] = {"small": 0.3, "middle": 0.25, "large": 0.22}


func make_map() -> CityMap:
	return CityMap.create(LEVELS[level], true, EXTRA[level])


func add_car(at: Vector2i, art: String, wide: float, lights_at: float) -> void:
	car = CityRunner.new()
	map.add_child(car)
	car.setup(map, at, art, wide)
	car.add_lights(lights_at)
	car.speed = CAR_SPEED / map.cell


## Moves the car and shows where it's going. Returns whether it moved.
func drive(delta: float) -> bool:
	var is_moving := car.travel(delta)
	var points := PackedVector2Array()
	if is_moving:
		car.blink()
		points.append(car.position)
		for square in car.rest():
			points.append(map.center(square))
	show_route(points)
	return is_moving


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
