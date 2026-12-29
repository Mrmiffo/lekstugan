class_name CityGame
extends Control
## What the fire engine and the police car have in common: three sizes of the city to choose from,
## three missions in a row, each in a new city, and stars for them.

## Crossings across and down.
const LEVELS: Dictionary[String, Vector2i] = {
	"small": Vector2i(7, 4),
	"middle": Vector2i(9, 5),
	"large": Vector2i(11, 6),
}
const MISSIONS := 3
const HEADER := 170.0

var level := "small"
var map: CityMap
## The fire engine or the police car.
var car: CityRunner
## Where the map is. Fingers are followed here.
var board: Control

var _name := ""
var _safe: SafeArea
var _page: Control
var _is_choosing := false
var _stars: Array[TextureRect] = []
var _done := 0
## False while something is shown, and she has to wait.
var _is_on := false
var _finger := -1
var _point := Vector2.ZERO
var _route: Line2D
var _route_edge: Line2D
var _hint: Node2D
## Counts up with every page and mission, so that nothing that was waiting still happens.
var _round := 0


func start_game(name_of: String) -> void:
	_name = name_of
	Sounds.music(name_of)
	_safe = SafeArea.new()
	add_child(_safe)
	_show_picker()


# --- For each game to fill in ---

func make_map() -> CityMap:
	return CityMap.create(LEVELS[level], false)


## The city is drawn: put the car and the target there.
func begin() -> void:
	pass


## How the route is painted.
func route_color() -> Color:
	return Color.WHITE


func press(_point_on_map: Vector2) -> void:
	pass


## Comes often enough that no square is jumped over.
func drag(_point_on_map: Vector2) -> void:
	pass


func release() -> void:
	pass


## Squares not to build a house on.
func keep_free() -> Array[Vector2i]:
	return []


# --- Pages ---

func go_back() -> void:
	if _is_choosing:
		Nav.home()
	else:
		_show_picker()


func _new_page(page: Control) -> void:
	_round += 1
	if _page:
		_safe.remove_child(_page)
		_page.queue_free()
	map = null
	car = null
	board = null
	_finger = -1
	_is_on = false
	_is_choosing = false
	_page = page
	_safe.add_child(page)


func _show_picker() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	_new_page(row)
	_is_choosing = true
	var home := _button("Home", "res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER), go_back)
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(home)
	for choice in LEVELS:
		var tile := _level_tile(choice, Vector2(580, 640))
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(tile)


## Shows how large the city is.
func _level_tile(choice: String, min_size: Vector2) -> IconButton:
	var tile := _button("Pick_" + choice, "", WritingGame.TILE, min_size, start.bind(choice))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 30)
	tile.add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 24)
	column.offset_bottom -= 8
	var wide := min_size.x - 64.0
	var small := CityMap.create(LEVELS[choice], _name == "police", 0.3)
	small.build(wide / small.squares.x, false)
	var frame := Control.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(wide, small.squares.y * small.cell)
	frame.size_flags_horizontal = SIZE_SHRINK_CENTER
	frame.add_child(small)
	column.add_child(frame)
	var stars := HBoxContainer.new()
	stars.mouse_filter = MOUSE_FILTER_IGNORE
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(stars)
	# As many stars as it's hard, gold when it's done.
	for i in LEVELS.keys().find(choice) + 1:
		stars.add_child(_star(110.0, WritingProgress.is_finished(_name, choice, false)))
	return tile


