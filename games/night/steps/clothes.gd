extends NightStep
## The clothes from today in the basket, and then the pyjamas she likes best, with a nightcap.

const UNIT := 4.9
const PAL_AT := Vector2(900, 590)
const BASKET_AT := Vector2(1530, 860)
const ASIDE := Vector2(400, 590)

## Which pyjamas it's wearing. She can change her mind until the cap is on.
var chosen := 0

var _basket: Sprite2D
var _hanging: Array[Sprite2D] = []
var _choices: Dictionary[int, Thing] = {}
var _cap: Sprite2D
var _cap_thing: Thing


func room() -> String:
	return "bed"


func start() -> void:
	add_picture("window_evening", Vector2(115, 210), 290)
	add_picture("rug", Vector2(900, 1000), 170)
	add_pal(PAL_AT, UNIT)
	pal.undress()
	# In front of the animal, but behind the front of the basket.
	for part: Array in [["trousers", 14.0], ["shirt", -19.0]]:
		var piece := add_picture("%s_%s" % [look["who"], part[0]], PAL_AT + NightPal.CLOTHES * UNIT, 90 * UNIT)
		var thing := add_thing(piece, BASKET_AT, _throw.bind(piece))
		thing.middle = Vector2(0, float(part[1]) * UNIT)
		thing.grab = 190.0
		thing.reach = 330.0
	# The shirt first, it's on top.
	_things.reverse()
	_basket = add_picture("basket", BASKET_AT, 330)
	toys.append(_basket)


func _throw(piece: Sprite2D) -> void:
	Sounds.play("cloth")
	move_child(_basket, -1)
	var fall := _go_to(piece, BASKET_AT + Vector2(0, -20), 0.35)
	fall.parallel().tween_property(piece, "scale", piece.scale * 0.45, 0.35)
	fall.tween_callback(piece.queue_free)
	fall.tween_callback(func() -> void:
		Sounds.play("drop")
		touch_toy(_basket))
	pal.hop()
	if not _things.is_empty():
		return
	busy = true
	if await after(0.9):
		_show_pyjamas()


func _show_pyjamas() -> void:
	_go_to(pal, ASIDE, 0.5)
	_go_to(_basket, _basket.position + Vector2(900, 0), 0.5)
	toys.erase(_basket)
	Sounds.play("whoosh")
	var rail := add_picture("rail", Vector2(1330, 190), 75)
	pop(rail, rail.scale.x)
	for n: int in [1, 2, 3]:
		var x := 640.0 + 345.0 * n
		add_picture("hanger", Vector2(x, 262), 150)
		var piece := add_picture("pyjamas_%d" % n, Vector2(x, 480), 340)
		_hanging.append(piece)
		pop(piece, piece.scale.x)
		_offer(n)
	if await after(0.5):
		busy = false


func _offer(n: int) -> void:
	var thing := add_thing(_hanging[n - 1], ASIDE + Vector2(0, 100), _put_on.bind(n))
	thing.home = Vector2(640.0 + 345.0 * n, 480)
	thing.reach = 370.0
	thing.grab = 175.0
	_choices[n] = thing


func _put_on(n: int) -> void:
	Sounds.play("cloth")
	Sounds.play("right")
	var piece := _hanging[n - 1]
	piece.hide()
	piece.position = _choices[n].home
	if chosen:
		# Back on its hanger.
		_hanging[chosen - 1].show()
		pop(_hanging[chosen - 1], _hanging[chosen - 1].scale.x)
		_offer(chosen)
	chosen = n
	pal.wear_pyjamas(n)
	pal.mood = "happy"
	pal.hop()
	if _cap == null:
		_cap = add_picture("cap_%d" % n, Vector2(1330, 850), 240)
	else:
		remove_thing(_cap_thing)
		_cap.texture = load(NightPal.ART % ("cap_%d" % n))
	pop(_cap, 240.0 / _cap.texture.get_height())
	_cap_thing = add_thing(_cap, ASIDE + Vector2(0, -260), _crown)
	_cap_thing.reach = 330.0
	# The hand points at the cap now.
	_things.erase(_cap_thing)
	_things.push_front(_cap_thing)


func _crown() -> void:
	busy = true
	_cap.hide()
	pal.wear_cap(chosen)
	look["pyjamas"] = chosen
	Sounds.play("stamp")
	pal.hop()
	twinkle([ASIDE + Vector2(-190, -220), ASIDE + Vector2(200, -120), ASIDE + Vector2(-170, 160)])
	if await after(0.9):
		finish()
