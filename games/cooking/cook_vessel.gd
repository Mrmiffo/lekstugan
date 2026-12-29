class_name CookVessel
extends Node2D
## A bowl, pot, pan, baking tin or plate with something in it. The origin is the middle of the opening.

## Those with a face are the same friends every time.
const SHAPES := {
	"bowl": {"rx": 300.0, "depth": 250.0, "square": 0.8, "color": Color("7fd0fb"), "face": 2.7},
	"pot": {"rx": 290.0, "depth": 260.0, "square": 0.25, "color": Color("ff85a8"), "handles": true, "face": 2.7},
	"pan": {"rx": 310.0, "depth": 130.0, "square": 0.4, "color": Color("8a90b8"), "long_handle": true},
	"tin": {"rx": 260.0, "depth": 190.0, "square": 0.2, "color": Color("c3cad3")},
	"cup": {"rx": 125.0, "depth": 150.0, "square": 0.2, "taper": 0.72, "color": Color("ffafcc")},
	"deep_plate": {"rx": 330.0, "depth": 150.0, "square": 0.9, "color": Color("bfe3f5")},
	"plate": {"rx": 390.0, "depth": 160.0, "square": 1.2, "color": Color("ffffff")},
	"small": {"rx": 110.0, "depth": 105.0, "square": 0.8, "color": Color("cfaef2"), "face": 1.15},
}

var contents := CookDish.Contents.new()
## How far from above we look: 0.34 from the side, up to 1 from straight above.
var view := 0.34
var rx := 300.0
var depth := 200.0
var spin := 0.0

var _shape: Dictionary
var _time := 0.0
var _face: Face
var _side: PackedVector2Array
var _lit: Array[PackedVector2Array] = []


static func create(kind: String, with_contents: CookDish.Contents) -> CookVessel:
	var vessel := CookVessel.new()
	vessel._shape = SHAPES[kind]
	vessel.contents = with_contents
	vessel.rx = vessel._shape["rx"]
	vessel.depth = vessel._shape["depth"]
	vessel._side = CookArt.pot_side(Vector2.ZERO, vessel.rx, vessel.depth, vessel._shape["square"],
			vessel._shape.get("taper", 1.0))
	vessel._lit = CookArt.lit(vessel._side, Vector2(vessel.rx * 0.1, vessel.depth * 0.1))
	if vessel._shape.has("face"):
		var below_rim := vessel.rx * vessel.view
		vessel._face = Face.create(Vector2(0, lerpf(below_rim, vessel.depth, 0.42)), vessel._shape["face"])
		vessel.add_child(vessel._face)
	return vessel


## From -1..1 in the contents to a place in the picture.
func surface(at: Vector2) -> Vector2:
	var level := contents.level
	return Vector2(0, (1.0 - level) * rx * view * 0.3) \
			+ at * Vector2(rx, rx * view) * lerpf(0.6, 0.9, level)


func _process(delta: float) -> void:
	_time += delta
	if _face:
		_face.mood = Face.Mood.OPEN if contents.boiling > 0.5 else Face.Mood.SMILE
	if contents.boiling > 0.0:
		Sounds.hold("sizzle" if _shape.has("long_handle") else "bubble", contents.boiling)
	queue_redraw()


func _draw() -> void:
	var ry := rx * view
	var color: Color = _shape["color"]
	if contents.hot:
		CookArt.fill_oval(self, Vector2(0, depth - 10), rx * 1.12, 70, Color("3d3a4b"), 6.0)
		CookArt.fill_oval(self, Vector2(0, depth - 10), rx * 1.0, 56, Color("ff7b2e"))
	if _shape.has("handles"):
		for side in [-1.0, 1.0]:
			draw_arc(Vector2(side * rx, 60), 38, -PI / 2, PI * 1.5, 24, CookArt.INK, 26.0, true)
			draw_arc(Vector2(side * rx, 60), 38, -PI / 2, PI * 1.5, 24, color, 12.0, true)
	if _shape.has("long_handle"):
		draw_line(Vector2(rx - 10, 30), Vector2(rx + 170, -40), CookArt.INK, 54.0, true)
		draw_line(Vector2(rx - 10, 30), Vector2(rx + 164, -38), Color("8d5a3b"), 38.0, true)
	CookArt.fill(self, _side, CookArt.shadow(color))
	for part in _lit:
		draw_colored_polygon(part, color)
	draw_polyline(_side, CookArt.INK, CookArt.LINE, true)
	if depth > 140.0 and view < 0.5:
		var streak := PackedVector2Array()
		for i in range(23, 30):
			streak.append(_side[i] * Vector2(0.87, 0.84))
		CookArt.gloss(self, streak, rx * 0.05)
	# A thick, round rim.
	CookArt.fill_oval(self, Vector2.ZERO, rx * 1.04, ry * 1.1, color.lightened(0.2), CookArt.LINE)
	CookArt.fill_oval(self, Vector2(0, 2), rx * 0.95, ry * 0.93,
			Color("fffdf8") if color == Color.WHITE else CookArt.shadow(color).lightened(0.25), 5.0)
	if contents.level > 0.0:
		_draw_contents()


