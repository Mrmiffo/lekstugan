class_name NightStep
extends CookStep
## One part of getting ready for bed. What there is to do comes one thing at a time, and is one of these:
##   add_thing()   something to drag to where it belongs. Dropped anywhere else, it just goes back.
##   add_spot()    something to tap
##   add_rubbing() something to rub with until all is clean
## The helping hand shows whichever it is.


class Thing:
	var node: Node2D
	var home: Vector2
	var target: Vector2
	var reach := 280.0
	## How far from its middle she can take hold of it, and where that middle is.
	var grab := 170.0
	var middle := Vector2.ZERO
	var action: Callable

	func at() -> Vector2:
		return node.position + middle


## Which animal it is, and what it wears.
var look: Dictionary
## How dark it is, from 0 to 1.
var darkness := 0.0
## Things that aren't needed right now, but jump when she touches them.
var toys: Array[Node2D] = []
var pal: NightPal
## True while something happens that she has to wait for.
var busy := false

var _things: Array[Thing] = []
var _held: Thing
var _spot_at := Vector2.ZERO
var _spot_reach := 0.0
var _spot_action := Callable()
var _tool: Node2D
var _marks: Array[Node2D] = []
var _rub_reach := 0.0
var _rubbed := Callable()
var _all_clean := Callable()
var _tool_home := Vector2.ZERO
var _tool_held := false
var _offset := Vector2.ZERO
var _flowing := ""
var _flow_left := 0.0


## "bath" or "bed".
func room() -> String:
	return "bath"


