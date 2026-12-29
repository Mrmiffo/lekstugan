class_name CookArt
## Small drawing helpers shared by everything in the kitchen.

const INK := Color("4a4063")
const LINE := 8.0
## How many corners a round shape has.
const CORNERS := 72

## Pictures in use. Drawing doesn't hold on to them: without this they are gone
## before they reach the screen, and show up as white squares.
static var _textures: Dictionary[String, Texture2D] = {}


static func texture(art: String) -> Texture2D:
	if not _textures.has(art):
		_textures[art] = load("res://games/cooking/art/%s.svg" % art)
	return _textures[art]


static func oval(at: Vector2, rx: float, ry: float, from := 0.0, to := TAU) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CORNERS + 1:
		var angle := lerpf(from, to, i / float(CORNERS))
		points.append(at + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


static func fill_oval(on: CanvasItem, at: Vector2, rx: float, ry: float, color: Color, line := 0.0) -> void:
	if rx < 1.0 or ry < 1.0:
		return
	var points := oval(at, rx, ry)
	points.resize(CORNERS)
	fill(on, points, color, line)


static func fill(on: CanvasItem, points: PackedVector2Array, color: Color, line := 0.0) -> void:
	on.draw_colored_polygon(points, color)
	if line > 0.0:
		var outline := points.duplicate()
		outline.append(points[0])
		on.draw_polyline(outline, INK, line, true)


## The colour on the side away from the light. Never grey, that would look dirty.
static func shadow(color: Color) -> Color:
	if color.r > 0.78 and color.g > 0.5 and color.b < 0.6:
		return color.lerp(Color("e0600a"), 0.24)
	return color.lerp(Color("6a2f9c"), 0.18)


## The part of a shape that the light reaches.
static func lit(points: PackedVector2Array, by: Vector2) -> Array[PackedVector2Array]:
	return Geometry2D.intersect_polygons(points, Transform2D(0.0, -by) * points)


## Like fill, but round and shaded.
static func puffy(on: CanvasItem, points: PackedVector2Array, color: Color, line := LINE, by := Vector2(22, 20)) -> void:
	fill(on, points, shadow(color))
	for part in lit(points, by):
		on.draw_colored_polygon(part, color)
	if line > 0.0:
		var outline := points.duplicate()
		outline.append(points[0])
		on.draw_polyline(outline, INK, line, true)


## A streak of light with round ends.
static func gloss(on: CanvasItem, points: PackedVector2Array, width: float, strength := 0.55) -> void:
	var light := Color(1, 1, 1, strength)
	on.draw_polyline(points, light, width, true)


static func box(on: CanvasItem, rect: Rect2, color: Color, radius: int, line := 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = INK
	style.set_corner_radius_all(radius)
	style.set_border_width_all(line)
	on.draw_style_box(style, rect)


## The side of a bowl or pot, seen from the front. Square: 1 is round, 0.2 is almost a box.
static func pot_side(at: Vector2, rx: float, depth: float, square: float, taper: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 33:
		var angle := PI * i / 32.0
		var x := signf(cos(angle)) * pow(absf(cos(angle)), square)
		var y := pow(absf(sin(angle)), square)
		points.append(at + Vector2(x * rx * lerpf(1.0, taper, y), y * depth))
	return points


## A risen top: round above, flatter below.
static func dome(at: Vector2, rx: float, up: float, down: float) -> PackedVector2Array:
	var points := oval(at, rx, down, 0.0, PI)
	points.append_array(oval(at, rx, up, PI, TAU).slice(1, CORNERS))
	return points


static func stamp(on: CanvasItem, art: Texture2D, at: Vector2, height: float, turn := 0.0, tint := Color.WHITE) -> void:
	on.draw_set_transform(at, turn, Vector2.ONE * height / art.get_height())
	on.draw_texture(art, -art.get_size() / 2.0, tint)
	on.draw_set_transform(Vector2.ZERO)


static func text(on: CanvasItem, words: String, at: Vector2, font_size: int, color := INK) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	on.draw_string(font, at + Vector2(-width / 2.0, font_size * 0.36), words,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func label(words: String, font_size: int) -> Label:
	return GameLabel.create(words, font_size)
