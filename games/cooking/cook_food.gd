class_name CookFood
extends Node2D
## A cake, muffins, cookies or a pizza, with everything she has put on it.

const BITE := 112.0
## Spots of frosting are this big compared to what they are spread on.
const SPOT := 0.34
const MUFFINS: Array[float] = [-300.0, 0.0, 300.0]

var kind := "cake"
var dish: CookDish
## Still in its tin or on its tray.
var in_form := false


static func create(food: String, of_dish: CookDish) -> CookFood:
	var made := CookFood.new()
	made.kind = food
	made.dish = of_dish
	return made


## The parts where frosting and toppings go. xy: middle, zw: half the size.
func regions() -> Array[Vector4]:
	var list: Array[Vector4] = []
	match kind:
		"cake":
			list.append(Vector4(0, -90, 320, 128))
		"pizza":
			list.append(Vector4(0, 0, 285, 285))
		"muffins":
			for x in MUFFINS:
				list.append(Vector4(x, -48, 112, 66))
		"cookies":
			for cookie in dish.cookies:
				list.append(Vector4(cookie["at"].x, cookie["at"].y, 88, 88))
	return list


func is_on_top(at: Vector2) -> bool:
	return regions().any(func(region: Vector4) -> bool: return _inside(region, at).length() < 1.0)


## Adds a spot of frosting. Returns false if it missed.
func spread(at: Vector2) -> bool:
	var all := regions()
	for i in all.size():
		var inside := _inside(all[i], at)
		if inside.length() < 1.25:
			dish.spots.append({"at": inside.limit_length(1.0 - SPOT), "region": i})
			queue_redraw()
			return true
	return false


## Places without frosting yet.
func bare_places() -> Array[Vector2]:
	var bare: Array[Vector2] = []
	var all := regions()
	for i in all.size():
		var middle := Vector2(all[i].x, all[i].y)
		var half := Vector2(all[i].z, all[i].w)
		for ring in [[1, 0.0], [6, 0.45], [10, 0.8]]:
			for j: int in ring[0]:
				var place := Vector2.from_angle(TAU * j / ring[0]) * float(ring[1])
				if not dish.spots.any(func(spot: Dictionary) -> bool:
						return spot["region"] == i and place.distance_to(spot["at"]) < SPOT):
					bare.append(middle + place * half)
	return bare


## How big a bite is.
func bite_size() -> float:
	return 152.0 if kind == "muffins" else BITE


## Places not eaten yet.
func leftovers() -> Array[Vector2]:
	var places: Array[Vector2] = []
	match kind:
		"cake":
			for x in range(-260, 261, 130):
				for y in [-130.0, -30.0, 80.0]:
					places.append(Vector2(x, y))
		"muffins":
			for x in MUFFINS:
				places.append_array([Vector2(x, -70), Vector2(x, 60)])
		"pizza":
			places.append(Vector2.ZERO)
			for i in 6:
				places.append(Vector2.from_angle(TAU * i / 6.0) * 140.0)
			for i in 12:
				places.append(Vector2.from_angle(TAU * i / 12.0) * 275.0)
		"cookies":
			for cookie in dish.cookies:
				places.append_array([cookie["at"] - Vector2(45, 0), cookie["at"] + Vector2(45, 0)])
	return places.filter(func(place: Vector2) -> bool:
		return not dish.bites.any(func(bite: Vector2) -> bool: return bite.distance_to(place) < bite_size() * 0.85))


## The shape of all bites, drawn on something that cuts it out of the food.
func draw_bites(on: CanvasItem) -> void:
	for bite in dish.bites:
		for part in [Vector3(0, 0, 1.0), Vector3(-0.6, 0.45, 0.55), Vector3(0.6, 0.45, 0.55), Vector3(0, -0.6, 0.6)]:
			on.draw_circle(bite + Vector2(part.x, part.y) * bite_size(), part.z * bite_size(), Color.WHITE)


func _inside(region: Vector4, at: Vector2) -> Vector2:
	return (at - Vector2(region.x, region.y)) / Vector2(region.z, region.w)


func _draw() -> void:
	match kind:
		"cake": _draw_cake()
		"muffins": _draw_muffins()
		"pizza": _draw_pizza()
		"cookies": _draw_cookies()
	for topping in dish.toppings:
		CookArt.stamp(self, CookArt.texture(topping["art"]), topping["at"], topping["size"], topping["turn"])


