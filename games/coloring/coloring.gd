extends Control
## Colouring by numbers, or in any other way she likes. The numbers are only a suggestion.
## What she has done is saved when she leaves, for each stencil.

const BUTTON := Vector2(180, 180)
const CELL := 134.0
const COLUMNS := 5
const SIZES: Array[Vector2] = [Vector2(26, 28), Vector2(56, 56), Vector2(110, 92)]
const COLOR_NOTES: Array[float] = [1.0, 9.0 / 8.0, 4.0 / 3.0, 3.0 / 2.0, 5.0 / 3.0, 2.0]

var _safe: SafeArea
var _picker: Control
var _page: Control
var _canvas: StencilCanvas
var _id := ""
var _dirty := false
var _undo_button: IconButton
var _restart_button: IconButton
var _done_button: IconButton
var _eraser: IconButton
var _size_buttons: Array[IconButton] = []
var _color_buttons: Array[IconButton] = []
## What she had before she started over: the picture, and what it's called now.
var _aside: Array = []
var _is_finishing := false


func _ready() -> void:
	Sounds.music("coloring")
	_safe = SafeArea.new()
	add_child(_safe)
	_show_picker()


func go_back() -> void:
	if _picker:
		Nav.home()
	else:
		_save()
		_show_picker()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_save()


func _save() -> void:
	if not _dirty or _canvas == null:
		return
	if StencilStore.save(_canvas.image, _id):
		_dirty = false
	else:
		push_error("Could not save the stencil " + _id)


# --- Choosing ---

func _show_picker() -> void:
	_close()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_picker = row
	_safe.add_child(row)
	var home := _action("Home", "home", Color("ffd6a5"), go_back)
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(home)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	row.add_child(grid)
	for stencil in StencilData.ALL:
		var id: String = stencil["id"]
		var tile := IconButton.create("", Color.WHITE, Vector2(120, 120))
		tile.name = "Stencil_" + id
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		var done := StencilStore.load_small(id)
		tile.icon = ImageTexture.create_from_image(done) if done else StencilStore.art(id, "small")
		tile.pressed.connect(open.bind(id))
		grid.add_child(tile)


func _close() -> void:
	for page in [_picker, _page]:
		if page:
			_safe.remove_child(page)
			page.queue_free()
	_picker = null
	_page = null
	_canvas = null
	_is_finishing = false
	_aside.clear()
	_color_buttons.clear()
	_size_buttons.clear()


# --- Colouring ---

func open(id: String) -> void:
	_close()
	_id = id
	var stencil := StencilStore.data(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_page = row
	_safe.add_child(row)
	row.add_child(_build_left_bar())
	_canvas = StencilCanvas.new()
	_canvas.name = "Canvas"
	_canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_canvas)
	row.add_child(_build_right_bar(stencil["colors"]))
	_canvas.open(stencil, StencilStore.load_colors(id))
	_canvas.changed.connect(_on_changed)
	_dirty = false
	_pick_size(1)
	_pick_color(0)
	_update_buttons()


func _on_changed() -> void:
	if not _aside.is_empty() and _canvas.image == _aside[0]:
		# She changed her mind about starting over.
		if not StencilStore.has(_id):
			StencilStore.take_back(_aside[1])
		_aside.clear()
	_dirty = _canvas.can_undo() or StencilStore.has(_id)
	_update_buttons()


func _update_buttons() -> void:
	_undo_button.disabled = not _canvas.can_undo()
	_restart_button.disabled = not (_canvas.can_undo() or StencilStore.has(_id))


## A clean page. The old picture is kept, and can still become a puzzle.
func _restart() -> void:
	_save()
	if not StencilStore.has(_id):
		return
	Sounds.play("paper")
	var before := _canvas.image
	_aside = [before, StencilStore.put_aside(_id)]
	_canvas.wipe()
	# Nothing to save until she colours something.
	_dirty = false


func _finish() -> void:
	if _is_finishing:
		return
	_is_finishing = true
	_save()
	Sounds.play("fanfare")
	_done_button.celebrate()
	Party.burst(self, _canvas.get_global_rect().get_center())
	var canvas := _canvas
	await get_tree().create_timer(1.9).timeout
	if is_inside_tree() and _canvas == canvas:
		_is_finishing = false
		go_back()


func _pick_color(index: int) -> void:
	_canvas.tool = PaintCanvas.Tool.BRUSH
	_canvas.color = Color(StencilStore.data(_id)["colors"][index])
	_eraser.selected = false
	for i in _color_buttons.size():
		_color_buttons[i].selected = i == index


func _pick_eraser() -> void:
	_canvas.tool = PaintCanvas.Tool.ERASER
	_eraser.selected = true
	for button in _color_buttons:
		button.selected = false


func _pick_size(index: int) -> void:
	_canvas.brush_width = SIZES[index].x
	for i in _size_buttons.size():
		_size_buttons[i].selected = i == index


func _build_left_bar() -> Control:
	var bar := VBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 26)
	bar.add_child(_action("Back", "gallery", Color("ffe5b4"), go_back))
	_restart_button = _action("Restart", "new_page", Color("d8f3dc"), _restart)
	bar.add_child(_restart_button)
	_undo_button = _action("Undo", "undo", Color("e2d9f3"), func() -> void: _canvas.undo())
	_undo_button.sound = "undo"
	bar.add_child(_undo_button)
	_done_button = _action("Done", "check", Color("5cc796"), _finish)
	_done_button.sound = ""
	bar.add_child(_done_button)
	return bar


func _action(node_name: String, icon_name: String, color: Color, action: Callable) -> IconButton:
	var button := IconButton.create("res://core/icons/%s.svg" % icon_name, color, BUTTON)
	button.name = node_name
	button.pressed.connect(action)
	return button


func _build_right_bar(colors: Array) -> Control:
	var bar := VBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 30)
	var sizes := _grid()
	for i in SIZES.size():
		var button := IconButton.create("", Color.WHITE, Vector2(CELL, CELL))
		button.name = "Size_%d" % i
		button.pressed.connect(_pick_size.bind(i))
		button.draw.connect(func() -> void:
			button.draw_circle(button.size / 2.0, SIZES[i].y / 2.0, IconButton.INK, true, -1.0, true))
		_size_buttons.append(button)
		sizes.add_child(button)
	bar.add_child(sizes)
	var grid := _grid()
	for i in colors.size():
		var button := IconButton.create_round(Color(colors[i]), CELL)
		button.name = "Color_%d" % (i + 1)
		button.sound_pitch = COLOR_NOTES[i % 6] * (1 + i / 6)
		button.pressed.connect(_pick_color.bind(i))
		var number := GameLabel.create(str(i + 1), 60)
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_child(number)
		number.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		number.offset_bottom = -8
		_color_buttons.append(button)
		grid.add_child(button)
	bar.add_child(grid)
	_eraser = IconButton.create("res://core/icons/eraser.svg", Color.WHITE, Vector2(CELL * 3 + 20, CELL))
	_eraser.name = "Eraser"
	_eraser.pressed.connect(_pick_eraser)
	bar.add_child(_eraser)
	return bar


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	return grid
