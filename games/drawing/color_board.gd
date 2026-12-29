class_name ColorBoard
extends Control
## Popup with many colours to choose from. Tap one, or tap outside to close.

signal picked(color: Color)
signal closed

const COLUMNS := 10
const CELL := 128.0
const HUES: Array[int] = [0, 20, 40, 54, 90, 140, 180, 210, 265, 325]
## Saturation and brightness of each row.
const SHADES: Array[Vector2] = [Vector2(0.28, 1.0), Vector2(0.58, 1.0), Vector2(0.95, 0.95), Vector2(0.9, 0.58)]
const NEON: Array[Color] = [
	Color("ff1744"), Color("ff5f1f"), Color("ffae00"), Color("f4ff00"), Color("b0ff00"),
	Color("39ff14"), Color("00ffd5"), Color("00b3ff"), Color("b026ff"), Color("ff10f0"),
]
const SKIN_AND_GREY: Array[Color] = [
	Color("ffe0c7"), Color("f3c3a0"), Color("d99e73"), Color("a86b43"), Color("6b4027"),
	Color("ffffff"), Color("c9ced6"), Color("8a919c"), Color("4b5160"), Color("000000"),
]

var current := Color.TRANSPARENT


static func all_colors() -> Array[Color]:
	var colors: Array[Color] = []
	for shade in SHADES:
		for hue in HUES:
			# Rounded to 8 bits, so a painted pixel is exactly the chosen colour.
			colors.append(Color.hex(Color.from_hsv(hue / 360.0, shade.x, shade.y).to_rgba32()))
	colors.append_array(NEON)
	colors.append_array(SKIN_AND_GREY)
	return colors


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(IconButton.INK, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and not event.pressed:
			closed.emit())
	add_child(shade)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("fff5de")
	box.set_corner_radius_all(56)
	box.set_content_margin_all(40)
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	panel.add_child(grid)
	var colors := all_colors()
	for i in colors.size():
		var button := IconButton.create_round(colors[i], CELL)
		button.name = "Board_%d" % i
		button.selected = colors[i].is_equal_approx(current)
		button.pressed.connect(picked.emit.bind(colors[i]))
		grid.add_child(button)
