class_name WritingGame
extends Control
## What the writing games and the maths have in common: a page to choose from, with two levels,
## a page to write on, and "again or the next one?" when she's done.
## The games fill in the functions at the top.

const HEADER := 150.0
const COLORS: Array[Color] = [
	Color("ff5d8f"), Color("ff8a1f"), Color("2fae6b"), Color("2b9fe6"), Color("8a63e8"),
]
const TILE := Color("fffdf8")
const DONE := Color("dff3cf")

## With help, or on her own.
var guided := true
var item := ""
var pad: WritingPad

var _game := ""
var _safe: SafeArea
var _picker: Control
var _play: Control
var _end: Control
var _levels: Dictionary[bool, IconButton] = {}
var _tiles: Dictionary[String, IconButton] = {}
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
	party(size * Vector2(0.55, 0.45))
	if await pause(1.9):
		_show_end()


func party(at: Vector2) -> void:
	var bits := CPUParticles2D.new()
	bits.position = at
	bits.z_index = 60
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.amount = 40
	bits.lifetime = 1.1
	bits.direction = Vector2.UP
	bits.spread = 180.0
	bits.gravity = Vector2(0, 900)
	bits.initial_velocity_min = 350.0
	bits.initial_velocity_max = 950.0
	bits.texture = CookArt.texture("spark")
	bits.scale_amount_min = 0.4
	bits.scale_amount_max = 1.1
	bits.angle_max = 360.0
	bits.angular_velocity_min = -300.0
	bits.angular_velocity_max = 300.0
	bits.color = Color("ffd23f")
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


func _leave() -> void:
	_round += 1
	pad.clear()
	_play.hide()
	for page in [_picker, _end]:
		if page:
			page.queue_free()
	_picker = null
	_end = null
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

	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = columns()
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for name_of in items():
		var tile := IconButton.create("", TILE, Vector2(120, 120))
		tile.name = "Pick_" + name_of
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(start.bind(name_of))
		_fill(tile, tile_picture(name_of), 22)
		grid.add_child(tile)
		_tiles[name_of] = tile
		_add_prizes(tile, name_of)
	_show_level()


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
