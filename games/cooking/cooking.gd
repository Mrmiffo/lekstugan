extends Control
## The cooking game: pick a recipe, then go through its steps one at a time.
## The recipes are in cook_recipes.gd, the steps in steps/.

const STEPS := {
	"add": preload("res://games/cooking/steps/add.gd"),
	"chop": preload("res://games/cooking/steps/chop.gd"),
	"crack": preload("res://games/cooking/steps/crack.gd"),
	"cut": preload("res://games/cooking/steps/cut.gd"),
	"decorate": preload("res://games/cooking/steps/decorate.gd"),
	"eat": preload("res://games/cooking/steps/eat.gd"),
	"heat": preload("res://games/cooking/steps/heat.gd"),
	"mix": preload("res://games/cooking/steps/mix.gd"),
	"oven": preload("res://games/cooking/steps/oven.gd"),
	"pour": preload("res://games/cooking/steps/pour.gd"),
	"roll": preload("res://games/cooking/steps/roll.gd"),
	"spread": preload("res://games/cooking/steps/spread.gd"),
}
## Little pictures for the row at the top.
const STEP_ART := {
	"add": "flour", "chop": "knife", "crack": "egg", "cut": "cookie_star", "decorate": "strawberry", "eat": "fork",
	"heat": "step_stove", "mix": "whisk", "oven": "step_oven", "pour": "step_bowl", "roll": "pin", "spread": "spoon",
}
const STAGE := Vector2(1920, 1080)
const WOOD := Color("f2c88f")
const CARD := 340.0
## Seconds without a touch before the hand shows what to do.
const HINT_AFTER := 3.0
const HINT_TIME := 1.8

var _picker: Control
var _home: IconButton
var _bar: HBoxContainer
var _title: Label
var _end: Control
var _stage: Node2D
var _hand: Sprite2D

var _recipe: Dictionary = {}
var _index := -1
var _dish: CookDish
var _step: CookStep
## Between two steps: fingers are ignored.
var _changing := false
var _finger := -1
var _idle := 0.0
var _slide: Tween
var _table := 1100.0:
	set(value):
		_table = value
		queue_redraw()


func _ready() -> void:
	Sounds.music("kitchen")
	_stage = Node2D.new()
	add_child(_stage)
	_hand = Sprite2D.new()
	_hand.texture = CookArt.texture("hand")
	# The tip of the finger is at the position.
	_hand.offset = Vector2(50, 160)
	_hand.scale = Vector2.ONE * 0.62
	_hand.z_index = 50
	_hand.hide()
	_stage.add_child(_hand)
	_add_top()
	_add_picker()
	resized.connect(_place_stage)
	_place_stage()


func go_back() -> void:
	if _recipe.is_empty():
		Nav.home()
	else:
		_show_picker()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _finger != -1:
		_let_go(Vector2.ZERO)


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch and touch.pressed:
		_idle = 0.0
		if _step == null or _changing or (_finger != -1 and _finger != touch.index) \
				or _home.get_global_rect().has_point(touch.position):
			return
		_finger = touch.index
		_step.press(touch.position - _stage.position)
	elif touch and touch.index == _finger:
		_let_go(touch.position - _stage.position)
	elif drag and drag.index == _finger:
		_idle = 0.0
		_step.drag(drag.position - _stage.position)


func _let_go(at: Vector2) -> void:
	_finger = -1
	_idle = 0.0
	if _step:
		_step.release(at)


func _process(delta: float) -> void:
	_idle += delta
	var path := PackedVector2Array()
	if _step and not _changing and _finger == -1 and _idle > HINT_AFTER:
		path = _step.hint()
	_hand.visible = not path.is_empty()
	if path.is_empty():
		return
	var time := fposmod(_idle - HINT_AFTER, HINT_TIME) / HINT_TIME
	if path.size() == 1:
		var tap := absf(sin(time * TAU))
		_hand.position = path[0] + Vector2(40, 50) * tap
		_hand.modulate.a = 1.0
	else:
		_hand.position = _along(path, clampf((time - 0.1) / 0.75, 0.0, 1.0))
		_hand.modulate.a = clampf(minf(time * 8.0, (1.0 - time) * 8.0), 0.0, 1.0)


func _draw() -> void:
	if _table >= size.y:
		return
	draw_rect(Rect2(0, _table, size.x, size.y - _table), WOOD)
	draw_rect(Rect2(0, _table, size.x, 22), WOOD.lightened(0.4))
	draw_rect(Rect2(0, _table - 8, size.x, 8), CookArt.INK)
	# Long planks with a little grain, wider the closer they are.
	var y := _table + 22.0
	var plank := 120.0
	var row := 0
	while y < size.y:
		if row % 2:
			draw_rect(Rect2(0, y, size.x, plank), WOOD.lerp(Color("eab06f"), 0.35))
		row += 1
		for i in 5:
			var x := fposmod(i * 530.0 + y * 1.7, size.x)
			var grain := y + plank * (0.25 + 0.13 * i)
			var wave := PackedVector2Array()
			for j in 13:
				wave.append(Vector2(x + j * (15.0 + 3.0 * i), grain + sin(j * 0.55 + i) * 6.0))
			draw_polyline(wave, Color("dfa765"), 6.0, true)
			if i == 2:
				# A knot in the wood.
				var knot := Vector2(fposmod(x + 330.0, size.x), y + plank * 0.5)
				CookArt.fill_oval(self, knot, 30, 15, Color("dfa765"))
				CookArt.fill_oval(self, knot, 17, 8, Color("c98d4c"))
		y += plank
		plank += 34.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("cf9655"), 7.0)


