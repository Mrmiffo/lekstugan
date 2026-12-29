class_name PuzzleBoard
extends Control
## The table with the pieces. A piece only sticks to a piece that belongs beside it,
## and pieces from the edge also to their own place at the edge of the board.
## A piece from the middle that lies in the right place alone says nothing about it.

signal solved

const ASPECT := 1.44
## A finger may miss a piece by this much.
const NEAR := 26.0

var groups: Array[PuzzleGroup] = []
var columns := 0
var rows := 0
var seed_number := 0
## How large the finished picture is, and where its upper left corner is.
var board := Vector2.ZERO
var corner := Vector2.ZERO
var cell := Vector2.ZERO

var _table: Node2D
var _held: Dictionary[int, PuzzleGroup] = {}
var _grips: Dictionary[int, Vector2] = {}
var _is_solved := false


func _ready() -> void:
	_table = Node2D.new()
	add_child(_table)
	resized.connect(_place)


func _draw() -> void:
	if board == Vector2.ZERO:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 0.99, 0.95, 0.92)
	box.set_corner_radius_all(22)
	box.set_border_width_all(14)
	box.border_color = Color("c99a6b")
	draw_style_box(box, Rect2(corner, board).grow(14))


## The notch may change side: then everything moves along.
func _place() -> void:
	corner = ((size - board) / 2.0).floor()
	_table.position = corner
	queue_redraw()


## A new puzzle, or one that was saved.
func start(picture: Texture2D, new_columns: int, new_rows: int, saved: Dictionary = {}) -> void:
	for group in groups:
		group.queue_free()
	groups.clear()
	_held.clear()
	_grips.clear()
	_is_solved = false
	columns = new_columns
	rows = new_rows
	seed_number = saved.get("seed", randi())
	var high := minf(size.y * 0.86, size.x * 0.68 / ASPECT)
	board = Vector2(high * ASPECT, high)
	cell = board / Vector2(columns, rows)
	_place()
	var outlines := PuzzleCut.cut(columns, rows, cell, seed_number)
	for i in outlines.size():
		var piece := PuzzleGroup.PuzzlePiece.new()
		piece.index = i
		piece.column = i % columns
		piece.row = i / columns
		piece.home = (Vector2(piece.column, piece.row) + Vector2.ONE * 0.5) * cell
		piece.outline = outlines[i]
		piece.is_border = piece.column in [0, columns - 1] or piece.row in [0, rows - 1]
		var group := PuzzleGroup.new()
		_table.add_child(group)
		group.add_new(piece, picture, board)
		groups.append(group)
	if saved.is_empty():
		_scatter()
	else:
		_restore(saved)
	_sort()


## All over the table, but every piece can be seen.
func _scatter() -> void:
	var best := Vector2i(1, groups.size())
	var most := 0.0
	for across in range(1, groups.size() + 1):
		var down := ceili(float(groups.size()) / across)
		var room := minf(size.x / across / cell.x, size.y / down / cell.y)
		if room > most:
			most = room
			best = Vector2i(across, down)
	var spots: Array[Vector2] = []
	var spot := size / Vector2(best)
	for y in best.y:
		for x in best.x:
			spots.append((Vector2(x, y) + Vector2.ONE * 0.5) * spot)
	spots.shuffle()
	var loose := ((spot - cell * 1.25) / 2.0).max(Vector2.ONE * 6.0)
	for i in groups.size():
		var at := spots[i] + Vector2(randf_range(-loose.x, loose.x), randf_range(-loose.y, loose.y))
		groups[i].position = _inside(at) - corner - groups[i].pieces[0].home


