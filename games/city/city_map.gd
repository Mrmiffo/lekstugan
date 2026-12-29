class_name CityMap
extends Node2D
## A small city: streets in a grid of squares, with houses and parks where there is no street.
## The streets are a maze where only one way leads to each place, or an open city without dead ends.

const AROUND: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ART := "res://games/city/art/%s.svg"
const HOUSES: Array[String] = ["house_1", "house_2", "house_3", "house_4"]
const PARKS: Array[String] = ["park_1", "park_1", "park_2"]
const GRASS := Color("b5dd90")
const GRASS_EDGE := Color("8cc46a")
const KERB := Color("ebe6f5")
const STREET := Color("8f8ba8")
const MARKS := Color("ffffff", 0.8)

## Squares across and down. Crossings are where both numbers are even.
var squares := Vector2i.ZERO
## How large a square is on the screen.
var cell := 100.0
var streets: Dictionary[Vector2i, bool] = {}


## In an open city, extra is the share of the remaining walls that are streets as well.
static func create(crossings: Vector2i, is_open: bool, extra := 0.0) -> CityMap:
	var map := CityMap.new()
	map.squares = crossings * 2 - Vector2i.ONE
	map._dig()
	if is_open:
		map._open(extra)
	return map


## Works its way forward from the latest crossing, and now and then from an older one: that gives more side streets.
func _dig() -> void:
	var first := Vector2i(randi() % (squares.x / 2 + 1), randi() % (squares.y / 2 + 1)) * 2
	streets[first] = true
	var open: Array[Vector2i] = [first]
	while not open.is_empty():
		var i := open.size() - 1 if randf() < 0.45 else randi() % open.size()
		var ways := AROUND.filter(func(way: Vector2i) -> bool:
			return is_inside(open[i] + way * 2) and not streets.has(open[i] + way * 2))
		if ways.is_empty():
			open.remove_at(i)
			continue
		var way: Vector2i = ways.pick_random()
		streets[open[i] + way] = true
		streets[open[i] + way * 2] = true
		open.append(open[i] + way * 2)


func _open(extra: float) -> void:
	for y in range(0, squares.y, 2):
		for x in range(0, squares.x, 2):
			var at := Vector2i(x, y)
			while neighbours(at).size() < 2:
				var walls := AROUND.filter(func(way: Vector2i) -> bool: return is_inside(at + way) and not streets.has(at + way))
				streets[at + walls.pick_random()] = true
	for y in squares.y:
		for x in squares.x:
			if (x + y) % 2 == 1 and randf() < extra:
				streets[Vector2i(x, y)] = true


func is_inside(at: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, squares).has_point(at)


func center(at: Vector2i) -> Vector2:
	return (Vector2(at) + Vector2.ONE * 0.5) * cell


func square_at(point: Vector2) -> Vector2i:
	return Vector2i((point / cell).floor())


func neighbours(at: Vector2i) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for way in AROUND:
		if streets.has(at + way):
			all.append(at + way)
	return all


## The distance to every place from here, in squares.
func distances(from: Vector2i) -> Dictionary[Vector2i, int]:
	var all: Dictionary[Vector2i, int] = {from: 0}
	var line: Array[Vector2i] = [from]
	var i := 0
	while i < line.size():
		for next in neighbours(line[i]):
			if not all.has(next):
				all[next] = all[line[i]] + 1
				line.append(next)
		i += 1
	return all


## The shortest way, with both ends. Empty if there is none.
func way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var far := distances(to)
	var found: Array[Vector2i] = []
	if not far.has(from):
		return found
	found.append(from)
	while found[-1] != to:
		for next in neighbours(found[-1]):
			if far[next] < far[found[-1]]:
				found.append(next)
				break
	return found


## Where a finger at this point leads from a square: one or two squares on, or nowhere.
## Only by the streets, so a finger that slips across a house doesn't get to the other side.
func follow(from: Vector2i, point: Vector2) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	# A little better isn't enough, or it would flicker at the border.
	var nearest := center(from).distance_to(point) - cell * 0.12
	for one in neighbours(from):
		if center(one).distance_to(point) < minf(nearest, cell * 0.85):
			nearest = center(one).distance_to(point)
			best = [one]
		for two in neighbours(one):
			if two != from and center(two).distance_to(point) < minf(nearest, cell * 0.7):
				nearest = center(two).distance_to(point)
				best = [one, two]
	return best


## The street that is nearest to a point, if there is one close by.
func street_near(point: Vector2, reach := 1.1) -> Vector2i:
	var best := Vector2i(-1, -1)
	var nearest := reach * cell
	for at in streets:
		if center(at).distance_to(point) < nearest:
			nearest = center(at).distance_to(point)
			best = at
	return best


# --- How it looks ---

## Call when everything is in place. A preview has no houses.
func build(new_cell: float, with_houses := true, not_here: Array[Vector2i] = []) -> void:
	cell = new_cell
	queue_redraw()
	if not with_houses:
		return
	var last := ""
	for y in squares.y:
		for x in squares.x:
			var at := Vector2i(x, y)
			if streets.has(at) or at in not_here:
				continue
			var kinds := (PARKS if randf() < 0.28 else HOUSES).filter(func(kind: String) -> bool: return kind != last)
			last = kinds.pick_random() if not kinds.is_empty() else HOUSES[0]
			var house := picture(last, 0.92)
			house.position = center(at)
			add_child(house)


## A picture that is this many squares wide.
func picture(art: String, wide: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(ART % art)
	sprite.scale = Vector2.ONE * wide * cell / sprite.texture.get_width()
	return sprite


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = GRASS
	box.border_color = GRASS_EDGE
	box.set_border_width_all(int(maxf(cell * 0.05, 2.0)))
	box.set_corner_radius_all(int(cell * 0.45))
	draw_style_box(box, Rect2(Vector2.ZERO, Vector2(squares) * cell))
	for layer: Array in [[0.9, KERB], [0.78, STREET]]:
		for at in streets:
			draw_circle(center(at), layer[0] * cell / 2.0, layer[1], true, -1.0, true)
			for next in [at + Vector2i.RIGHT, at + Vector2i.DOWN]:
				if streets.has(next):
					draw_line(center(at), center(next), layer[1], layer[0] * cell, true)
	for at in streets:
		for next in [at + Vector2i.RIGHT, at + Vector2i.DOWN]:
			if streets.has(next):
				var step := center(next) - center(at)
				draw_line(center(at) + step * 0.32, center(at) + step * 0.68, MARKS, maxf(cell * 0.045, 2.0), true)