# --- Recipes ---

func _start(recipe: Dictionary) -> void:
	_clear()
	_recipe = recipe
	_dish = CookDish.new()
	_index = -1
	_picker.hide()
	_bar.get_parent().show()
	for child in _bar.get_children():
		child.queue_free()
	for step: Dictionary in recipe["steps"]:
		var icon := TextureRect.new()
		icon.texture = CookArt.texture(STEP_ART[step["do"]])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(64, 64)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate.a = 0.35
		_bar.add_child(icon)
	_next_step()


func _next_step() -> void:
	_index += 1
	_changing = true
	_finger = -1
	var old := _step
	_step = null
	if old:
		var out := old.create_tween()
		out.tween_property(old, "position:x", -2300.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		out.tween_callback(old.queue_free)
	var steps: Array = _recipe["steps"]
	if _index == steps.size():
		_show_end()
		return

	var options: Dictionary = steps[_index]
	for i in _index + 1:
		_icon(i).modulate.a = 1.0
	_title.text = options["title"]
	_step = STEPS[options["do"]].new()
	_step.options = options
	_step.dish = _dish
	_step.position.x = 2300.0
	_stage.add_child(_step)
	_step.start()
	_step.finished.connect(_on_step_finished)
	_slide = create_tween().set_parallel()
	_slide.tween_property(_step, "position:x", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_property(self, "_table", _stage.position.y + _step.table_top(), 0.4) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide.chain().tween_callback(func() -> void:
		_changing = false
		# Show how it's done a bit sooner when it's something new.
		_idle = HINT_AFTER - 1.2)


func _on_step_finished() -> void:
	Sounds.play("fanfare" if _index == _recipe["steps"].size() - 1 else "done")
	_changing = true
	_finger = -1
	_step.splash(Vector2(960, 330), Color("ffd23f"), 22, 800)
	_slide = create_tween()
	_slide.tween_interval(1.0)
	_slide.tween_callback(_next_step)


func _icon(i: int) -> Control:
	# The old icons are only gone at the end of the frame.
	return _bar.get_child(_bar.get_child_count() - _recipe["steps"].size() + i) as Control


func _clear() -> void:
	if _slide:
		_slide.kill()
	if _step:
		_step.queue_free()
		_step = null
	if _end:
		_end.queue_free()
		_end = null
	_finger = -1
	_changing = false


func _show_picker() -> void:
	_clear()
	_recipe = {}
	_bar.get_parent().hide()
	_picker.show()
	_table = size.y + 20.0


## Well done! Once more, or something else?
func _show_end() -> void:
	_bar.get_parent().hide()
	_end = CenterContainer.new()
	_end.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_end)
	_end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 120)
	_end.add_child(row)
	var again := _card(_recipe, "Igen!", 420.0)
	again.get_child(0).name = "CookAgain"
	row.add_child(again)
	var more := VBoxContainer.new()
	var button := IconButton.create("res://games/cooking/art/chef_hat.svg", Color("9ad9f7"), Vector2(420, 420))
	button.name = "CookMore"
	button.pressed.connect(_show_picker)
	more.add_child(button)
	more.add_child(CookArt.label("Laga mer", 72))
	row.add_child(more)
	move_child(_home.get_parent(), -1)


# --- Building the screen ---

func _place_stage() -> void:
	_stage.position = ((size - STAGE) / 2.0).round()
	if _step:
		_table = _stage.position.y + _step.table_top()
	elif _recipe.is_empty():
		_table = size.y + 20.0


func _add_top() -> void:
	var safe := SafeArea.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", -4)
	safe.add_child(column)
	_bar = HBoxContainer.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("separation", 26)
	column.add_child(_bar)
	_title = CookArt.label("", 56)
	column.add_child(_title)
	column.hide()
	_home = IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(150, 150))
	_home.name = "Home"
	_home.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_home.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_home.pressed.connect(go_back)
	safe.add_child(_home)


func _add_picker() -> void:
	_picker = SafeArea.new()
	_picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picker)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 24)
	_picker.add_child(column)
	for part in [["Baka", CookRecipes.BAKE, Color("ffc8dd")], ["Laga", CookRecipes.COOK, Color("c7e9a9")]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 70)
		column.add_child(row)
		var heading := CookArt.label(part[0], 96)
		heading.custom_minimum_size.x = 260
		row.add_child(heading)
		for recipe: Dictionary in part[1]:
			row.add_child(_card(recipe, recipe["title"], CARD, part[2]))


func _card(recipe: Dictionary, words: String, card_size: float, color := Color("ffc8dd")) -> Control:
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 0)
	var button := IconButton.create("res://games/cooking/art/dish_%s.svg" % recipe["id"], color, Vector2(card_size, card_size))
	button.name = "Cook_" + String(recipe["id"])
	button.pressed.connect(_start.bind(recipe))
	card.add_child(button)
	card.add_child(CookArt.label(words, 72 if card_size > CARD else 60))
	return card


## A point part of the way along a path.
func _along(path: PackedVector2Array, share: float) -> Vector2:
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	var left := length * share
	for i in path.size() - 1:
		var part := path[i].distance_to(path[i + 1])
		if left <= part and part > 0.0:
			return path[i].lerp(path[i + 1], left / part)
		left -= part
	return path[-1]
