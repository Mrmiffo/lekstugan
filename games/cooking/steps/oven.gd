extends CookStep
## Put the food in, set the heat, set the timer, wait and take it out.
## Options: food, heat (degrees), time (seconds).

enum Phase { PUT_IN, HEAT, TIME, BAKE, TAKE_OUT, DONE }

const BODY := Rect2(820, 180, 800, 800)
const WINDOW := Rect2(890, 400, 660, 440)
const INSIDE := Vector2(1220, 690)
const START := Vector2(400, 760)
const KNOB_AT := Vector2(400, 660)
## How big the food is in the oven. Flat things are seen from the side there.
const SIZES := {"cake": Vector2(0.85, 0.85), "muffins": Vector2(0.68, 0.68),
		"pizza": Vector2(0.85, 0.3), "cookies": Vector2(0.44, 0.2)}

var _phase := Phase.PUT_IN
var _food: CookFood
var _glass: Node2D
var _face: Face
var _knob: CookKnob
var _held := false
var _offset := Vector2.ZERO
var _heat := 0
var _seconds := 0.0


func start() -> void:
	dish.baked = 0.0
	_food = CookFood.create(options["food"], dish)
	_food.in_form = true
	_food.position = START
	_food.scale = SIZES[options["food"]] * 1.1
	add_child(_food)
	# Between the two numbers.
	_face = Face.create(Vector2(1238, 278), 2.0)
	add_child(_face)
	_glass = Node2D.new()
	_glass.draw.connect(_draw_glass)
	add_child(_glass)


func press(at: Vector2) -> void:
	match _phase:
		Phase.PUT_IN:
			_held = at.distance_to(_food.position) < 340.0
			_offset = _food.position - at
			_food.z_index = 5
		Phase.HEAT, Phase.TIME:
			_held = _knob != null and _knob.is_touched(at)
			if _held:
				_knob.turn_to(at, true)
				queue_redraw()
		Phase.TAKE_OUT:
			if BODY.has_point(at):
				_take_out()


func drag(at: Vector2) -> void:
	if not _held:
		return
	if _phase == Phase.PUT_IN:
		_food.position = at + _offset
		if _food.position.x > BODY.position.x + 60:
			_put_in()
	else:
		_knob.turn_to(at, false)
		queue_redraw()


func release(_at: Vector2) -> void:
	if not _held:
		return
	_held = false
	if _phase == Phase.PUT_IN:
		create_tween().tween_property(_food, "position", START, 0.3)
	elif _knob.is_right():
		_knob.value = _knob.target
		Sounds.play("right")
		splash(KNOB_AT - Vector2(0, 200), Color("52b788"), 12)
		if _phase == Phase.HEAT:
			_heat = options["heat"]
			_show_knob(Phase.TIME)
		else:
			_phase = Phase.BAKE
			_seconds = options["time"]
	queue_redraw()


func hint() -> PackedVector2Array:
	match _phase:
		Phase.PUT_IN:
			return [_food.position, INSIDE]
		Phase.HEAT, Phase.TIME:
			if _knob:
				return _knob.hint()
		Phase.TAKE_OUT:
			return [INSIDE]
	return []


func _process(delta: float) -> void:
	if _phase == Phase.TAKE_OUT:
		_glass.queue_redraw()  # The glow around the door.
	_face.mood = Face.Mood.OPEN if _phase in [Phase.PUT_IN, Phase.TAKE_OUT] else Face.Mood.SMILE
	if _phase != Phase.BAKE:
		return
	var before := ceili(_seconds)
	_seconds = maxf(_seconds - delta, 0.0)
	if ceili(_seconds) != before and _seconds > 0.0:
		Sounds.play("oven_tick")
	_knob.value = _seconds
	dish.baked = 1.0 - _seconds / float(options["time"])
	_food.queue_redraw()
	_glass.queue_redraw()
	queue_redraw()
	if _seconds == 0.0:
		_phase = Phase.TAKE_OUT
		Sounds.play("pling")
		say("Pling!", Vector2(1220, 290), 130)
		splash(Vector2(1220, 120), Color("ffd23f"), 24, 700)


