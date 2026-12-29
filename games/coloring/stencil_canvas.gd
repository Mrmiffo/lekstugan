class_name StencilCanvas
extends PaintCanvas
## A page with outlines and numbers. She may use any colour anywhere.
## A stroke belongs to the area where it began, and only colours that one, also when the finger slips over the edge.
## When the finger has clearly gone into another area, the stroke goes on in there.

## This far outside the area (2 mm on her phone) the finger has clearly left it.
const SLIP := 36.0
## Following the middle of a narrow area for this long also counts, or going this far outside at all.
const ALONG := 90.0
const WANDER := 280.0
const TIP := 96

const PEN_SHADER := "
shader_type canvas_item;
uniform sampler2D areas : filter_nearest;
uniform vec2 page;
varying flat vec4 ink;
varying vec2 at;
void vertex() {
	ink = COLOR;
	at = VERTEX / page;
}
void fragment() {
	vec4 shape = texture(TEXTURE, UV);
	// The ink's alpha says which area it's for. A whole picture has 1.
	float area = round(ink.a * 255.0);
	if (area < 254.5) {
		if (abs(round(texture(areas, at).r * 255.0) - area) > 0.5) {
			discard;
		}
		COLOR = vec4(ink.rgb, shape.a);
	} else {
		COLOR = shape;
	}
}"
## The numbers are only seen where the paper is bare: completely white.
const NUMBER_SHADER := "
shader_type canvas_item;
uniform sampler2D paint : filter_nearest;
uniform vec4 page;
varying vec2 at;
void vertex() {
	at = (VERTEX - page.xy) / page.zw;
}
void fragment() {
	vec3 under = texture(paint, at).rgb;
	COLOR.a *= step(0.995, min(under.r, min(under.g, under.b)));
}"

var _stencil: Dictionary = {}
var _areas: Image
var _lines: Texture2D
var _over: Control
var _numbers: Control
var _pen_material := ShaderMaterial.new()
var _number_material := ShaderMaterial.new()

static var _tip: ImageTexture


func _ready() -> void:
	super()
	_pen_material.shader = Shader.new()
	_pen_material.shader.code = PEN_SHADER
	_pen_material.set_shader_parameter("page", Vector2(PAGE_SIZE))
	_pen.material = _pen_material
	_number_material.shader = Shader.new()
	_number_material.shader.code = NUMBER_SHADER
	_number_material.set_shader_parameter("paint", _viewport.get_texture())
	_numbers = _layer(_draw_numbers)
	_numbers.material = _number_material
	_over = _layer(func() -> void:
		if _lines:
			_over.draw_texture_rect(_lines, _page_rect(), false))
	if _tip == null:
		_tip = _make_tip()


func _layer(drawing: Callable) -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.draw.connect(drawing)
	add_child(layer)
	return layer


## Shows a stencil, with what she has coloured before.
func open(stencil: Dictionary, colors: Image) -> void:
	_stencil = stencil
	_areas = StencilStore.art(stencil["id"], "areas").get_image()
	_lines = StencilStore.art(stencil["id"], "lines")
	_pen_material.set_shader_parameter("areas", StencilStore.art(stencil["id"], "areas"))
	load_page(colors)
	_numbers.queue_redraw()
	_over.queue_redraw()


## Bare paper again. This can be undone.
func wipe() -> void:
	_strokes.clear()
	_undo.append(image)
	image = Image.create(PAGE_SIZE.x, PAGE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(PAPER)
	_show_image()
	changed.emit()


func area_at(at: Vector2) -> int:
	return _areas.get_pixelv(_on_page(at)).r8


func _on_page(at: Vector2) -> Vector2i:
	return Vector2i(at).clamp(Vector2i.ZERO, PAGE_SIZE - Vector2i.ONE)


func _draw_numbers() -> void:
	if _stencil.is_empty():
		return
	var page := _page_rect()
	_number_material.set_shader_parameter("page", Vector4(page.position.x, page.position.y, page.size.x, page.size.y))
	var by := page.size.x / PAGE_SIZE.x
	var font := get_theme_default_font()
	for number: Array in _stencil["numbers"]:
		var font_size := int(number[3] * by)
		var words := str(number[2])
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := page.position + Vector2(number[0], number[1]) * by
		# Digits are about 0.7 of the font's size.
		_numbers.draw_string(font, at + Vector2(-wide / 2.0, font_size * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("9086ad"))


func _start_line(stroke: Stroke) -> void:
	_enter(stroke, stroke.last)
	_dab(stroke.last, stroke.get_meta("area"))


func _enter(stroke: Stroke, at: Vector2) -> void:
	stroke.set_meta("area", area_at(at))
	stroke.set_meta("away", 0.0)


func _continue_line(stroke: Stroke, from: Vector2, to: Vector2) -> void:
	if _has_left(stroke, from, to):
		_enter(stroke, to)
		from = to
	var area: int = stroke.get_meta("area")
	var steps := maxi(ceili(from.distance_to(to) / maxf(brush_width * 0.08, 2.5)), 1)
	for i in range(1, steps + 1):
		_dab(from.lerp(to, float(i) / steps), area)


func _has_left(stroke: Stroke, from: Vector2, to: Vector2) -> bool:
	var area: int = stroke.get_meta("area")
	var here := _areas.get_pixelv(_on_page(to))
	if here.r8 == area:
		stroke.set_meta("away", 0.0)
		return false
	var away: float = stroke.get_meta("away") + from.distance_to(to)
	stroke.set_meta("away", away)
	if away > WANDER:
		return true
	if away > ALONG and here.g8 > _stencil["depths"][here.r8] * 0.7:
		return true
	return away > SLIP and not _is_near(area, to)


## Is any of this area within reach of the finger?
func _is_near(area: int, at: Vector2) -> bool:
	for ring in [SLIP, SLIP * 0.66, SLIP * 0.33]:
		for i in 16:
			if area_at(at + Vector2.from_angle(TAU * i / 16.0) * ring) == area:
				return true
	return false


func _dab(at: Vector2, area: int) -> void:
	var ink := _ink()
	_paint(_pen.draw_texture_rect.bind(_tip, Rect2(at - Vector2.ONE * brush_width / 2.0, Vector2.ONE * brush_width), false,
			Color(ink.r, ink.g, ink.b, area / 255.0)))


static func _make_tip() -> ImageTexture:
	var tip := Image.create(TIP, TIP, false, Image.FORMAT_RGBA8)
	for y in TIP:
		for x in TIP:
			var away := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * TIP / 2.0)
			tip.set_pixel(x, y, Color(1, 1, 1, clampf((TIP / 2.0 - away) / 2.0, 0.0, 1.0)))
	tip.generate_mipmaps()
	return ImageTexture.create_from_image(tip)
