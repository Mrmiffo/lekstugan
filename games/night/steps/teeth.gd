extends NightStep
## Toothpaste on the brush, brush all the teeth, and rinse.

const FACE_AT := Vector2(790, 545)
## Pixels for each unit of the face, which is 200 x 180, with 40 more above for the ears.
const UNIT := 5.4
const BRUSH_AT := Vector2(1310, 850)
const MOUTH := Vector2(100, 132)

var foam: Array[Node2D] = []
var dirt: Array[Node2D] = []

var _face: Sprite2D
var _brush: Node2D
var _paste: Sprite2D
var _tube: Sprite2D
var _glass: Sprite2D


func start() -> void:
	_face = add_picture(look["who"] + "_open", FACE_AT - Vector2(0, 20) * UNIT, 220 * UNIT)
	# Upper and lower teeth. Everything lands on another tooth each time.
	var teeth: Array[Vector2] = []
	for i in 5:
		teeth.append(Vector2(62 + 19 * i, 124))
		if i in [1, 2, 3]:
			teeth.append(Vector2(62 + 19 * i, 147))
	teeth.shuffle()
	for i in 8:
		var spot := add_picture("dirt_%d" % (i % 3 + 1), on_face(teeth[i]), randf_range(84, 98))
		spot.rotation = randf_range(-0.5, 0.5)
		dirt.append(spot)
	_tube = add_picture("tube", Vector2(1480, 380), 370)
	_glass = add_picture("glass", Vector2(1730, 420), 310)
	toys.append(_glass)
	_brush = Node2D.new()
	_brush.position = BRUSH_AT
	add_child(_brush)
	var stick := add_picture("toothbrush", Vector2.ZERO, 125)
	stick.reparent(_brush, false)
	# The bristles are where the brush is.
	stick.position = (Vector2(120, 24) - Vector2(43, 16)) * 125.0 / 48.0
	_paste = add_picture("paste", Vector2(0, -40), 70)
	_paste.reparent(_brush, false)
	_paste.hide()
	add_thing(_tube, BRUSH_AT, _squeeze)


func on_face(at: Vector2) -> Vector2:
	return FACE_AT + (at - Vector2(100, 90)) * UNIT


func _squeeze() -> void:
	busy = true
	_go_to(_tube, BRUSH_AT + Vector2(0, -265), 0.2)
	if not await after(0.3):
		return
	Sounds.play("squeeze")
	_paste.show()
	pop(_paste, _paste.scale.x)
	var press_it := _tube.create_tween()
	var full := _tube.scale
	press_it.tween_property(_tube, "scale", full * Vector2(0.85, 1.04), 0.15)
	press_it.tween_property(_tube, "scale", full, 0.2)
	if not await after(0.5):
		return
	_go_to(_tube, Vector2(1480, 380))
	toys.append(_tube)
	busy = false
	add_rubbing(_brush, dirt, 80.0, 280.0, _clean, _rinse)


func rubbing(at: Vector2, is_on_mark: bool) -> void:
	var mouth := Rect2(on_face(Vector2(52, 108)), Vector2(96, 48) * UNIT)
	if not is_on_mark and not mouth.has_point(at):
		return
	Sounds.hold("brush", 0.9)
	_paste.modulate.a = maxf(_paste.modulate.a - 0.004, 0.0)
	if randf() < 0.22:
		var bubble := at + Vector2(randf_range(-70, 70), randf_range(-50, 60))
		add_foam(bubble.clamp(mouth.position, mouth.end), foam, 26)


func _clean(spot: Node2D) -> void:
	Sounds.play("plop", 1.3)
	add_foam(spot.position, foam, 40)
	fade_away(spot, 0.2)


func _rinse() -> void:
	_paste.hide()
	Sounds.play("right")
	toys.erase(_glass)
	add_thing(_glass, on_face(MOUTH), _drink).reach = 360.0


func _drink() -> void:
	busy = true
	_go_to(_glass, on_face(MOUTH) + Vector2(250, 20), 0.25)
	_glass.z_index = 5
	var tip := _glass.create_tween()
	tip.tween_property(_glass, "rotation", -0.9, 0.35)
	Sounds.play("slurp")
	if not await after(0.55):
		return
	flow("bubble", 1.1)
	_face.texture = load(NightPal.ART % (look["who"] + "_rinse"))
	var wobble := _face.create_tween()
	for side: float in [0.035, -0.035, 0.035, -0.035, 0.0]:
		wobble.tween_property(_face, "rotation", side, 0.2).set_trans(Tween.TRANS_SINE)
	for bubble in foam:
		fade_away(bubble, randf_range(0.1, 0.4))
	foam.clear()
	if not await after(1.1):
		return
	_glass.create_tween().tween_property(_glass, "rotation", 0.0, 0.3)
	_go_to(_glass, Vector2(1730, 420))
	_face.texture = load(NightPal.ART % (look["who"] + "_grin"))
	twinkle([on_face(Vector2(68, 122)), on_face(Vector2(102, 140)), on_face(Vector2(136, 120))])
	if await after(1.0):
		finish()