func _draw_contents() -> void:
	var middle := surface(Vector2.ZERO)
	var reach := surface(Vector2.ONE) - middle
	CookArt.fill_oval(self, middle, reach.x, reach.y, contents.color)
	var light := contents.color.lightened(0.25)
	for i in 3:
		var share := 0.3 + i * 0.24
		var from := spin * (1.2 - i * 0.2) + i * 2.0
		light.a = 0.25 + 0.5 * contents.smooth
		draw_polyline(CookArt.oval(middle, reach.x * share, reach.y * share, from, from + 2.2), light, 9.0, true)
	for lump in contents.lumps:
		_draw_lump(lump)
	if contents.boiling > 0.0:
		_draw_bubbles()


func _draw_lump(lump: Dictionary) -> void:
	var kind: String = lump["kind"]
	var turned: Vector2 = (lump["at"] as Vector2).rotated(spin * 0.6)
	var at := surface(turned)
	var color: Color = lump["color"]
	var size: float = lump["size"] * rx / 300.0
	match kind:
		"soft":
			color = color.lerp(contents.color, contents.smooth)
			color.a = 1.0 - contents.smooth
			CookArt.fill_oval(self, at, 62 * size, 62 * size * view, color)
		"yolk":
			color.a = 1.0 - contents.smooth
			CookArt.fill_oval(self, at, 92 * size, 92 * size * view, Color(1, 1, 1, 0.7 * color.a))
			CookArt.fill_oval(self, at - Vector2(0, 8), 44 * size, 48 * size * view, color)
		"sauce":
			CookArt.fill_oval(self, at - Vector2(0, 24), 110 * size, 110 * size * view, color)
		_:
			var length := {"chunk": 44.0, "pasta": 78.0, "grated": 50.0}[kind] as float * size
			var width := {"chunk": 34.0, "pasta": 26.0, "grated": 9.0}[kind] as float * size
			var along := Vector2.from_angle(lump["turn"] + spin * 0.3) * length / 2.0 * Vector2(1.0, lerpf(view, 1.0, 0.4))
			if kind == "grated":
				at.y -= 40.0
			elif kind == "pasta":
				color = color.lightened(0.35)
			draw_line(at - along * 1.1, at + along * 1.1, color.darkened(0.3), width + 7.0, true)
			draw_line(at - along, at + along, color, width, true)


func _draw_bubbles() -> void:
	for i in 9:
		var age := fposmod(_time * 1.3 + i * 0.37, 1.0)
		var at := surface(Vector2.from_angle(i * 2.4) * (0.25 + 0.07 * i))
		var bubble := Color(1, 1, 1, 0.75 * (1.0 - age) * contents.boiling)
		draw_arc(at - Vector2(0, age * 14.0), 8.0 + age * 22.0, 0, TAU, 20, bubble, 5.0, true)
	for i in 3:
		var steam := PackedVector2Array()
		var rise := fposmod(_time * 0.35 + i / 3.0, 1.0)
		for j in 12:
			steam.append(Vector2((i - 1) * rx * 0.45 + sin(j * 0.6 + _time * 2.0 + i) * 16.0, -40.0 - rise * 150.0 - j * 9.0))
		draw_polyline(steam, Color(1, 1, 1, 0.6 * sin(rise * PI) * contents.boiling), 14.0, true)