func _put_in() -> void:
	_held = false
	_phase = Phase.HEAT
	Sounds.play("door")
	var tween := create_tween().set_parallel()
	tween.tween_property(_food, "position", INSIDE, 0.3)
	tween.tween_property(_food, "scale", SIZES[options["food"]] as Vector2, 0.3)
	tween.chain().tween_callback(func() -> void:
		_food.z_index = 0
		queue_redraw()
		_glass.queue_redraw()
		_show_knob(Phase.HEAT))


func _show_knob(phase: Phase) -> void:
	if _knob:
		_knob.queue_free()
	_phase = phase
	_knob = CookKnob.new()
	_knob.position = KNOB_AT
	if phase == Phase.HEAT:
		_knob.low = 50
		_knob.high = 250
		_knob.mark = 50
		_knob.value = 50
		_knob.target = options["heat"]
	else:
		_knob.high = 16
		_knob.mark = 2
		_knob.target = options["time"]
		_knob.color = Color("4cc9f0")
	add_child(_knob)
	pop(_knob, 1.0)
	queue_redraw()


func _take_out() -> void:
	Sounds.play("door")
	_phase = Phase.DONE
	_glass.queue_redraw()
	queue_redraw()
	_knob.hide()
	_food.z_index = 5
	var tween := create_tween().set_parallel()
	tween.tween_property(_food, "position", START, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_food, "scale", _food.scale * 1.2, 0.6)
	tween.chain().tween_interval(0.5)
	tween.chain().tween_callback(finish)


func _is_open() -> bool:
	return _phase in [Phase.PUT_IN, Phase.DONE]


func _draw() -> void:
	for x in [900, 1440]:
		CookArt.box(self, Rect2(x, 940, 100, 70), Color("4f9f88"), 24, 8)
	CookArt.box(self, BODY, Color("6cc9a9"), 80, 8)
	CookArt.box(self, Rect2(BODY.position + Vector2.ONE * 8, BODY.size - Vector2(34, 40)), Color("95e3c6"), 72)
	CookArt.gloss(self, CookArt.oval(Vector2(890, 250), 48, 48, PI * 1.05, PI * 1.45), 14.0, 0.8)
	CookArt.box(self, Rect2(880, 212, 680, 156), Color("fff8ea"), 50, 6)
	var heat := _heat
	if _phase == Phase.HEAT and _knob:
		heat = roundi(_knob.value)
	var time := ceili(_seconds) if _phase >= Phase.BAKE else 0
	if _phase == Phase.TIME and _knob:
		time = roundi(_knob.value)
	CookArt.text(self, "%d°" % heat, Vector2(1040, 290), 96, Color("e5383b"))
	CookArt.text(self, str(time), Vector2(1430, 290), 96, Color("2356e8"))
	CookArt.box(self, WINDOW, Color("4a3b3b").lerp(Color("ff9f43"), 0.75 if _phase in [Phase.TIME, Phase.BAKE, Phase.TAKE_OUT] else 0.15), 30, 8)
	draw_line(Vector2(WINDOW.position.x + 20, 770), Vector2(WINDOW.end.x - 20, 770), Color(0.2, 0.15, 0.15, 0.6), 8.0)
	if _phase in [Phase.HEAT, Phase.TIME] and _knob:
		# The number to turn to.
		CookArt.box(self, Rect2(270, 235, 260, 130), Color("52b788"), 36, 6)
		CookArt.text(self, "%d%s" % [_knob.target, "°" if _phase == Phase.HEAT else ""], Vector2(400, 300), 90, Color.WHITE)


func _draw_glass() -> void:
	if _is_open():
		# The door, folded down.
		CookArt.fill(_glass, [Vector2(880, 862), Vector2(1560, 862), Vector2(1610, 1000), Vector2(830, 1000)],
				Color("95e3c6"), 8.0)
		return
	CookArt.box(_glass, WINDOW, Color(1.0, 0.85, 0.6, 0.18), 30, 8)
	_glass.draw_line(Vector2(930, 520), Vector2(1030, 420), Color(1, 1, 1, 0.5), 16.0, true)
	_glass.draw_line(Vector2(930, 590), Vector2(1100, 420), Color(1, 1, 1, 0.35), 10.0, true)
	CookArt.box(_glass, Rect2(960, 880, 520, 44), Color("ff85a8"), 22, 6)
	if _phase == Phase.TAKE_OUT:
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		_glass.draw_rect(WINDOW.grow(14), Color(1, 0.85, 0.2, glow), false, 16.0)
