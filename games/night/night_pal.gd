class_name NightPal
extends Node2D
## The animal that's going to bed. Put together from layers that all fit each other, so that anybody can wear
## anything. The picture is 128 x 176, and the middle of it is here.

const ART := "res://games/night/art/%s.svg"
const NAMES: Dictionary[String, String] = {"bear": "Björn", "rabbit": "Kanin", "cat": "Katt"}
const MIDDLE := Vector2(64, 88)
## Where the middle of all clothes is.
const CLOTHES := Vector2(0, 33)
const CAP := Vector2(3, -64)
const CAP_WIDE := 58.0

var who := "bear"
## smile, happy, sleep or yawn.
var mood := "smile":
	set(value):
		mood = value
		_head.texture = load(ART % (who + "_" + mood))
var shirt: Sprite2D
var trousers: Sprite2D

var _head: Sprite2D
var _pyjamas: Sprite2D
var _cap: Sprite2D
var _hop: Tween


## Unit is the number of pixels for each unit of the drawing.
static func create(new_who: String, unit: float) -> NightPal:
	var pal := NightPal.new()
	pal.who = new_who
	pal.scale = Vector2.ONE * unit
	pal._layer(new_who + "_body")
	pal.trousers = pal._layer(new_who + "_trousers", CLOTHES)
	pal.shirt = pal._layer(new_who + "_shirt", CLOTHES)
	pal._pyjamas = pal._layer("", CLOTHES)
	pal._head = pal._layer(new_who + "_smile")
	pal._cap = pal._layer("", CAP)
	return pal


func _layer(art: String, at := Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	if art:
		sprite.texture = load(ART % art)
	sprite.position = at
	sprite.scale = Vector2.ONE / 5.0
	add_child(sprite)
	return sprite


func undress() -> void:
	shirt.hide()
	trousers.hide()


func wear_pyjamas(number: int) -> void:
	undress()
	_pyjamas.texture = load(ART % ("pyjamas_%d" % number)) if number else null


func wear_cap(number: int) -> void:
	_cap.texture = load(ART % ("cap_%d" % number))
	_cap.scale = Vector2.ONE * CAP_WIDE / _cap.texture.get_width()


func has_cap() -> bool:
	return _cap.texture != null


## A little jump, when she touches it.
func hop() -> void:
	if _hop and _hop.is_running():
		return
	for layer: Node2D in get_children():
		if not layer.has_meta("y"):
			layer.set_meta("y", layer.position.y)
	_hop = create_tween()
	for up: float in [-9.0, 0.0]:
		for layer: Node2D in get_children():
			var step := _hop.parallel() if layer.get_index() else _hop
			step.tween_property(layer, "position:y", float(layer.get_meta("y")) + up, 0.14).set_trans(Tween.TRANS_SINE)
