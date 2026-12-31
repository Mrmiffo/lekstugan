class_name WritingGame
extends Control
## What the writing games, the reading and the maths have in common: a page to choose from, with two levels,
## a page to write or play on, and "again or the next one?" when she's done.
## The games fill in the functions at the top.

const HEADER := 150.0
## How far a finger moves sideways to turn the page.
const SWIPE := 90.0
const COLORS: Array[Color] = [
	Color("ff5d8f"), Color("ff8a1f"), Color("2fae6b"), Color("2b9fe6"), Color("8a63e8"),
]
const TILE := Color("fffdf8")
const DONE := Color("dff3cf")

## With help, or on her own.
var guided := true
var item := ""
## Only in the games where she writes.
var pad: WritingPad

var _game := ""
var _safe: SafeArea
var _picker: Control
var _play: Control
var _end: Control
var _levels: Dictionary[bool, IconButton] = {}
var _tiles: Dictionary[String, IconButton] = {}
## With many tiles there are pages of them, with arrows at the sides. A swipe works too.
var _pages: Control
var _grid: GridContainer
var _page := 0
var _arrows: Dictionary[int, IconButton] = {}
var _finger := -1
var _pressed_at := Vector2.ZERO
## Until the next touch, so that the tile under a swipe doesn't open.
var _swiped := false
## Counts up when she leaves, so that nothing that was waiting still happens.
var _round := 0


# --- For the games ---

func items() -> Array[String]:
	return []


## What's on the tile, filling all of it.
func tile_picture(_item: String) -> Control:
	return null


func columns() -> int:
	return 8


## How many tiles there's room for. Zero if they all fit on one page.
func per_page() -> int:
	return 0


func make_play() -> Control:
	return null


func begin() -> void:
	pass


# --- The rest is the same for all ---

func start_game(game: String) -> void:
	_game = game
	guided = WritingProgress.is_guided(game)
	_safe = SafeArea.new()
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe)
	_play = make_play()
	_play.hide()
	_safe.add_child(_play)
	_show_picker()
	var home := IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(150, 150))
	home.name = "Home"
	home.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	home.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	home.pressed.connect(go_back)
	_safe.add_child(home)


func go_back() -> void:
	if _picker:
		Nav.home()
	else:
		_show_picker()


func start(new_item: String) -> void:
	_leave()
	item = new_item
	_play.show()
	begin()


func color() -> Color:
	return COLORS[items().find(item) % COLORS.size()]


## Waits a moment. False if she has left in the meantime.
func pause(seconds: float) -> bool:
	var now := _round
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and now == _round


func finish() -> void:
	WritingProgress.finish(_game, item, guided)
	Sounds.play("fanfare")
	Party.burst(self, size * Vector2(0.55, 0.45))
	if await pause(1.9):
		_show_end()


func _leave() -> void:
	_round += 1
	if pad:
		pad.clear()
	_play.hide()
	for page in [_picker, _end]:
		if page:
			page.queue_free()
	_picker = null
	_end = null
	_pages = null
	_grid = null
	_arrows.clear()
	_tiles.clear()
	_levels.clear()


func _add_page(page: Control) -> void:
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(page)
	# Behind the home button.
	_safe.move_child(page, 0)


func _show_picker() -> void:
	_leave()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_picker = column
	_add_page(column)
	var levels := HBoxContainer.new()
	levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	levels.alignment = BoxContainer.ALIGNMENT_CENTER
	levels.custom_minimum_size.y = HEADER
	levels.add_theme_constant_override("separation", 40)
	column.add_child(levels)
	levels.add_child(_level("Med hjälp", "res://games/cooking/art/hand.svg", true))
	levels.add_child(_level("Själv", "res://core/icons/pencil.svg", false))

	if per_page() == 0:
		_grid = _make_grid(items())
		_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(_grid)
	else:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		row.add_child(_arrow("previous", -1))
		_pages = Control.new()
		_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pages.clip_contents = true
		row.add_child(_pages)
		row.add_child(_arrow("next", 1))
		# Back to where she was.
		_page = maxi(items().find(item), 0) / per_page()
		_fill_page()
	_show_level()


func last_page() -> int:
	return (items().size() - 1) / per_page() if per_page() else 0


## Keeps its place when there's nothing more that way.
func _arrow(art: String, by: int) -> Control:
	var place := CenterContainer.new()
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.custom_minimum_size.x = 120
	var button := IconButton.create("res://core/icons/%s.svg" % art, Color("fff1c9"), Vector2(120, 260))
	button.name = art.capitalize() + "Page"
	button.sound = ""
	place.add_child(button)
	button.pressed.connect(func() -> void:
		if not _swiped:
			_turn(by))
	_arrows[by] = button
	return place


func _fill_page() -> void:
	_tiles.clear()
	_grid = _make_grid(items().slice(_page * per_page(), (_page + 1) * per_page()))
	_pages.add_child(_grid)
	_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for by in _arrows:
		_arrows[by].visible = _page + by >= 0 and _page + by <= last_page()


