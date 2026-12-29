extends Control
## The drawing game: tools around a PaintCanvas. Drawings are saved automatically
## when leaving, starting a new page, or when the app goes to the background.

const BUTTON := Vector2(180, 180)
const CELL := 134.0
const GAP := 10

const COLORS: Array[Color] = [
	Color("e5383b"), Color("ff8c1a"), Color("ffd60a"),
	Color("38b000"), Color("9be564"), Color("4cc9f0"),
	Color("2356e8"), Color("8338ec"), Color("ff70a6"),
	Color("8d5524"), Color("9aa0a6"), Color("1b1b1e"),
]
const STAMPS: Array[String] = [
	"heart", "star", "flower", "sun", "rainbow", "butterfly",
	"cat", "dog", "fish", "house", "car", "crown",
]
## The colours play a little scale: C D F G A, then C again.
const COLOR_NOTES: Array[float] = [1.0, 9.0 / 8.0, 4.0 / 3.0, 3.0 / 2.0, 5.0 / 3.0, 2.0]
## Brush width, stamp size and the size of the dot on the button.
const SIZES: Array[Vector3] = [Vector3(14, 130, 28), Vector3(36, 230, 56), Vector3(84, 380, 92)]

var _canvas: PaintCanvas
var _gallery: DrawingGallery
var _board: ColorBoard
var _tools: Control
var _brush := PaintCanvas.Tool.BRUSH  # brush, glitter or neon: whichever was used last
var _id := ""
var _dirty := false

var _undo_button: IconButton
var _board_button: IconButton
var _save_button: IconButton
var _tool_buttons := {}  # PaintCanvas.Tool -> IconButton
var _size_buttons: Array[IconButton] = []
var _color_buttons: Array[IconButton] = []
var _stamp_buttons: Array[IconButton] = []
var _color_grid: GridContainer
var _stamp_grid: GridContainer


func _ready() -> void:
	Sounds.music("drawing")
	var safe := SafeArea.new()
	add_child(safe)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	safe.add_child(row)
	_tools = row

	row.add_child(_build_left_bar())
	_canvas = PaintCanvas.new()
	_canvas.name = "Canvas"
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_canvas)
	row.add_child(_build_right_bar())

	_canvas.changed.connect(_on_canvas_changed)
	_pick_size(1)
	_pick_stamp(0)
	_pick_color(COLORS[0])
	_undo_button.disabled = true


func go_back() -> void:
	if _board:
		_close_board()
	elif _gallery:
		_close_gallery()
	else:
		_go_home()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_save_if_changed()


# --- Pages and saving ---

func _on_canvas_changed() -> void:
	# An empty page that was never saved isn't worth keeping.
	_dirty = _canvas.can_undo() or _id != ""
	_undo_button.disabled = not _canvas.can_undo()


func _save_if_changed() -> bool:
	if not _dirty or _canvas == null:
		return true
	if _id == "":
		_id = DrawingStore.new_id()
	if not DrawingStore.save(_canvas.image, _id):
		push_error("Could not save drawing %s" % _id)
		return false
	_dirty = false
	return true


func _on_save_pressed() -> void:
	if _save_if_changed():
		_save_button.icon = preload("res://core/icons/check.svg")
		_save_button.celebrate()
		Sounds.play("done")
		await get_tree().create_timer(1.0).timeout
		_save_button.icon = preload("res://core/icons/save.svg")


func _new_page() -> void:
	if not _save_if_changed():
		return
	Sounds.play("paper")
	_id = ""
	_canvas.new_page()


func _go_home() -> void:
	_save_if_changed()
	Nav.home()


func _open_gallery() -> void:
	if _gallery:
		return
	_save_if_changed()
	_gallery = DrawingGallery.new()
	_gallery.name = "Gallery"
	_gallery.closed.connect(_close_gallery)
	_gallery.picked.connect(_open_picture)
	_gallery.deleted.connect(_on_picture_deleted)
	add_child(_gallery)
	_tools.hide()


func _close_gallery() -> void:
	_gallery.queue_free()
	_gallery = null
	_tools.show()


func _open_picture(id: String) -> void:
	var picture := DrawingStore.load_picture(id)
	if picture and id != _id:
		_id = id
		_canvas.load_page(picture)
		_dirty = false
	_close_gallery()


func _on_picture_deleted(id: String) -> void:
	Sounds.play("crumple")
	if id == _id:
		_id = ""
		_canvas.new_page()


# --- Tools ---

func _pick_tool(tool: PaintCanvas.Tool) -> void:
	_canvas.tool = tool
	if tool not in [PaintCanvas.Tool.ERASER, PaintCanvas.Tool.STAMP]:
		_brush = tool
	for key: int in _tool_buttons:
		_tool_buttons[key].selected = key == tool
	_stamp_grid.visible = tool == PaintCanvas.Tool.STAMP
	_color_grid.visible = tool != PaintCanvas.Tool.STAMP


