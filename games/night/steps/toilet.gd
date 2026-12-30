extends NightStep
## Up with the lid, sit down, paper, and flush.

const AT := Vector2(1010, 600)
const UNIT := 4.15
const PAL_UNIT := 4.3
const PAL_AT := Vector2(370, 640)
## Hips on the seat.
const SEAT := Vector2(1010, 518)
const WATER := Vector2(1010, 704)
const ROLL_AT := Vector2(1480, 430)

var _toilet: Sprite2D
var _button: Sprite2D
var _sheet: Sprite2D


func start() -> void:
	add_picture("rug", Vector2(1010, 985), 150)
	_toilet = add_picture("toilet_closed", AT, 200 * UNIT)
	_button = add_picture("flush", Vector2(1010, 238), 90)
	# Comes out from behind the roll.
	_sheet = add_picture("sheet", ROLL_AT + Vector2(0, 90), 250)
	_sheet.hide()
	toys.append(add_picture("roll", ROLL_AT, 230))
	add_toy("duck", Vector2(1700, 900), 200)
	add_pal(PAL_AT, PAL_UNIT)
	add_spot(AT + Vector2(0, 50), 380.0, _open)


func _open() -> void:
	_toilet.texture = load(NightPal.ART % "toilet_open")
	Sounds.play("door")
	var thing := add_thing(pal, AT, _sit)
	thing.grab = 330.0
	thing.reach = 360.0


func _sit() -> void:
	busy = true
	pal.trousers.hide()
	_go_to(pal, SEAT)
	Sounds.play("cloth")
	if not await after(0.6):
		return
	pal.mood = "happy"
	flow("pour", 1.5)
	if not await after(1.8):
		return
	Sounds.play("plop")
	pal.hop()
	if not await after(0.7):
		return
	pal.mood = "smile"
	Sounds.play("paper")
	_sheet.show()
	_sheet.create_tween().tween_property(_sheet, "position:y", ROLL_AT.y + 190, 0.4)
	if not await after(0.45):
		return
	busy = false
	var thing := add_thing(_sheet, SEAT + Vector2(0, 100), _wipe)
	thing.reach = 330.0
	thing.grab = 230.0


func _wipe() -> void:
	busy = true
	Sounds.play("paper")
	var away := _go_to(_sheet, WATER, 0.4)
	away.parallel().tween_property(_sheet, "scale", _sheet.scale * 0.25, 0.4)
	away.tween_callback(_sheet.hide)
	if not await after(0.5):
		return
	_go_to(pal, PAL_AT, 0.45)
	Sounds.play("pop")
	if not await after(0.45):
		return
	pal.trousers.show()
	Sounds.play("cloth")
	busy = false
	# Anywhere on the toilet will do, but the button is where the hand points.
	add_spot(_button.position + Vector2(0, 60), 330.0, _flush)
	var beat := _button.create_tween().set_loops(20).set_trans(Tween.TRANS_SINE)
	var full := _button.scale
	beat.tween_property(_button, "scale", full * 1.2, 0.35)
	beat.tween_property(_button, "scale", full, 0.35)
	_button.set_meta("beat", beat)


func hint() -> PackedVector2Array:
	var path := super()
	return PackedVector2Array([_button.position]) if path.size() == 1 and _button.has_meta("beat") else path


func _flush() -> void:
	busy = true
	(_button.get_meta("beat") as Tween).kill()
	Sounds.play("click")
	Sounds.play("flush")
	var swirl := add_picture("swirl", WATER, 85)
	var turn := swirl.create_tween()
	for i in 4:
		turn.tween_property(swirl, "scale:x", -swirl.scale.x if i % 2 == 0 else swirl.scale.x, 0.35)
	turn.tween_property(swirl, "scale", Vector2.ZERO, 0.3)
	if not await after(1.8):
		return
	_toilet.texture = load(NightPal.ART % "toilet_closed")
	Sounds.play("door")
	pal.mood = "happy"
	if await after(0.5):
		finish()
