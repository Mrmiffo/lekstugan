class_name DrawingGallery
extends Control
## Overlay with all saved drawings. Tap one to continue on it.

signal picked(id: String)
signal deleted(id: String)
signal closed

const COLUMNS := 3
const HOLD_TO_DELETE := 1.5

var _grid: GridContainer
var _held: IconButton
var _held_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := SafeArea.new()
	add_child(safe)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	safe.add_child(row)

	var back := IconButton.create("res://core/icons/brush.svg", Color.WHITE, Vector2(180, 180))
	back.name = "Back"
	back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(closed.emit)
	row.add_child(back)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_theme_constant_override("h_separation", 32)
	_grid.add_theme_constant_override("v_separation", 32)
	scroll.add_child(_grid)

	for id in DrawingStore.list():
		var thumb := DrawingStore.load_thumb(id)
		if thumb:
			_grid.add_child(_entry(id, thumb))


func _entry(id: String, thumb: Image) -> Control:
	var picture := IconButton.create("", Color.WHITE, Vector2(580, 412))
	picture.icon = ImageTexture.create_from_image(thumb)
	picture.mouse_filter = Control.MOUSE_FILTER_PASS
	picture.pressed.connect(func() -> void: picked.emit(id))

	# Deleting needs a long press, so it doesn't happen by accident.
	var trash := IconButton.create("res://core/icons/trash.svg", Color("ffc9c9"), Vector2(110, 110))
	trash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	trash.offset_left = -124
	trash.offset_top = -124
	trash.offset_right = -14
	trash.offset_bottom = -14
	trash.button_down.connect(_start_hold.bind(trash))
	trash.button_up.connect(_stop_hold)
	trash.set_meta("id", id)
	picture.add_child(trash)
	return picture


func _start_hold(trash: IconButton) -> void:
	_held = trash
	_held_time = 0.0


func _stop_hold() -> void:
	if _held:
		_held.modulate = Color.WHITE
	_held = null


func _process(delta: float) -> void:
	if _held == null:
		return
	_held_time += delta
	_held.modulate = Color.WHITE.lerp(Color(1.0, 0.25, 0.25), _held_time / HOLD_TO_DELETE)
	if _held_time >= HOLD_TO_DELETE:
		var trash := _held
		_held = null
		var id: String = trash.get_meta("id")
		DrawingStore.delete(id)
		trash.get_parent().queue_free()
		deleted.emit(id)
