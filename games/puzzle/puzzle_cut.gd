class_name PuzzleCut
## Cuts a picture into pieces. Every seed gives new edges: where the knob sits, how large it is and which way it points.

const SMOOTH := 9


## The outline of every piece, row by row, around the middle of its cell.
static func cut(columns: int, rows: int, cell: Vector2, seed_number: int) -> Array[PackedVector2Array]:
	var random := RandomNumberGenerator.new()
	random.seed = seed_number
	# Lying edges go from left to right, standing ones from top to bottom. Both are shared by two pieces.
	var lying: Array[PackedVector2Array] = []
	for row in rows + 1:
		for column in columns:
			lying.append(_edge(random, cell.x, cell.y, row == 0 or row == rows, false))
	var standing: Array[PackedVector2Array] = []
	for row in rows:
		for column in columns + 1:
			standing.append(_edge(random, cell.y, cell.x, column == 0 or column == columns, true))
	var pieces: Array[PackedVector2Array] = []
	for row in rows:
		for column in columns:
			var outline := PackedVector2Array()
			_add(outline, lying[row * columns + column], -cell / 2.0, false)
			_add(outline, standing[row * (columns + 1) + column + 1], Vector2(cell.x, -cell.y) / 2.0, false)
			_add(outline, lying[(row + 1) * columns + column], Vector2(-cell.x, cell.y) / 2.0, true)
			_add(outline, standing[row * (columns + 1) + column], -cell / 2.0, true)
			pieces.append(outline)
	return pieces


## All but the last point, which is where the next edge starts.
static func _add(outline: PackedVector2Array, edge: PackedVector2Array, from: Vector2, backwards: bool) -> void:
	var count := edge.size()
	for i in count - 1:
		outline.append(from + edge[count - 1 - i if backwards else i])


static func _edge(random: RandomNumberGenerator, length: float, across: float, is_straight: bool, is_standing: bool) -> PackedVector2Array:
	# Asked for also when it's straight, so that all edges use as many numbers.
	var side := 1.0 if random.randf() < 0.5 else -1.0
	var knob := random.randf_range(0.085, 0.108)
	var bends: Array[float] = []
	for i in 5:
		bends.append(random.randf_range(-0.035, 0.035))
	var points := PackedVector2Array([Vector2.ZERO])
	if not is_straight:
		var a := bends[0]
		var b := bends[1] * 1.6
		var c := bends[2]
		var d := bends[3]
		var e := bends[4]
		# x along the edge, y across it.
		var way: Array[Vector2] = [
			Vector2(0, 0), Vector2(0.2, a), Vector2(0.5 + b + d, -knob + c), Vector2(0.5 - knob + b, knob + c),
			Vector2(0.5 - 2.0 * knob + b - d, 3.0 * knob + c), Vector2(0.5 + 2.0 * knob + b - d, 3.0 * knob + c), Vector2(0.5 + knob + b, knob + c),
			Vector2(0.5 + b + d, -knob + c), Vector2(0.8, e), Vector2(1, 0)]
		for part in 3:
			for i in range(1, SMOOTH + 1):
				if part == 2 and i == SMOOTH:
					break
				points.append(way[part * 3].bezier_interpolate(way[part * 3 + 1], way[part * 3 + 2], way[part * 3 + 3], float(i) / SMOOTH))
	points.append(Vector2(1, 0))
	for i in points.size():
		var at := Vector2(points[i].x * length, points[i].y * across * side)
		points[i] = Vector2(at.y, at.x) if is_standing else at
	return points