func _inside(at: Vector2) -> Vector2:
	return at.clamp(cell * 0.5, size - cell * 0.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
		accept_event()


func group_at(at: Vector2) -> PuzzleGroup:
	var here := at - corner
	var order := groups.duplicate()
	order.sort_custom(func(a: PuzzleGroup, b: PuzzleGroup) -> bool: return a.get_index() > b.get_index())
	for group: PuzzleGroup in order:
		if not group.is_fixed and group.piece_at(here):
			return group
	# None right under the finger: perhaps just beside it.
	for reach in [NEAR * 0.5, NEAR]:
		for group: PuzzleGroup in order:
			if group.is_fixed:
				continue
			for i in 8:
				if group.piece_at(here + Vector2.from_angle(TAU * i / 8.0) * reach):
					return group
	return null


func _press(finger: int, at: Vector2) -> void:
	if _is_solved:
		return
	var group := group_at(at)
	if group == null or _held.values().has(group):
		return
	_held[finger] = group
	_grips[finger] = group.position - at
	_table.move_child(group, -1)
	Sounds.play("pop")


func _move(finger: int, at: Vector2) -> void:
	if _held.has(finger):
		_held[finger].position = at.clamp(Vector2.ZERO, size) + _grips[finger]


func _release(finger: int) -> void:
	if not _held.has(finger):
		return
	var group := _held[finger]
	_held.erase(finger)
	_grips.erase(finger)
	_bring_back(group)
	if _join(group):
		Sounds.play("click")
	else:
		Sounds.play("drop")
	_sort()
	if groups.size() == 1:
		_finish()


## At least one piece of it can always be reached.
func _bring_back(group: PuzzleGroup) -> void:
	var least := Vector2.INF
	for piece in group.pieces:
		var at := corner + group.position + piece.home
		var move := _inside(at) - at
		if move.length() < least.length():
			least = move
	group.position += least


func tolerance() -> float:
	return clampf(minf(cell.x, cell.y) * 0.2, 34.0, 56.0)


## Sticks the group to everything it fits with. False if there was nothing.
func _join(group: PuzzleGroup) -> bool:
	var joined := false
	while true:
		var near := _neighbour(group)
		if near == null:
			break
		joined = true
		# The one that lies still decides where.
		group.position = near.position
		group.is_fixed = group.is_fixed or near.is_fixed
		group.take(near)
		groups.erase(near)
	if not group.is_fixed and group.has_border() and group.position.length() < tolerance():
		group.position = Vector2.ZERO
		group.is_fixed = true
		joined = true
		# In its exact place it may also reach the ones beside it.
		_join(group)
	if joined:
		group.flash()
	return joined


func _neighbour(group: PuzzleGroup) -> PuzzleGroup:
	var best: PuzzleGroup = null
	for other in groups:
		if other == group or _held.values().has(other) or other.position.distance_to(group.position) > tolerance():
			continue
		# What's fixed can't move, so that comes first. Otherwise the nearest.
		var is_better := best == null or (other.is_fixed and not best.is_fixed) or (other.is_fixed == best.is_fixed
				and other.position.distance_to(group.position) < best.position.distance_to(group.position))
		if is_better and group.fits(other):
			best = other
	if best and group.is_fixed:
		best.position = group.position
	return best


## What's fixed lies at the bottom, then large groups, so that no single piece gets lost under them.
func _sort() -> void:
	var order := groups.duplicate()
	order.sort_custom(func(a: PuzzleGroup, b: PuzzleGroup) -> bool:
		if a.is_fixed != b.is_fixed:
			return a.is_fixed
		if a.pieces.size() != b.pieces.size():
			return a.pieces.size() > b.pieces.size()
		return a.get_index() < b.get_index())
	for i in order.size():
		_table.move_child(order[i], i)


func _finish() -> void:
	_is_solved = true
	var last := groups[0]
	last.is_fixed = true
	last.create_tween().tween_property(last, "position", Vector2.ZERO, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	solved.emit()


func is_solved() -> bool:
	return _is_solved


func has_begun() -> bool:
	return groups.size() < columns * rows and not _is_solved


# --- Saving ---

func to_save() -> Dictionary:
	var saved: Array = []
	for group in groups:
		saved.append([group.position / board, group.is_fixed, group.pieces.map(func(piece: PuzzleGroup.PuzzlePiece) -> int: return piece.index)])
	return {"seed": seed_number, "groups": saved}


func _restore(saved: Dictionary) -> void:
	var single := groups.duplicate()
	for entry: Array in saved["groups"]:
		var group: PuzzleGroup = single[entry[2][0]]
		for i in range(1, entry[2].size()):
			group.take(single[entry[2][i]])
			groups.erase(single[entry[2][i]])
		group.position = entry[0] * board
		group.is_fixed = entry[1]
		if not group.is_fixed:
			_bring_back(group)
