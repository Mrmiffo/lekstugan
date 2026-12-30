class_name NightGame
extends Control
## Getting ready for bed. She chooses an animal, and helps it brush its teeth, go to the toilet, wash its hands,
## put on pyjamas and go to sleep. One thing at a time, nothing can go wrong, and there's no hurry.

const STAGE := Vector2(1920, 1080)
const HEADER := 170.0
const HINT_AFTER := 3.0
const HINT_TIME := 2.2
const STEPS: Array[Dictionary] = [
	{"icon": "step_teeth", "script": preload("res://games/night/steps/teeth.gd")},
	{"icon": "step_toilet", "script": preload("res://games/night/steps/toilet.gd")},
	{"icon": "step_hands", "script": preload("res://games/night/steps/hands.gd")},
	{"icon": "step_clothes", "script": preload("res://games/night/steps/clothes.gd")},
	{"icon": "step_bed", "script": preload("res://games/night/steps/bed.gd")},
]
const COLORS: Dictionary[String, Color] = {"bear": Color("ffe0b8"), "rabbit": Color("ffd3e2"), "cat": Color("cfe6ff")}
## Colour of the wall, of the lines on it, and of the floor.
const ROOMS: Dictionary[String, Array] = {
	"bath": [Color("cdeef5"), Color("b4e0ea"), Color("e4dcf4")],
	"bed": [Color("ddd3f6"), Color("d0c4f0"), Color("eec391")],
}
const FLOOR := 770.0
const NIGHT := Color("141a4a")

var who := "bear"
var index := 0
var step: NightStep

var _safe: SafeArea
var _page: Control
var _is_choosing := false
var _board: Control
var _stage: Node2D
var _icons: Array[TextureRect] = []
var _look: Dictionary = {}
var _hand: Sprite2D
var _dark: ColorRect
var _room := "bath"
var _finger := -1
var _idle := 0.0
var _changing := false
var _slide: Tween


func _ready() -> void:
	Sounds.music("night")
	_safe = SafeArea.new()
	add_child(_safe)
	_dark = ColorRect.new()
	_dark.color = Color(NIGHT, 0.0)
	_dark.mouse_filter = MOUSE_FILTER_IGNORE
	_dark.z_index = 30
	add_child(_dark)
	_dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_show_picker()


func go_back() -> void:
	if _is_choosing:
		Nav.home()
	else:
		_show_picker()


# --- Pages ---

func _new_page(page: Control) -> void:
	if _slide:
		_slide.kill()
	if _page:
		_safe.remove_child(_page)
		_page.queue_free()
	step = null
	_board = null
	_stage = null
	_finger = -1
	_changing = false
	_is_choosing = false
	_dark.color.a = 0.0
	_page = page
	_safe.add_child(page)


func _show_picker() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	_new_page(row)
	_is_choosing = true
	var home := _home_button("Home")
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(home)
	for one: String in NightPal.NAMES:
		var card := _card(one, NightPal.NAMES[one], Vector2(520, 760))
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(card)


func _home_button(node_name: String) -> IconButton:
	var home := IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER))
	home.name = node_name
	home.pressed.connect(go_back)
	return home


## An animal to choose, with a gold star when it has been to bed.
func _card(one: String, words: String, min_size: Vector2, node_name := "") -> Control:
	var card := VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var tile := IconButton.create("", COLORS[one], min_size)
	tile.name = node_name if node_name else "Pick_" + one
	tile.pressed.connect(start.bind(one))
	var pal := NightPal.create(one, min_size.y * 0.88 / 176.0)
	tile.add_child(pal)
	var star := WritingGame._picture("res://games/drawing/stamps/star.svg")
	star.modulate = Color.WHITE if WritingProgress.is_finished("night", one, false) else Color(0.3, 0.28, 0.42, 0.28)
	tile.add_child(star)
	star.size = Vector2(110, 110)
	var place := func() -> void:
		pal.position = tile.size / 2.0 - Vector2(0, 4)
		star.position = Vector2(tile.size.x - 134, 24)
	tile.resized.connect(place)
	card.add_child(tile)
	card.add_child(GameLabel.create(words, 72))
	return card


func start(one: String) -> void:
	who = one
	_look = {"who": one}
	index = -1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_new_page(row)
	var bar := VBoxContainer.new()
	bar.add_theme_constant_override("separation", 26)
	# The way home doesn't get dark.
	bar.z_index = 40
	row.add_child(bar)
	bar.add_child(_home_button("Back"))
	_icons.clear()
	for about in STEPS:
		var icon := WritingGame._picture(NightPal.ART % about["icon"])
		icon.custom_minimum_size = Vector2(118, 118)
		icon.size_flags_horizontal = SIZE_SHRINK_CENTER
		icon.modulate.a = 0.3
		_icons.append(icon)
		bar.add_child(icon)
	_board = Control.new()
	_board.name = "Board"
	_board.size_flags_horizontal = SIZE_EXPAND_FILL
	_board.clip_contents = true
	_board.draw.connect(_draw_room)
	_board.gui_input.connect(_on_input)
	_board.resized.connect(_place_stage)
	row.add_child(_board)
	_stage = Node2D.new()
	_board.add_child(_stage)
	_hand = Sprite2D.new()
	_hand.texture = CookArt.texture("hand")
	# The tip of the finger is at the position.
	_hand.offset = Vector2(50, 160)
	_hand.scale = Vector2.ONE * 0.62
	_hand.z_index = 50
	_hand.hide()
	_stage.add_child(_hand)
	_next_step()