func _pick_color(color: Color) -> void:
	_canvas.color = color
	var index := COLORS.find(color)
	_select(_color_buttons, index)
	# A colour from the board isn't in the small grid, so show it on the board's button.
	_board_button.selected = index == -1
	_board_button.set_color(color if index == -1 else Color.WHITE)
	_pick_tool(_brush)


func _open_board() -> void:
	if _board:
		return
	_board = ColorBoard.new()
	_board.name = "ColorBoard"
	_board.current = _canvas.color
	_board.closed.connect(_close_board)
	_board.picked.connect(func(color: Color) -> void:
		_pick_color(color)
		_close_board())
	add_child(_board)


func _close_board() -> void:
	if _board:
		_board.queue_free()
		_board = null


func _pick_stamp(index: int) -> void:
	_canvas.stamp = load(_stamp_path(STAMPS[index]))
	_select(_stamp_buttons, index)


func _pick_size(index: int) -> void:
	_canvas.brush_width = SIZES[index].x
	_canvas.stamp_size = SIZES[index].y
	_select(_size_buttons, index)


func _select(buttons: Array[IconButton], index: int) -> void:
	for i in buttons.size():
		buttons[i].selected = i == index


func _stamp_path(stamp_name: String) -> String:
	return "res://games/drawing/stamps/%s.svg" % stamp_name


# --- Layout ---

func _build_left_bar() -> Control:
	var bar := VBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 20)
	bar.add_child(_action("Home", "home", Color("ffe5b4"), _go_home))
	bar.add_child(_action("OpenGallery", "gallery", Color("bde0fe"), _open_gallery))
	bar.add_child(_action("NewPage", "new_page", Color("d8f3dc"), _new_page))
	_undo_button = _action("Undo", "undo", Color("e2d9f3"), func() -> void: _canvas.undo())
	_undo_button.sound = "undo"
	bar.add_child(_undo_button)
	_save_button = _action("Save", "save", Color("74c69d"), _on_save_pressed)
	bar.add_child(_save_button)
	return bar


func _action(node_name: String, icon_name: String, color: Color, action: Callable) -> IconButton:
	var button := IconButton.create("res://core/icons/%s.svg" % icon_name, color, BUTTON)
	button.name = node_name
	button.pressed.connect(action)
	return button


func _build_right_bar() -> Control:
	var bar := VBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 22)

	var tools := _grid()
	var tool_icons := {
		PaintCanvas.Tool.BRUSH: "brush",
		PaintCanvas.Tool.GLITTER: "glitter",
		PaintCanvas.Tool.NEON: "neon",
		PaintCanvas.Tool.ERASER: "eraser",
		PaintCanvas.Tool.STAMP: "stamp",
	}
	for tool: int in tool_icons:
		var icon_name: String = tool_icons[tool]
		var button := IconButton.create("res://core/icons/%s.svg" % icon_name, Color.WHITE,
				Vector2(CELL, CELL))
		button.name = "Tool_" + icon_name
		button.pressed.connect(_pick_tool.bind(tool))
		_tool_buttons[tool] = button
		tools.add_child(button)
	_board_button = IconButton.create("res://core/icons/palette.svg", Color.WHITE, Vector2(CELL, CELL))
	_board_button.name = "OpenBoard"
	_board_button.pressed.connect(_open_board)
	tools.add_child(_board_button)
	bar.add_child(tools)

	var sizes := _grid()
	for i in SIZES.size():
		var button := IconButton.create("", Color.WHITE, Vector2(CELL, CELL))
		button.name = "Size_%d" % i
		button.pressed.connect(_pick_size.bind(i))
		button.draw.connect(func() -> void:
			button.draw_circle(button.size / 2.0, SIZES[i].z / 2.0, IconButton.INK, true, -1.0, true))
		_size_buttons.append(button)
		sizes.add_child(button)
	bar.add_child(sizes)

	_color_grid = _grid()
	for i in COLORS.size():
		var button := IconButton.create_round(COLORS[i], CELL)
		button.name = "Color_%d" % i
		button.sound_pitch = COLOR_NOTES[i % 6] * (1 + i / 6)
		button.pressed.connect(_pick_color.bind(COLORS[i]))
		_color_buttons.append(button)
		_color_grid.add_child(button)
	bar.add_child(_color_grid)

	_stamp_grid = _grid()
	for i in STAMPS.size():
		var button := IconButton.create(_stamp_path(STAMPS[i]), Color.WHITE, Vector2(CELL, CELL))
		button.name = "Stamp_" + STAMPS[i]
		button.pressed.connect(_pick_stamp.bind(i))
		_stamp_buttons.append(button)
		_stamp_grid.add_child(button)
	bar.add_child(_stamp_grid)
	return bar


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	return grid