func _turn(by: int) -> void:
	if _page + by < 0 or _page + by > last_page():
		return
	Sounds.play("page")
	var old := _grid
	_page += by
	_fill_page()
	_show_level()
	# The old page goes out as the new one comes in, and can't be pressed on the way.
	for tile in old.get_children():
		tile.name = "Old"
		if tile is IconButton:
			tile.disabled = true
	var wide := _pages.size.x
	_grid.position.x = by * wide
	var slide := _grid.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_property(_grid, "position:x", 0.0, 0.3)
	slide.tween_property(old, "position:x", -by * wide, 0.3)
	slide.chain().tween_callback(old.queue_free)


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or _pages == null:
		return
	if touch.pressed and _finger == -1:
		_finger = touch.index
		_pressed_at = touch.position
		_swiped = false
	elif not touch.pressed and touch.index == _finger:
		_finger = -1
		var moved := touch.position - _pressed_at
		if absf(moved.x) > SWIPE and absf(moved.x) > absf(moved.y):
			_swiped = true
			_turn(-1 if moved.x > 0.0 else 1)


func _make_grid(on_page: Array[String]) -> GridContainer:
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = columns()
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	for name_of in on_page:
		var tile := IconButton.create("", TILE, Vector2(120, 120))
		tile.name = "Pick_" + name_of
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(func() -> void:
			if not _swiped:
				start(name_of))
		_fill(tile, tile_picture(name_of), 22)
		grid.add_child(tile)
		_tiles[name_of] = tile
		_add_prizes(tile, name_of)
	# The last page has tiles of the same size.
	for i in per_page() - on_page.size():
		var space := Control.new()
		space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(space)
	return grid


## A star for having done it with help, and a crown for having done it on her own.
func _add_prizes(tile: Control, name_of: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 0)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	tile.add_child(row)
	for prize in [["star", true], ["crown", false]]:
		if WritingProgress.is_finished(_game, name_of, prize[1]):
			var picture := _picture("res://games/drawing/stamps/%s.svg" % prize[0])
			picture.custom_minimum_size = Vector2(48, 48)
			row.add_child(picture)


func _level(words: String, art: String, is_guided: bool) -> IconButton:
	var button := IconButton.create("", TILE, Vector2(500, 130))
	button.name = "Guided" if is_guided else "Alone"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	var picture := _picture(art)
	picture.custom_minimum_size = Vector2(80, 80)
	row.add_child(picture)
	row.add_child(GameLabel.create(words, 58))
	_fill(button, row, 12)
	button.pressed.connect(func() -> void:
		guided = is_guided
		WritingProgress.set_guided(_game, guided)
		_show_level())
	_levels[is_guided] = button
	return button


func _show_level() -> void:
	for is_guided in _levels:
		_levels[is_guided].selected = is_guided == guided
		_levels[is_guided].set_color(Color("c7e9a9") if is_guided == guided else TILE)
	for name_of in _tiles:
		_tiles[name_of].set_color(DONE if WritingProgress.is_finished(_game, name_of, guided) else TILE)


func _show_end() -> void:
	_leave()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	_end = row
	_add_page(row)
	var all := items()
	var next := all[(all.find(item) + 1) % all.size()]
	for choice in [["Again", item, "Igen!", Color("ffc8dd")], ["Next", next, "Nästa", Color("c7e9a9")]]:
		var card := VBoxContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		var button := IconButton.create("", choice[3], Vector2(480, 480))
		button.name = choice[0]
		button.pressed.connect(start.bind(choice[1]))
		_fill(button, tile_picture(choice[1]), 50)
		card.add_child(button)
		card.add_child(GameLabel.create(choice[2], 72))
		row.add_child(card)


## White paper with round corners, for something to look at.
static func make_card(min_size: Vector2, radius := 40) -> Panel:
	var card := Panel.new()
	card.custom_minimum_size = min_size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = TILE
	box.set_corner_radius_all(radius)
	card.add_theme_stylebox_override("panel", box)
	return card


## A box to write in. The edge is thick around the one that's next.
static func mark_box(panel: Panel, now: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = TILE
	box.set_corner_radius_all(28)
	box.set_border_width_all(9 if now else 4)
	box.border_color = IconButton.INK if now else Color("cfc3e8")
	panel.add_theme_stylebox_override("panel", box)


## Her own handwriting lands in the box.
func put_in_box(view: HandLetters) -> void:
	view.color = pad.ink_color
	view.ink = pad.strokes()
	view.pivot_offset = view.size / 2.0
	view.scale = Vector2.ONE * 0.5
	view.create_tween().tween_property(view, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fill(button: Control, content: Control, margin: int) -> void:
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)
	# Up from the button's thick lower edge.
	content.offset_bottom -= 8


static func _picture(path: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
