class_name IconButton
extends Button
## Big, friendly picture button. No text needed, so it works before she can read.

const INK := Color("4a4063")
## The thick lower edge that makes it look like something to push down.
const EDGE := 14

var selected := false:
	set(value):
		selected = value
		_apply_style()

## What it sounds like when it's pressed. Empty for none.
var sound := "tap"
var sound_pitch := 1.0

var _color := Color.WHITE
var _radius := 36
var _tween: Tween


static func create(icon_path: String, color: Color, min_size: Vector2) -> IconButton:
	var button := IconButton.new()
	button._color = color
	button.custom_minimum_size = min_size
	if icon_path != "":
		button.icon = load(icon_path)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button._apply_style()
	return button


## A round paint-pot button.
static func create_round(color: Color, diameter: float) -> IconButton:
	var button := create("", color, Vector2(diameter, diameter))
	button._radius = int(diameter / 2.0)
	button._apply_style()
	return button


func _ready() -> void:
	button_down.connect(_bounce.bind(0.88))
	button_up.connect(_bounce.bind(1.0))
	pressed.connect(func() -> void: Sounds.play(sound, sound_pitch))


func set_color(color: Color) -> void:
	_color = color
	_apply_style()


## Quick "done!" pop.
func celebrate() -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.25, 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.25)


func _bounce(target: float) -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * target, 0.12)


## A streak of light in the corner.
func _draw() -> void:
	var inset := 15.0 if custom_minimum_size.y > 100.0 else 11.0
	var middle := Vector2.ONE * minf(_radius, size.y / 2.0)
	var reach := middle.x - inset
	if reach < 6.0 or disabled:
		return
	var light := Color(1, 1, 1, 0.75)
	var width := 7.0 if custom_minimum_size.y > 100.0 else 5.0
	var points := PackedVector2Array()
	for i in 9:
		points.append(middle + Vector2.from_angle(lerpf(PI * 1.06, PI * 1.44, i / 8.0)) * reach)
	draw_polyline(points, light, width, true)
	for end in [points[0], points[-1]]:
		draw_circle(end, width / 2.0, light, true, -1.0, true)


func _apply_style() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = _color
	box.set_corner_radius_all(_radius)
	box.set_content_margin_all(18)
	box.set_border_width_all(10 if selected else 4)
	box.border_color = INK if selected else _color.darkened(0.18)
	box.anti_aliasing = true
	var edge := EDGE if custom_minimum_size.y > 100.0 else 9
	if not selected:
		box.border_width_bottom = edge
		box.content_margin_bottom = 18 + edge / 2.0
	for state in ["normal", "hover"]:
		add_theme_stylebox_override(state, box)
	var pushed := box.duplicate() as StyleBoxFlat
	if not selected:
		# The lower edge disappears and the rest moves down.
		pushed.border_width_bottom = 4
		pushed.content_margin_top = 18 + edge / 2.0
		pushed.content_margin_bottom = 18
		pushed.expand_margin_top = -edge / 2.0
	for state in ["pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, pushed)
	var disabled_box := box.duplicate() as StyleBoxFlat
	disabled_box.bg_color.a = 0.4
	disabled_box.border_color.a = 0.4
	add_theme_stylebox_override("disabled", disabled_box)
	add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.35))