func start(choice: String) -> void:
	level = choice
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_new_page(row)
	var bar := VBoxContainer.new()
	bar.add_theme_constant_override("separation", 30)
	row.add_child(bar)
	bar.add_child(_button("Back", "res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER), go_back))
	_stars.clear()
	for i in MISSIONS:
		var star := _star(120.0, false)
		star.size_flags_horizontal = SIZE_SHRINK_CENTER
		_stars.append(star)
		bar.add_child(star)
	board = Control.new()
	board.name = "Board"
	board.size_flags_horizontal = SIZE_EXPAND_FILL
	board.gui_input.connect(_on_board_input)
	board.resized.connect(_place_map)
	row.add_child(board)
	_done = 0
	_next_mission()


func _next_mission() -> void:
	_round += 1
	var now := _round
	_is_on = false
	_finger = -1
	if map:
		map.queue_free()
	map = null
	car = null
	# The board gets its size when the page has been laid out.
	while is_inside_tree() and now == _round and board.size.x < 100.0:
		await get_tree().process_frame
	if not is_inside_tree() or now != _round:
		return
	map = make_map()
	board.add_child(map)
	var cell := minf(board.size.x / map.squares.x, board.size.y / map.squares.y)
	map.cell = cell
	var free := keep_free()
	map.build(cell, true, free)
	_place_map()
	_route_edge = _line(Color.WHITE, 0.34)
	_route = _line(route_color(), 0.22)
	begin()
	car.z_index = 5
	_hint = _ring(car.position)
	_is_on = true


func _place_map() -> void:
	if map and is_instance_valid(map):
		map.position = ((board.size - Vector2(map.squares) * map.cell) / 2.0).floor()


func _line(color: Color, wide: float) -> Line2D:
	var line := Line2D.new()
	line.default_color = color
	line.width = wide * map.cell
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	map.add_child(line)
	return line


func show_route(points: PackedVector2Array) -> void:
	for line in [_route_edge, _route]:
		line.points = points if points.size() > 1 else PackedVector2Array()


## A ring that beats around the car: start here.
func _ring(at: Vector2) -> Node2D:
	var ring := Line2D.new()
	ring.closed = true
	ring.width = map.cell * 0.09
	ring.default_color = Color("ffd23f")
	ring.antialiased = true
	for i in 40:
		ring.add_point(Vector2.from_angle(TAU * i / 40.0) * map.cell * 0.72)
	ring.position = at
	ring.z_index = 6
	map.add_child(ring)
	var beat := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	beat.tween_property(ring, "scale", Vector2.ONE * 1.25, 0.45)
	beat.tween_property(ring, "scale", Vector2.ONE, 0.45)
	return ring


func hide_hint() -> void:
	if _hint and is_instance_valid(_hint):
		_hint.queue_free()
	_hint = null


# --- Fingers ---

func _on_board_input(event: InputEvent) -> void:
	if map == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and _is_on:
			_finger = event.index
			_point = event.position - map.position
			press(_point)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		var to: Vector2 = event.position - map.position
		var start_point := _point
		var steps := ceili(start_point.distance_to(to) / (map.cell * 0.25))
		for i in steps:
			if not _is_on or _finger == -1:
				return
			_point = start_point.lerp(to, (i + 1.0) / steps)
			drag(_point)


func _notification(what: int) -> void:
	# The finger's release may never come.
	if what == NOTIFICATION_APPLICATION_PAUSED and _finger != -1:
		_finger = -1
		release()


# --- A mission is done ---

func pause(seconds: float) -> bool:
	var now := _round
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and now == _round


func mission_done() -> void:
	_done += 1
	var star := _stars[_done - 1]
	star.modulate = Color.WHITE
	star.pivot_offset = star.size / 2.0
	var pop := star.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(star, "scale", Vector2.ONE * 1.6, 0.2)
	pop.tween_property(star, "scale", Vector2.ONE, 0.25)
	if _done < MISSIONS:
		Sounds.play("done")
		if await pause(1.7):
			_next_mission()
		return
	WritingProgress.finish(_name, level, false)
	Sounds.play("fanfare")
	Party.burst(self, board.get_global_rect().get_center())
	if await pause(2.2):
		_show_end()


func _show_end() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	var page := MarginContainer.new()
	page.add_child(row)
	_new_page(page)
	var home := _button("Home", "res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER), go_back)
	home.size_flags_horizontal = SIZE_SHRINK_BEGIN
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	page.add_child(home)
	var all := LEVELS.keys()
	var next: String = all[mini(all.find(level) + 1, all.size() - 1)]
	var choices: Array[Array] = [["Again", "Igen!", level]]
	if next != level:
		choices.append(["Next", "Nästa", next])
	for choice in choices:
		var card := VBoxContainer.new()
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		var tile := _level_tile(choice[2], Vector2(560, 560))
		tile.name = choice[0]
		tile.set_color(Color("ffc8dd") if choice[0] == "Again" else Color("c7e9a9"))
		card.add_child(tile)
		card.add_child(GameLabel.create(choice[1], 72))
		row.add_child(card)


# --- Small parts ---

func _star(wide: float, is_lit: bool) -> TextureRect:
	var star := WritingGame._picture("res://games/drawing/stamps/star.svg")
	star.custom_minimum_size = Vector2(wide, wide)
	star.modulate = Color.WHITE if is_lit else Color(0.3, 0.28, 0.42, 0.28)
	return star


func _button(node_name: String, art: String, color: Color, min_size: Vector2, action: Callable) -> IconButton:
	var button := IconButton.create(art, color, min_size)
	button.name = node_name
	button.pressed.connect(action)
	return button


## Flies out in all directions, or straight ahead.
func spray(art: String, at: Vector2, direction := Vector2.ZERO, reach := 1.0) -> CPUParticles2D:
	var bits := CPUParticles2D.new()
	bits.texture = load(CityMap.ART % art)
	bits.position = at
	bits.z_index = 8
	bits.amount = 36
	bits.lifetime = 0.5
	bits.spread = 180.0 if direction == Vector2.ZERO else 7.0
	bits.direction = direction if direction != Vector2.ZERO else Vector2.UP
	bits.gravity = Vector2.ZERO
	bits.initial_velocity_min = reach * map.cell / bits.lifetime * 0.85
	bits.initial_velocity_max = reach * map.cell / bits.lifetime
	bits.scale_amount_min = map.cell * 0.0022
	bits.scale_amount_max = map.cell * 0.0042
	map.add_child(bits)
	return bits