func _baked_color() -> Color:
	return dish.dough.lerp(Color("cf8238"), 0.38 * dish.baked)


func _draw_cake() -> void:
	var color := _baked_color()
	if in_form:
		CookArt.puffy(self, CookArt.pot_side(Vector2.ZERO, 260, 150, 0.2, 1.0), Color("c3cad3"))
		CookArt.fill_oval(self, Vector2.ZERO, 260, 80, Color("dfe4ea"), CookArt.LINE)
		CookArt.puffy(self, CookArt.dome(Vector2.ZERO, 238, 70 + 90 * dish.baked, 68), color, 5.0)
		return
	var side := CookArt.oval(Vector2(0, 110), 330, 128, 0.0, PI)
	side.append_array(CookArt.oval(Vector2(0, -90), 330, 128, PI, TAU))
	CookArt.puffy(self, side, color)
	draw_polyline(CookArt.oval(Vector2(0, 20), 322, 128, 0.14, PI - 0.14), color.lightened(0.45), 20.0, true)
	CookArt.fill_oval(self, Vector2(0, -90), 330, 128, color.lightened(0.15), CookArt.LINE)
	if dish.frosted:
		# Runs down over the edge.
		var run := CookArt.oval(Vector2(0, -90), 330, 128, PI, TAU)
		for i in 91:
			var angle := PI * i / 90.0
			run.append(Vector2(cos(angle) * 330.0, -90 + sin(angle) * 128.0 + 46.0 - 24.0 * cos(angle * 16.0)))
		CookArt.puffy(self, run, dish.frosting, CookArt.LINE, Vector2(14, 16))
	_draw_spots()
	if dish.frosted:
		CookArt.gloss(self, CookArt.oval(Vector2(0, -90), 285, 100, PI * 1.08, PI * 1.36), 18.0)


func _draw_muffins() -> void:
	var color := _baked_color().darkened(0.12 * dish.baked)
	for x in MUFFINS:
		CookArt.puffy(self, CookArt.pot_side(Vector2(x, 0), 125, 150, 0.2, 0.72), Color("ffafcc"))
		for i in range(-2, 3):
			draw_line(Vector2(x + i * 44, 34), Vector2(x + i * 33, 138), Color("ff7aa8"), 6.0, true)
		CookArt.puffy(self, CookArt.dome(Vector2(x, 0), 125 + 12 * dish.baked, 42 + 80 * dish.baked, 40), color, CookArt.LINE, Vector2(14, 12))
		if dish.frosted:
			CookArt.puffy(self, CookArt.dome(Vector2(x, -24), 126, 98, 26), dish.frosting, 5.0, Vector2(14, 12))
	_draw_spots()
	if dish.frosted:
		for x in MUFFINS:
			CookArt.gloss(self, CookArt.oval(Vector2(x, -24), 98, 74, PI * 1.12, PI * 1.38), 12.0)


func _draw_pizza() -> void:
	var crust := dish.dough.lerp(Color("d99a4e"), dish.baked)
	CookArt.fill_oval(self, Vector2.ZERO, 330, 330, crust, CookArt.LINE)
	CookArt.fill_oval(self, Vector2.ZERO, 288, 288, dish.dough.lerp(Color("f0c987"), dish.baked))
	if dish.frosted:
		CookArt.fill_oval(self, Vector2.ZERO, 285, 285, dish.frosting)
	_draw_spots()


func _draw_cookies() -> void:
	if in_form:
		CookArt.box(self, Rect2(-690, -390, 1380, 780), Color("aeb7c2"), 60, 8)
	var tint := dish.dough.lerp(Color("dd9f5b"), dish.baked)
	for cookie in dish.cookies:
		CookArt.stamp(self, CookArt.texture(cookie["art"]), cookie["at"], 215, 0.0, tint)


func _draw_spots() -> void:
	var all := regions()
	for spot in dish.spots:
		var region := all[spot["region"]]
		var half := Vector2(region.z, region.w)
		var at: Vector2 = Vector2(region.x, region.y) + spot["at"] * half
		CookArt.fill_oval(self, at, half.x * SPOT, half.y * SPOT, dish.frosting)
