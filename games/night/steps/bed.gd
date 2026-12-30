extends NightStep
## Into bed, up with the blanket, somebody to cuddle, and out with the light.
## The lamp can be turned on again, for those who are a bit afraid of the dark.

const BED_AT := Vector2(960, 555)
const PAL_UNIT := 4.1
const LYING := Vector2(960, 590)
## Where the foot of the blanket is, how far up it reaches, and how much of it is up at first.
const BLANKET_FOOT := Vector2(960, 1000)
const BLANKET_HIGH := 400.0
const FOLDED := 0.5
const LAMP_AT := Vector2(1600, 560)
const TOYS := ["teddy", "toy_dino", "toy_octopus"]
const STARS := [Vector2(150, 150), Vector2(330, 90), Vector2(480, 230), Vector2(110, 470), Vector2(400, 480), Vector2(190, 760),
		Vector2(1365, 130), Vector2(1420, 430), Vector2(1810, 480), Vector2(1840, 90), Vector2(1830, 720)]
## The night is over when she hasn't touched anything for this long.
const SLEEP := 6.5
## How dark it is with the lamp on, compared to without.
const COSY := 0.6

var blanket_up := FOLDED:
	set(value):
		blanket_up = value
		_blanket.scale.y = BLANKET_HIGH * value / 504.0
var is_asleep := false
var is_lamp_on := true

var _blanket: Node2D
var _pulling := false
var _may_pull := false
var _window: Sprite2D
var _lamp: Sprite2D
var _shelf: Array[Node2D] = []
var _glow: Sprite2D
var _dimming: Tween
var _night_left := SLEEP


func room() -> String:
	return "bed"


func start() -> void:
	_window = add_picture("window_evening", Vector2(1600, 215), 350)
	add_picture("bed", BED_AT, 960)
	add_pal(Vector2(280, 640), PAL_UNIT)
	_blanket = Node2D.new()
	_blanket.position = BLANKET_FOOT
	_blanket.z_index = 1
	add_child(_blanket)
	var cover := add_picture("blanket", Vector2(0, -252), 504)
	cover.reparent(_blanket, false)
	_blanket.scale.x = 740.0 / cover.texture.get_width()
	blanket_up = FOLDED
	add_picture("bed_foot", Vector2(960, 985), 200).z_index = 2
	add_picture("table", Vector2(1600, 870), 340)
	_lamp = add_picture("lamp_on", LAMP_AT, 340)
	toys.append(_lamp)
	var thing := add_thing(pal, BED_AT, _lie_down)
	thing.grab = 330.0
	thing.reach = 420.0


func _lie_down() -> void:
	busy = true
	_go_to(pal, LYING)
	Sounds.play("cloth")
	if not await after(0.5):
		return
	pal.mood = "happy"
	busy = false
	_may_pull = true


# --- The blanket: up with her finger, and it stays where she lets go ---

func press(at: Vector2) -> void:
	if _may_pull and not busy and absf(at.x - BLANKET_FOOT.x) < 420.0 and at.y > 560.0:
		_pulling = true
		Sounds.play("pop")
		return
	super(at)


func drag(at: Vector2) -> void:
	if not _pulling:
		super(at)
		return
	var up := clampf((BLANKET_FOOT.y - at.y + 40.0) / BLANKET_HIGH, FOLDED, 1.0)
	if up > blanket_up + 0.01:
		Sounds.hold("scribble", 0.35)
	blanket_up = maxf(up, blanket_up)
	if blanket_up > 0.93:
		_pulling = false
		_may_pull = false
		_tucked_in()


func release(at: Vector2) -> void:
	_pulling = false
	super(at)


func _hint_to_bed() -> PackedVector2Array:
	if _may_pull and not busy:
		return [Vector2(960, BLANKET_FOOT.y - BLANKET_HIGH * blanket_up + 30.0), Vector2(960, 610)]
	return super.hint()


func _tucked_in() -> void:
	busy = true
	create_tween().tween_property(self, "blanket_up", 1.0, 0.15)
	Sounds.play("right")
	for i in TOYS.size():
		var at := Vector2(270, 230 + 300 * i)
		var plank := add_picture("shelf", at + Vector2(0, 128), 48)
		_shelf.append(plank)
		pop(plank, plank.scale.x)
		var toy := _toy(TOYS[i], at, 220)
		pop(toy, toy.scale.x)
		var thing := add_thing(toy, BED_AT + Vector2(0, 60), _cuddle.bind(toy))
		thing.reach = 430.0
	if await after(0.4):
		busy = false


## The teddy lives in the ambulance, but it has a night off.
func _toy(art: String, at: Vector2, height: float) -> Sprite2D:
	var toy := add_picture("toy_dino", at, height)
	if art == "teddy":
		toy.texture = load("res://games/city/art/teddy.svg")
	else:
		toy.texture = load(NightPal.ART % art)
	toy.scale = Vector2.ONE * height / toy.texture.get_height()
	return toy


