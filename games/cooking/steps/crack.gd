extends CookStep
## Tap the egg until it breaks into the bowl. Options: count.

const TAPS := 3
const EGG_AT := Vector2(960, 330)
const EGG_HEIGHT := 300.0

var _bowl: CookVessel
var _spare: Array[Sprite2D] = []
var _egg: Sprite2D
var _taps := 0


func start() -> void:
	_bowl = add_vessel("bowl", Vector2(960, 640))
	for i: int in options["count"]:
		_spare.append(add_picture("egg", Vector2(300 + i * 190, 830), 210))
	_next_egg()


func press(at: Vector2) -> void:
	if _egg == null or at.distance_to(EGG_AT) > 280.0:
		return
	_taps += 1
	splash(EGG_AT, Color("ffe8cc"), 6, 260)
	if _taps == TAPS:
		_break_egg()
		return
	Sounds.play("egg_tap")
	_egg.queue_redraw()
	var tween := _egg.create_tween()
	for turn in [0.16, -0.14, 0.08, 0.0]:
		tween.tween_property(_egg, "rotation", turn, 0.06)


func hint() -> PackedVector2Array:
	return [EGG_AT] if _egg else []


func _next_egg() -> void:
	_taps = 0
	var egg := _spare.pop_back() as Sprite2D
	var tween := create_tween().set_parallel()
	tween.tween_property(egg, "position", EGG_AT, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(egg, "scale", Vector2.ONE * EGG_HEIGHT / egg.texture.get_height(), 0.4)
	tween.chain().tween_callback(func() -> void:
		_egg = egg
		egg.draw.connect(_draw_cracks.bind(egg)))


func _draw_cracks(egg: Sprite2D) -> void:
	# In the picture's own measure: 320 pixels high.
	var line := PackedVector2Array()
	for i in 1 + 4 * _taps:
		line.append(Vector2(-105 + i * 26, -8 if i % 2 else 22))
	if line.size() > 1:
		egg.draw_polyline(line, CookArt.INK, 8.0, true)


func _break_egg() -> void:
	Sounds.play("egg_crack")
	_egg.queue_free()
	_egg = null
	var yolk := add_picture("yolk", EGG_AT, 190)
	var fall := create_tween()
	fall.tween_property(yolk, "position", Vector2(960, 640), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(func() -> void:
		yolk.queue_free()
		Sounds.play("plop")
		_bowl.contents.add(Color("fff1c2"), "yolk", 1)
		var lump: Dictionary = _bowl.contents.lumps.back()
		lump["color"] = Color("ffb703")
		lump["at"] = lump["at"] * 0.7
		splash(Vector2(960, 620), Color("fff1c2"), 10, 380)
		say("Ägg", Vector2(960, 420)))
	for side in [["shell_top", Vector2(-190, -60), -0.9], ["shell_bottom", Vector2(190, -20), 0.9]]:
		var shell := add_picture(side[0], EGG_AT, EGG_HEIGHT)
		var tween := create_tween().set_parallel()
		tween.tween_property(shell, "position", EGG_AT + side[1], 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(shell, "rotation", side[2], 0.4)
		tween.tween_property(shell, "modulate:a", 0.0, 0.3).set_delay(0.6)
		tween.chain().tween_callback(shell.queue_free)
	var after := create_tween()
	after.tween_interval(1.1)
	after.tween_callback(finish if _spare.is_empty() else _next_egg)
