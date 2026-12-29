class_name CookDish
extends RefCounted
## What she has made so far. The steps hand it on to each other.


## What's inside a bowl, pot or plate.
class Contents:
	var color := Color.TRANSPARENT
	var level := 0.0
	## 0 is freshly poured in, 1 is well stirred.
	var smooth := 0.0
	var boiling := 0.0
	var hot := false
	## Things floating around: at (-1..1), color, kind, turn, size.
	var lumps: Array[Dictionary] = []

	func add(new_color: Color, kind: String, count := 9) -> void:
		color = new_color if level == 0.0 else color.lerp(new_color, 0.2 if kind == "soft" else 0.0)
		smooth = 0.0
		level = minf(level + 0.22, 1.0)
		for i in count:
			lumps.append({
				"at": Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (0.5 if kind == "sauce" else 0.82),
				"color": new_color.darkened(randf() * 0.08),
				"kind": kind,
				"turn": randf() * TAU,
				"size": randf_range(0.8, 1.2),
			})


var pans: Dictionary[String, Contents] = {}

## For cakes, pizzas and cookies.
var baked := 0.0
var dough := Color("f7e1b5")
var frosting := Color.TRANSPARENT
## Where frosting or sauce has been spread: at (in the region, -1..1) and region.
var spots: Array[Dictionary] = []
var frosted := false
## art, at, size, turn
var toppings: Array[Dictionary] = []
## art, at
var cookies: Array[Dictionary] = []
var bites: Array[Vector2] = []


func pan(vessel: String) -> Contents:
	if not pans.has(vessel):
		pans[vessel] = Contents.new()
	return pans[vessel]
