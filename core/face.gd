class_name Face
extends Node2D
## A little face that blinks and looks at her finger. Put it on anything that should feel alive.

const INK := Color("4a4063")
const CHEEK := Color(1.0, 0.56, 0.64, 0.75)
const MOUTH := Color("c9304f")
## How long it keeps looking after she has let go.
const ATTENTION := 1.5

enum Mood { SMILE, OPEN }

var mood := Mood.SMILE:
	set(value):
		if value != mood:
			mood = value
			if _mouth:
				_mouth.queue_redraw()
## Stays straight when what it sits on turns, like the sun.
var upright := false

var _size := 1.0
var _look := Vector2.ZERO
var _wanted := Vector2.ZERO
var _attention := 0.0
## Counts down to the next blink; the eyes are closed below zero.
var _blink := 1.0

## The parts are drawn once and then only moved. Drawing them again in every frame, for
## every face that follows her finger, is hundreds of shapes and too slow for a phone.
var _cheeks: Node2D
var _eyes: Node2D
var _closed_eyes: Node2D
var _mouth: Node2D


## Size 1 is about 50 pixels wide.
static func create(at: Vector2, face_size: float) -> Face:
	var face := Face.new()
	face.position = at
	face._size = face_size
	face._blink = randf_range(0.5, 4.0)
	return face


func _ready() -> void:
	_cheeks = _part(func() -> void:
		for side in [-1.0, 1.0]:
			_oval(_cheeks, Vector2(side * 22, 9), Vector2(6, 4), CHEEK))
	_eyes = _part(func() -> void:
		for side in [-1.0, 1.0]:
			_oval(_eyes, Vector2(side * 13, 0), Vector2(4.6, 6), INK)
			_oval(_eyes, Vector2(side * 13 + 1.4, -2.2), Vector2(1.8, 2.1), Color.WHITE))
	_closed_eyes = _part(func() -> void:
		for side in [-1.0, 1.0]:
			_curve(_closed_eyes, Vector2(side * 13, -1), Vector2(5, 3.4)))
	_mouth = _part(func() -> void:
		if mood == Mood.OPEN:
			_oval(_mouth, Vector2(0, 12), Vector2(6.4, 7.4), INK)
			_oval(_mouth, Vector2(0, 12), Vector2(4.4, 5.4), MOUTH)
		else:
			_curve(_mouth, Vector2(0, 7), Vector2(6.4, 5)))
	_arrange()


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or event is InputEventScreenDrag:
		var way := get_global_transform_with_canvas().affine_inverse() * (event.position as Vector2)
		_wanted = (way / 60.0 / _size).limit_length(1.0)
		_attention = ATTENTION


func _process(delta: float) -> void:
	if upright:
		global_rotation = 0.0
	_attention -= delta
	if _attention < 0.0:
		_wanted = Vector2.ZERO
	_look = _look.lerp(_wanted, 1.0 - exp(-10.0 * delta))
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.8, 5.0)
	_arrange()


func _arrange() -> void:
	# The whole face moves a little, as if the head turned.
	var at := _look * Vector2(5.0, 4.0) * _size
	_cheeks.position = at * 0.6
	_eyes.position = at
	_closed_eyes.position = at
	_mouth.position = at
	_eyes.visible = _blink >= 0.0
	_closed_eyes.visible = _blink < 0.0


func _part(paint: Callable) -> Node2D:
	var part := Node2D.new()
	part.draw.connect(paint)
	add_child(part)
	return part


## The size is in the drawing, not in the node's scale: that keeps the edges smooth.
func _oval(on: Node2D, at: Vector2, half: Vector2, color: Color) -> void:
	on.draw_set_transform(at * _size, 0.0, Vector2(1.0, half.y / half.x))
	on.draw_circle(Vector2.ZERO, half.x * _size, color, true, -1.0, true)
	on.draw_set_transform(Vector2.ZERO)


## A smile, or a closed eye.
func _curve(on: Node2D, at: Vector2, half: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 17:
		points.append((at + Vector2.from_angle(lerpf(0.15, PI - 0.15, i / 16.0)) * half) * _size)
	on.draw_polyline(points, INK, 3.2 * _size, true)
	for end in [points[0], points[-1]]:
		on.draw_circle(end, 1.6 * _size, INK, true, -1.0, true)
