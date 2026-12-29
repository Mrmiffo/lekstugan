class_name PuzzleGroup
extends Node2D
## One or more pieces that are stuck together and move as one.
## Its position says how far the pieces are from where they belong: two groups fit together when that's the same.

## At the edge of the board, and in the right place. It stays there.
var is_fixed := false
var pieces: Array[PuzzlePiece] = []

var _shadows: Node2D
var _faces: Node2D


class PuzzlePiece:
	var column: int
	var row: int
	var index: int
	## Where the middle of it belongs.
	var home: Vector2
	var outline: PackedVector2Array
	var is_border: bool
	var shadow: Node2D
	var face: Node2D


func _init() -> void:
	_shadows = Node2D.new()
	_faces = Node2D.new()
	add_child(_shadows)
	add_child(_faces)


## Draws a piece once. After that it's only moved.
func add_new(piece: PuzzlePiece, picture: Texture2D, board: Vector2) -> void:
	piece.shadow = Node2D.new()
	piece.shadow.position = piece.home + Vector2(5, 9)
	piece.shadow.draw.connect(func() -> void:
		piece.shadow.draw_colored_polygon(piece.outline, Color(0.2, 0.15, 0.3, 0.3)))
	piece.face = Node2D.new()
	piece.face.position = piece.home
	piece.face.draw.connect(_draw_face.bind(piece, picture, board))
	pieces.append(piece)
	_shadows.add_child(piece.shadow)
	_faces.add_child(piece.face)


static func _draw_face(piece: PuzzlePiece, picture: Texture2D, board: Vector2) -> void:
	var places := PackedVector2Array()
	for point in piece.outline:
		places.append((piece.home + point) / board)
	piece.face.draw_colored_polygon(piece.outline, Color.WHITE, places, picture)
	var around := piece.outline.duplicate()
	around.append(around[0])
	piece.face.draw_polyline(around, Color(0.16, 0.12, 0.25, 0.55), 3.0, true)


func take(other: PuzzleGroup) -> void:
	for piece in other.pieces:
		pieces.append(piece)
		piece.shadow.reparent(_shadows, false)
		piece.face.reparent(_faces, false)
	other.pieces.clear()
	other.queue_free()


func has_border() -> bool:
	return pieces.any(func(piece: PuzzlePiece) -> bool: return piece.is_border)


## The piece at this point, or null.
func piece_at(at: Vector2) -> PuzzlePiece:
	for i in range(pieces.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(at - position - pieces[i].home, pieces[i].outline):
			return pieces[i]
	return null


func fits(other: PuzzleGroup) -> bool:
	for mine in pieces:
		for its in other.pieces:
			if absi(mine.column - its.column) + absi(mine.row - its.row) == 1:
				return true
	return false


func flash() -> void:
	modulate = Color(1.35, 1.35, 1.35)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.35)