func _place_stage() -> void:
	if _stage == null or _board.size.y < 100.0:
		return
	var share := minf(_board.size.x / STAGE.x, _board.size.y / STAGE.y)
	_stage.scale = Vector2.ONE * share
	_stage.position = ((_board.size - STAGE * share) / 2.0).round()
	_board.queue_redraw()


func _draw_room() -> void:
	var colors := ROOMS[_room]
	var share := _stage.scale.y
	var line := _stage.position.y + FLOOR * share
	var wall := StyleBoxFlat.new()
	wall.bg_color = colors[0]
	wall.corner_radius_top_left = 50
	wall.corner_radius_top_right = 50
	_board.draw_style_box(wall, Rect2(0, 0, _board.size.x, line))
	if _room == "bath":
		# Tiles
		var tile := FLOOR * share / 5.0
		for i in range(1, 5):
			_board.draw_line(Vector2(0, i * tile), Vector2(_board.size.x, i * tile), colors[1], 5.0)
		for i in range(1, ceili(_board.size.x / tile)):
			_board.draw_line(Vector2(i * tile, 0), Vector2(i * tile, line), colors[1], 5.0)
	else:
		for i in range(1, ceili(_board.size.x / 150.0)):
			_board.draw_line(Vector2(i * 150.0, 0), Vector2(i * 150.0, line), colors[1], 34.0)
	var ground := StyleBoxFlat.new()
	ground.bg_color = colors[2]
	ground.corner_radius_bottom_left = 50
	ground.corner_radius_bottom_right = 50
	_board.draw_style_box(ground, Rect2(0, line, _board.size.x, _board.size.y - line))
	_board.draw_rect(Rect2(0, line - 12, _board.size.x, 24), Color("fffdf8"))
	_board.draw_line(Vector2(0, line + 14), Vector2(_board.size.x, line + 14), CookArt.INK, 5.0)


# --- One step after another ---

func _next_step() -> void:
	index += 1
	_changing = true
	_finger = -1
	var old := step
	step = null
	if old:
		var out := old.create_tween()
		out.tween_property(old, "position:x", -2300.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		out.tween_callback(old.queue_free)
	for i in _icons.size():
		_icons[i].modulate.a = 1.0 if i <= index else 0.3
	var icon := _icons[index]
	icon.pivot_offset = Vector2(59, 59)
	var grow := icon.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(icon, "scale", Vector2.ONE * 1.3, 0.2)
	grow.tween_property(icon, "scale", Vector2.ONE, 0.25)
	step = STEPS[index]["script"].new()
	step.look = _look
	step.position.x = 2300.0
	_stage.add_child(step)
	step.start()
	step.finished.connect(_on_step_finished)
	_room = step.room()
	_board.queue_redraw()
	_slide = create_tween()
	_slide.tween_property(step, "position:x", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_callback(func() -> void:
		_changing = false
		_idle = HINT_AFTER - 1.4)


func _on_step_finished() -> void:
	_changing = true
	_finger = -1
	if index == STEPS.size() - 1:
		WritingProgress.finish("night", who, false)
		_show_end()
		return
	Sounds.play("done")
	step.splash(Vector2(960, 330), Color("ffd23f"), 22, 800)
	_slide = create_tween()
	_slide.tween_interval(1.0)
	_slide.tween_callback(_next_step)


func _show_end() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	var page := MarginContainer.new()
	page.add_child(row)
	_new_page(page)
	Sounds.play("done")
	var home := _home_button("Home")
	home.size_flags_horizontal = SIZE_SHRINK_BEGIN
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	page.add_child(home)
	var all := NightPal.NAMES.keys()
	var next: String = all[(all.find(who) + 1) % all.size()]
	row.add_child(_card(who, "Igen!", Vector2(520, 680), "Again"))
	row.add_child(_card(next, "Nästa", Vector2(520, 680), "Next"))


# --- Fingers ---

func _on_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch and touch.pressed:
		_idle = 0.0
		if step and not _changing and _finger == -1:
			_finger = touch.index
			step.press(on_stage(touch.position))
	elif touch and touch.index == _finger:
		_let_go(on_stage(touch.position))
	elif drag and drag.index == _finger:
		_idle = 0.0
		if step:
			step.drag(on_stage(drag.position))


func on_stage(at: Vector2) -> Vector2:
	return (at - _stage.position) / _stage.scale


func _let_go(at: Vector2) -> void:
	_finger = -1
	_idle = 0.0
	if step:
		step.release(at)


func _notification(what: int) -> void:
	# The finger's release may never come.
	if what == NOTIFICATION_APPLICATION_PAUSED and _finger != -1:
		_let_go(Vector2(-5000, -5000))


func _process(delta: float) -> void:
	_idle += delta
	if _stage == null:
		return
	if step:
		_dark.color.a = step.darkness * 0.62
	var path := PackedVector2Array()
	if step and not _changing and _finger == -1 and _idle > HINT_AFTER:
		path = step.hint()
	_hand.visible = not path.is_empty()
	if path.is_empty():
		return
	var time := fposmod(_idle - HINT_AFTER, HINT_TIME) / HINT_TIME
	if path.size() == 1:
		_hand.position = path[0] + Vector2(40, 50) * absf(sin(time * TAU))
		_hand.modulate.a = 1.0
	else:
		var way := Curve2D.new()
		for at in path:
			way.add_point(at)
		_hand.position = way.sample_baked(way.get_baked_length() * clampf((time - 0.1) / 0.75, 0.0, 1.0))
		_hand.modulate.a = clampf(minf(time * 8.0, (1.0 - time) * 8.0), 0.0, 1.0)
