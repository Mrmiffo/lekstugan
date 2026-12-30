extends NightStep
## Soap on the paws until all the little germs have let go, then water, and the towel.

const PAWS_AT := Vector2(960, 790)
const UNIT := 3.9
const SPOUT := Vector2(960, 395)

var foam: Array[Node2D] = []
var germs: Array[Node2D] = []

var _soap: Sprite2D
var _towel: Sprite2D
var _rack: Sprite2D
var _paws: Sprite2D


func start() -> void:
	add_picture("mirror", Vector2(1330, 250), 380)
	add_picture("faucet", SPOUT + Vector2(-180, -5), 460)
	add_picture("basin", Vector2(960, 850), 560)
	add_toy("duck", Vector2(1370, 560), 170)
	# The rack stays on the wall when she takes the towel.
	_rack = add_picture("towel_rack", Vector2(270, 400), 480)
	_towel = add_picture("towel", _rack.position, 480)
	toys.append(_towel)
	_paws = add_picture(look["who"] + "_paws", PAWS_AT, 170 * UNIT)
	for i in 6:
		var side := -1.0 if i % 2 else 1.0
		var on_paw: Vector2 = [Vector2(-42, -85), Vector2(48, -20), Vector2(-30, 62)][i / 2] * Vector2(side, 1.0)
		var germ := add_picture("germ_%d" % (i % 3 + 1), paw(side) + on_paw, 125)
		germs.append(germ)
		var wiggle := germ.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		wiggle.tween_property(germ, "rotation", 0.22, randf_range(0.35, 0.5))
		wiggle.tween_property(germ, "rotation", -0.22, randf_range(0.35, 0.5))
	_soap = add_picture("soap", Vector2(1650, 800), 230)
	add_rubbing(_soap, germs, 115.0, 240.0, _let_go, _rinse)


## The middle of a paw: -1 is the left one.
func paw(side: float) -> Vector2:
	return PAWS_AT + Vector2(side * 60.0, -30.0) * UNIT


func rubbing(at: Vector2, is_on_mark: bool) -> void:
	if not is_on_mark and at.distance_to(paw(-1.0)) > 190.0 and at.distance_to(paw(1.0)) > 190.0:
		return
	Sounds.hold("brush", 0.6)
	if randf() < 0.25:
		add_foam(at + Vector2(randf_range(-90, 90), randf_range(-70, 80)), foam, 26)


## Bye bye!
func _let_go(germ: Node2D) -> void:
	Sounds.play("plop", 1.4)
	add_foam(germ.position, foam, 40)
	germ.z_index = 11
	var away := germ.create_tween().set_parallel()
	away.tween_property(germ, "position", germ.position + Vector2(randf_range(-350, 350), -750), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	away.tween_property(germ, "scale", germ.scale * 0.3, 0.8)
	away.chain().tween_callback(germ.queue_free)


func _rinse() -> void:
	Sounds.play("right")
	toys.append(_soap)
	add_spot(SPOUT + Vector2(-150, -10), 330.0, _pour)


func _pour() -> void:
	busy = true
	Sounds.play("click")
	flow("pour", 1.7)
	var water := CPUParticles2D.new()
	water.position = SPOUT + Vector2(0, 10)
	water.texture = load(NightPal.ART % "drop")
	water.amount = 60
	water.lifetime = 0.45
	water.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	water.emission_rect_extents = Vector2(16, 4)
	water.direction = Vector2.DOWN
	water.spread = 14.0
	water.gravity = Vector2(0, 1100)
	water.initial_velocity_min = 380.0
	water.initial_velocity_max = 520.0
	water.scale_amount_min = 0.6
	water.scale_amount_max = 1.0
	water.z_index = 4
	add_child(water)
	for bubble in foam:
		var fall := bubble.create_tween().set_parallel()
		fall.tween_interval(0.2)
		fall.chain().tween_property(bubble, "position:y", bubble.position.y + 160, randf_range(0.6, 1.2))
	for bubble in foam:
		fade_away(bubble, randf_range(0.7, 1.4))
	foam.clear()
	if not await after(1.6):
		return
	water.emitting = false
	if not await after(0.4):
		return
	busy = false
	toys.erase(_towel)
	var thing := add_thing(_towel, PAWS_AT + Vector2(0, -80), _dry)
	thing.grab = 260.0
	thing.reach = 380.0


func _dry() -> void:
	busy = true
	_go_to(_towel, PAWS_AT + Vector2(0, -90), 0.2)
	_towel.z_index = 6
	for side: float in [-70.0, 70.0, -70.0]:
		Sounds.play("cloth")
		_towel.create_tween().tween_property(_towel, "position:x", PAWS_AT.x + side, 0.25).set_trans(Tween.TRANS_SINE)
		if not await after(0.3):
			return
	_go_to(_towel, _rack.position)
	twinkle([paw(-1.0), paw(1.0)])
	if await after(0.8):
		finish()
