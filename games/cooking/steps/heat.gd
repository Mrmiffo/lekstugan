extends CookStep
## Turn the dial and wait for it to boil. Options: vessel, water (color), level (on the dial).

var _vessel: CookVessel
var _knob: CookKnob
var _turning := false


func start() -> void:
	_vessel = add_vessel(options["vessel"], Vector2(1230, 580))
	_vessel.contents.color = options["water"]
	_vessel.contents.level = 0.7 if options["vessel"] == "pot" else 0.35
	_vessel.contents.smooth = 0.0
	_knob = CookKnob.new()
	_knob.position = Vector2(430, 620)
	_knob.high = 9.0
	_knob.target = options["level"]
	add_child(_knob)


func press(at: Vector2) -> void:
	_turning = _knob.is_touched(at) and not _vessel.contents.hot
	if _turning:
		_knob.turn_to(at, true)


func drag(at: Vector2) -> void:
	if _turning:
		_knob.turn_to(at, false)


func release(_at: Vector2) -> void:
	if not _turning:
		return
	_turning = false
	if _knob.is_right():
		_knob.value = _knob.target
		_vessel.contents.hot = true
		Sounds.play("right")
		say(str(options["level"]), Vector2(430, 290))
		var tween := create_tween()
		tween.tween_property(_vessel.contents, "boiling", 1.0, 2.5)
		tween.tween_callback(finish)


func hint() -> PackedVector2Array:
	return [] if _vessel.contents.hot else _knob.hint()
