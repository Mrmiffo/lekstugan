class_name MeadowThing
extends RefCounted
## One movable thing in the meadow: the sun, a cloud, a plant or a butterfly.

enum Kind { SUN, CLOUD, PLANT, BUTTERFLY }

## Extra space around small things, so little fingers find them.
const REACH := 36.0

var kind: Kind
var node: Sprite2D
## Where it belongs: the root of a plant, the middle of a butterfly's round trip.
var at := Vector2.ZERO
## The sun and some of the clouds have one.
var face: Face
var size := 1.0
var speed := 0.0
var amount := 0.0
var phase := 0.0

var held := false
## A plant that was let go in the air.
var falling := false
var fall_speed := 0.0
## 1.0 normally, a bit more while held.
var grow := 1.0
## How far the wind has pushed it: sideways lean for plants, distance for the rest.
var bend := 0.0
var bend_speed := 0.0
var blown := Vector2.ZERO
var blown_speed := Vector2.ZERO


func is_touched(point: Vector2) -> bool:
	var half := node.texture.get_size() * node.scale.abs() / 2.0
	if kind == Kind.BUTTERFLY:
		# Not from the scale: the wings are almost closed half of the time.
		half = Vector2.ONE * node.texture.get_width() * size / 2.0
	var middle := node.position + node.offset * node.scale
	var rect := Rect2(middle - half, half * 2.0).grow(REACH)
	return rect.has_point(point)