func _cuddle(toy: Sprite2D) -> void:
	busy = true
	# The others stay on their shelves.
	for thing in _things:
		toys.append(thing.node)
	clear_things()
	Sounds.play("stamp")
	_go_to(toy, Vector2(1175, 625))
	toy.z_index = 3
	if not await after(0.6):
		return
	pal.mood = "yawn"
	Sounds.play("yawn")
	if not await after(1.4):
		return
	pal.mood = "happy"
	busy = false
	toys.erase(_lamp)
	add_spot(LAMP_AT, 260.0, _light_out)


func _light_out() -> void:
	busy = true
	_window.texture = load(NightPal.ART % "window_night")
	pal.mood = "sleep"
	is_asleep = true
	_add_glow()
	_set_lamp(false)
	# These shine in the dark. The moon is up in the sky, inside one of the panes.
	add_picture("moon", _window.position + Vector2(66, -66), 96).z_index = 32
	toys.clear()
	for at: Vector2 in STARS:
		var star := add_picture("moon", at, 60)
		star.texture = CookArt.texture("spark")
		star.scale = Vector2.ONE * randf_range(0.9, 1.5)
		star.set_meta("size", star.scale.x)
		star.modulate = Color("ffef9e", 0.0)
		star.z_index = 32
		star.create_tween().tween_property(star, "modulate:a", 1.0, randf_range(0.6, 1.4))
		toys.append(star)
	# Breathing.
	var breath := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breath.tween_property(self, "blanket_up", 1.05, 1.1)
	breath.tween_property(self, "blanket_up", 1.0, 1.1)
	busy = false
	if not await after(0.9):
		return
	var words := CookArt.label("God natt!", 130)
	words.z_index = 33
	add_child(words)
	words.reset_size()
	words.position = Vector2(960 - words.size.x / 2.0, 40)
	words.modulate.a = 0.0
	words.create_tween().tween_property(words, "modulate:a", 1.0, 0.6)
	while true:
		_snore()
		if not await after(SLEEP / 3.0):
			return


func _process(delta: float) -> void:
	super(delta)
	if is_asleep and not is_done:
		_night_left -= delta
		if _night_left < 0.0:
			finish()


## Warm light around the lamp, on top of the dark.
func _add_glow() -> void:
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.8, 0.4, 0.62))
	colors.set_color(1, Color(1.0, 0.7, 0.3, 0.0))
	colors.add_point(0.35, Color(1.0, 0.76, 0.36, 0.3))
	var light := GradientTexture2D.new()
	light.gradient = colors
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	light.width = 256
	light.height = 256
	_glow = Sprite2D.new()
	_glow.texture = light
	_glow.position = LAMP_AT + Vector2(0, -40)
	_glow.scale = Vector2.ONE * 1750.0 / 256.0
	_glow.z_index = 31
	_glow.modulate.a = 0.0
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)


func _set_lamp(on: bool) -> void:
	is_lamp_on = on
	_night_left = SLEEP
	Sounds.play("click")
	_lamp.texture = load(NightPal.ART % ("lamp_on" if on else "lamp_off"))
	# Easy to find in the dark.
	_lamp.z_index = 32
	_lamp.modulate = Color.WHITE if on else Color(0.72, 0.72, 0.86)
	pop(_lamp, 340.0 / _lamp.texture.get_height())
	if _dimming:
		_dimming.kill()
	_dimming = create_tween().set_parallel()
	_dimming.tween_property(self, "darkness", COSY if on else 1.0, 0.5)
	_dimming.tween_property(_glow, "modulate:a", 1.0 if on else 0.0, 0.5)
	# Not so far that the nearest stars can't be touched.
	add_spot(LAMP_AT, 190.0, func() -> void: _set_lamp(not is_lamp_on))


## That the lamp can be turned on again is for her to find out: nothing has to be done now.
func hint() -> PackedVector2Array:
	return PackedVector2Array() if is_asleep else _hint_to_bed()


func _snore() -> void:
	for i in 3:
		var letter := CookArt.label("Z", 70 + 22 * i)
		letter.z_index = 33
		letter.position = Vector2(1090 + 45 * i, 330 - 60 * i)
		letter.modulate.a = 0.0
		add_child(letter)
		var rise := letter.create_tween()
		rise.tween_interval(0.35 * i)
		rise.tween_property(letter, "modulate:a", 1.0, 0.3)
		rise.parallel().tween_property(letter, "position:y", letter.position.y - 60.0, 1.3)
		rise.tween_property(letter, "modulate:a", 0.0, 0.3)
		rise.tween_callback(letter.queue_free)


## A star sounds like a star.
func touch_toy(toy: Node2D) -> void:
	super(toy)
	if is_asleep:
		_night_left = SLEEP
		Sounds.play("sparkle")
