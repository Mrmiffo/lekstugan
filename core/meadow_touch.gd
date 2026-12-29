class_name MeadowTouch
extends Node
## Turns fingers into play in the meadow: hold still to pick something up, swipe to blow wind.

const HOLD_TIME := 0.25
## A finger that has moved this far is swiping, not holding (about 3 mm).
const SWIPE_DISTANCE := 48.0
const GUST_EVERY := 140.0


class Finger:
	var start: Vector2
	var at: Vector2
	var time := 0.0
	var swiping := false
	var thing: MeadowThing
	var offset: Vector2
	var gust_at: Vector2
	var gust_time := 0.0


var _fingers: Dictionary[int, Finger] = {}


func _process(delta: float) -> void:
	for finger: Finger in _fingers.values():
		finger.time += delta
		if finger.thing:
			if finger.thing.kind == MeadowThing.Kind.BUTTERFLY:
				# Lift it out from under the finger, or she can't see it.
				finger.offset = finger.offset.lerp(Vector2(0, -90), 1.0 - exp(-8.0 * delta))
			Meadow.move(finger.thing, finger.at + finger.offset)
		elif not finger.swiping and finger.time >= HOLD_TIME:
			var thing: MeadowThing = Meadow.thing_at(finger.at)
			if thing:
				finger.thing = thing
				finger.offset = thing.node.position - finger.at
				Meadow.pick_up(thing)
				Sounds.play("pop")


func _exit_tree() -> void:
	let_go()


func let_go() -> void:
	for index: int in _fingers.keys():
		_release(index)


func press(index: int, at: Vector2) -> void:
	_release(index)
	var finger := Finger.new()
	finger.start = at
	finger.at = at
	finger.gust_at = at
	_fingers[index] = finger


func release(index: int, at: Vector2) -> void:
	drag(index, at)
	_release(index)


func drag(index: int, at: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger := _fingers[index]
	finger.at = at
	if finger.thing:
		return
	if not finger.swiping and at.distance_to(finger.start) > SWIPE_DISTANCE:
		finger.swiping = true
	var moved := at - finger.gust_at
	if finger.swiping and moved.length() >= GUST_EVERY:
		Sounds.play("whoosh")
		Meadow.blow(at, moved / maxf(finger.time - finger.gust_time, 0.016))
		finger.gust_at = at
		finger.gust_time = finger.time


func _release(index: int) -> void:
	if _fingers.has(index):
		if _fingers[index].thing:
			Meadow.drop(_fingers[index].thing)
			if not _fingers[index].thing.falling:
				Sounds.play("drop")
		_fingers.erase(index)