func add_picture(art: String, at: Vector2, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(NightPal.ART % art)
	sprite.position = at
	sprite.scale = Vector2.ONE * height / sprite.texture.get_height()
	add_child(sprite)
	return sprite


func add_toy(art: String, at: Vector2, height: float) -> Sprite2D:
	var toy := add_picture(art, at, height)
	if art == "duck":
		toy.set_meta("sound", "quack")
	toys.append(toy)
	return toy


func add_pal(at: Vector2, unit: float) -> NightPal:
	pal = NightPal.create(look["who"], unit)
	pal.position = at
	if look.get("pyjamas", 0):
		pal.wear_pyjamas(look["pyjamas"])
		pal.wear_cap(look["pyjamas"])
	add_child(pal)
	return pal


# --- What there is to do ---

func add_thing(node: Node2D, target: Vector2, action: Callable) -> Thing:
	var thing := Thing.new()
	thing.node = node
	thing.home = node.position
	thing.target = target
	thing.action = action
	_things.append(thing)
	return thing


func remove_thing(thing: Thing) -> void:
	_things.erase(thing)


func clear_things() -> void:
	_things.clear()


func add_spot(at: Vector2, reach: float, action: Callable) -> void:
	_spot_at = at
	_spot_reach = reach
	_spot_action = action


## Rubbing with the tool takes away the marks. Then it calls rubbed(mark) for each, and all_clean().
func add_rubbing(tool: Node2D, marks: Array[Node2D], reach: float, much: float, rubbed: Callable, all_clean: Callable) -> void:
	_tool = tool
	_tool_home = tool.position
	_marks = marks
	_rub_reach = reach
	_rubbed = rubbed
	_all_clean = all_clean
	for mark in marks:
		mark.set_meta("much", much)
		mark.set_meta("left", much)


## Called for every bit of rubbing.
func rubbing(_at: Vector2, _is_on_mark: bool) -> void:
	pass


# --- Fingers ---

func press(at: Vector2) -> void:
	if busy:
		return
	if _tool:
		# By the handle, or anywhere: then it comes to her finger.
		_offset = _tool.position - at
		if not Rect2(_tool.position + Vector2(-120, -130), Vector2(720, 260)).has_point(at):
			if _touch_toy_at(at):
				return
			_offset = Vector2.ZERO
		_tool_held = true
		_tool.z_index = 10
		Sounds.play("pop")
		drag(at)
		return
	var best := INF
	for thing in _things:
		var away := at.distance_to(thing.at())
		if away < thing.grab and away < best:
			best = away
			_held = thing
	if _held:
		_offset = _held.node.position - at
		_held.node.z_index = 10
		Sounds.play("pop")
		return
	if _spot_action.is_valid() and at.distance_to(_spot_at) < _spot_reach:
		var action := _spot_action
		_spot_action = Callable()
		action.call()
		return
	if _touch_toy_at(at):
		return
	if pal and pal.visible and at.distance_to(pal.position) < pal.scale.y * 70.0:
		pal.hop()
		Sounds.play("pop", 1.2)


func _touch_toy_at(at: Vector2) -> bool:
	for toy in toys:
		if toy.visible and at.distance_to(toy.position) < 130.0:
			touch_toy(toy)
			return true
	return false


func touch_toy(toy: Node2D) -> void:
	if not toy.has_meta("size"):
		toy.set_meta("size", toy.scale.x)
	if toy.has_meta("sound"):
		Sounds.play(toy.get_meta("sound"))
	else:
		Sounds.play("pop", 1.3)
	pop(toy, toy.get_meta("size"))


func drag(at: Vector2) -> void:
	if _tool_held:
		_rub(at + _offset)
	elif _held:
		_held.node.position = at + _offset


func _rub(to: Vector2) -> void:
	var from := _tool.position
	_tool.position = to
	var moved := from.distance_to(to)
	var is_on := false
	for mark: Node2D in _marks.duplicate():
		if mark.position.distance_to(Geometry2D.get_closest_point_to_segment(mark.position, from, to)) > _rub_reach:
			continue
		is_on = true
		var left: float = mark.get_meta("left") - minf(moved, 90.0)
		mark.set_meta("left", left)
		mark.modulate.a = clampf(left / float(mark.get_meta("much")) * 0.7 + 0.3, 0.0, 1.0)
		if left <= 0.0:
			_marks.erase(mark)
			_rubbed.call(mark)
	if moved > 2.0:
		rubbing(to, is_on)
	if _marks.is_empty():
		var tool := _tool
		_tool = null
		_tool_held = false
		_go_to(tool, _tool_home)
		_all_clean.call()


func release(_at: Vector2) -> void:
	if _tool_held:
		_tool_held = false
		return
	if _held == null:
		return
	var thing := _held
	_held = null
	thing.node.z_index = 0
	if thing.at().distance_to(thing.target) < thing.reach:
		_things.erase(thing)
		thing.action.call()
	else:
		Sounds.play("drop")
		_go_to(thing.node, thing.home)


func _go_to(node: Node2D, to: Vector2, seconds := 0.35) -> Tween:
	node.z_index = 0
	var tween := node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position", to, seconds)
	return tween


func hint() -> PackedVector2Array:
	if busy:
		return []
	if _tool:
		var mark := _marks[0].position
		return [_tool.position, mark, mark + Vector2(110, 0), mark - Vector2(110, 0), mark + Vector2(110, 0), mark]
	if not _things.is_empty():
		return [_things[0].at(), _things[0].target]
	if _spot_action.is_valid():
		return [_spot_at]
	return []


# --- Small parts ---

## False when she has left in the meantime.
func after(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and not is_done


## Something that goes on sounding for a while.
func flow(loop: String, seconds: float) -> void:
	_flowing = loop
	_flow_left = seconds


func _process(delta: float) -> void:
	if _flow_left > 0.0:
		_flow_left -= delta
		Sounds.hold(_flowing, 0.8)


func fade_away(node: Node2D, seconds := 0.35) -> void:
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, seconds)
	tween.tween_callback(node.queue_free)


## White bubbles that stay until they are rinsed off.
func add_foam(at: Vector2, foam: Array[Node2D], most: int) -> void:
	if foam.size() >= most:
		return
	var bubble := add_picture("foam", at, 1.0)
	bubble.z_index = 2
	foam.append(bubble)
	pop(bubble, randf_range(60.0, 115.0) / bubble.texture.get_height())


func twinkle(places: Array[Vector2]) -> void:
	Sounds.play("sparkle")
	for at in places:
		var star := Sprite2D.new()
		star.texture = CookArt.texture("spark")
		star.position = at
		star.z_index = 12
		star.scale = Vector2.ZERO
		star.modulate = Color("ffe45c")
		add_child(star)
		var tween := star.create_tween().set_trans(Tween.TRANS_SINE)
		tween.tween_interval(randf() * 0.25)
		tween.tween_property(star, "scale", Vector2.ONE * 1.9, 0.25)
		tween.parallel().tween_property(star, "rotation", 0.9, 0.5)
		tween.tween_property(star, "scale", Vector2.ZERO, 0.3)
		tween.tween_callback(star.queue_free)
