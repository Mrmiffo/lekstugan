class_name ShopCustomer
extends Node2D
## Somebody who has come to buy something. Stands behind the counter.

const KINDS := 4
const AT := Vector2(215, 415)
const AWAY := Vector2(-420, 415)
const HEIGHT := 640.0

var who := 1
## smile or happy.
var mood := "smile":
	set(value):
		mood = value
		_picture.texture = load("res://games/city/art/patient_%d_%s.svg" % [who, mood])

var _picture: Sprite2D
var _move: Tween


static func create(new_who: int) -> ShopCustomer:
	var customer := ShopCustomer.new()
	customer.who = new_who
	customer._picture = Sprite2D.new()
	customer.add_child(customer._picture)
	customer.mood = "smile"
	customer._picture.scale = Vector2.ONE * HEIGHT / customer._picture.texture.get_height()
	customer.position = AWAY
	return customer


func walk(to: Vector2) -> void:
	create_tween().tween_property(self, "position", to, 0.8).set_trans(Tween.TRANS_SINE)
	_hop(4, 14.0)


func hop() -> void:
	if _move == null or not _move.is_running():
		_hop(1, 34.0)


func _hop(times: int, up: float) -> void:
	_move = create_tween().set_trans(Tween.TRANS_SINE)
	for i in times:
		_move.tween_property(_picture, "position:y", -up, 0.1)
		_move.tween_property(_picture, "position:y", 0.0, 0.1)


## No, not that one. Still smiling.
func shake() -> void:
	if _move and _move.is_running():
		return
	_move = create_tween().set_trans(Tween.TRANS_SINE)
	for x: float in [-16.0, 16.0, -10.0, 0.0]:
		_move.tween_property(_picture, "position:x", x, 0.09)
