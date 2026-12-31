class_name ShopGame
extends Control
## She has a shop. Three customers come, one after another: she finds what they want, the till adds it up,
## they pay, and she gives change. The first one buys a little, and the last one the most.

const STAGE := Vector2(1920, 1080)
const HEADER := 170.0
const CUSTOMERS := 3
## Without help the hand waits longer.
const HINT_AFTER := 3.0
const HINT_AFTER_ALONE := 8.0
const HINT_TIME := 2.2
const COUNTER := 560.0
const COUNTER_FRONT := 770.0
const CHANGE := preload("res://games/shop/steps/change.gd")
## Colours: the wall, the stripes on it, and every other stripe of the awning.
const SHOPS: Dictionary[String, Dictionary] = {
	"ice": {"title": "Glass", "icon": "shop_ice", "script": preload("res://games/shop/steps/ice.gd"),
			"wall": Color("d8f0fb"), "line": Color("c6e6f6"), "awning": Color("ff9dbb"), "tile": Color("ffd9e6")},
	"vegetables": {"title": "Grönsaker", "icon": "shop_vegetables", "script": preload("res://games/shop/steps/vegetables.gd"),
			"wall": Color("e6f5d3"), "line": Color("d6ecbd"), "awning": Color("7ccf6b"), "tile": Color("d9f0c2")},
	"grocery": {"title": "Mataffär", "icon": "shop_grocery", "script": preload("res://games/shop/steps/grocery.gd"),
			"wall": Color("fff0d0"), "line": Color("fbe4b8"), "awning": Color("5cb8f0"), "tile": Color("cde8fa")},
}

var shop := "ice"
var guided := true
var step: ShopStep
var customer: ShopCustomer
var till: ShopTill
## How many have been served, and what they paid for it all.
var served := 0
var earned := 0

var _safe: SafeArea
var _page: Control
var _is_choosing := false
var _levels: Dictionary[bool, IconButton] = {}
var _tiles: Dictionary[String, Control] = {}
var _board: Control
var _stage: Node2D
var _front: Node2D
var _hand: Sprite2D
var _stars: Array[TextureRect] = []
var _people: Array[int] = []
var _order: Dictionary
var _finger := -1
var _idle := 0.0
var _changing := false
## Counts up with every page, so that nothing that was waiting still happens.
var _round := 0


func _ready() -> void:
	Sounds.music("shop")
	guided = WritingProgress.is_guided("shop")
	_safe = SafeArea.new()
	add_child(_safe)
	_show_picker()


func go_back() -> void:
	if _is_choosing:
		Nav.home()
	else:
		_show_picker()


# --- Pages ---

func _new_page(page: Control) -> void:
	_round += 1
	if _page:
		_safe.remove_child(_page)
		_page.queue_free()
	step = null
	customer = null
	till = null
	_board = null
	_stage = null
	_finger = -1
	_changing = false
	_is_choosing = false
	_levels.clear()
	_tiles.clear()
	_page = page
	_safe.add_child(page)


func _home_button(node_name: String) -> IconButton:
	var home := IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER))
	home.name = node_name
	home.size_flags_horizontal = SIZE_SHRINK_BEGIN
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	home.pressed.connect(go_back)
	return home


func _show_picker() -> void:
	var page := MarginContainer.new()
	_new_page(page)
	_is_choosing = true
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	page.add_child(column)
	var levels := HBoxContainer.new()
	levels.alignment = BoxContainer.ALIGNMENT_CENTER
	levels.custom_minimum_size.y = HEADER
	levels.add_theme_constant_override("separation", 40)
	column.add_child(levels)
	levels.add_child(_level("Med hjälp", "res://games/cooking/art/hand.svg", true))
	levels.add_child(_level("Själv", "res://core/icons/pencil.svg", false))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(row)
	for one in SHOPS:
		var card := _card(one, SHOPS[one]["title"], Vector2(600, 640), "Pick_" + one)
		row.add_child(card)
		_tiles[one] = card.get_child(0)
	page.add_child(_home_button("Home"))
	_show_level()


func _level(words: String, art: String, is_guided: bool) -> IconButton:
	var button := IconButton.create("", WritingGame.TILE, Vector2(500, 130))
	button.name = "Guided" if is_guided else "Alone"
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	var picture := WritingGame._picture(art)
	picture.custom_minimum_size = Vector2(80, 80)
	row.add_child(picture)
	row.add_child(GameLabel.create(words, 58))
	button.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	row.offset_bottom -= 8
	button.pressed.connect(func() -> void:
		guided = is_guided
		WritingProgress.set_guided("shop", guided)
		_show_level())
	_levels[is_guided] = button
	return button


func _show_level() -> void:
	for is_guided in _levels:
		_levels[is_guided].selected = is_guided == guided
		_levels[is_guided].set_color(Color("c7e9a9") if is_guided == guided else WritingGame.TILE)


## A shop to choose. A star for having done it with help, and a crown for having done it on her own.
func _card(one: String, words: String, min_size: Vector2, node_name: String) -> Control:
	var card := VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var tile := IconButton.create("", SHOPS[one]["tile"], min_size)
	tile.name = node_name
	tile.pressed.connect(start.bind(one))
	var picture := WritingGame._picture("res://games/shop/art/%s.svg" % SHOPS[one]["icon"])
	tile.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 56)
	picture.offset_bottom -= 8
	var prizes := HBoxContainer.new()
	prizes.mouse_filter = MOUSE_FILTER_IGNORE
	prizes.alignment = BoxContainer.ALIGNMENT_END
	tile.add_child(prizes)
	prizes.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 20)
	for prize: Array in [["star", true], ["crown", false]]:
		if WritingProgress.is_finished("shop", one, prize[1]):
			var won := WritingGame._picture("res://games/drawing/stamps/%s.svg" % prize[0])
			won.custom_minimum_size = Vector2(84, 84)
			prizes.add_child(won)
	card.add_child(tile)
	card.add_child(GameLabel.create(words, 72))
	return card


func start(one: String) -> void:
	shop = one
	served = 0
	earned = 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_new_page(row)
	var bar := VBoxContainer.new()
	bar.add_theme_constant_override("separation", 30)
	row.add_child(bar)
	bar.add_child(_home_button("Back"))
	_stars.clear()
	for i in CUSTOMERS:
		var star := WritingGame._picture("res://games/drawing/stamps/star.svg")
		star.custom_minimum_size = Vector2(120, 120)
		star.size_flags_horizontal = SIZE_SHRINK_CENTER
		star.modulate = Color(0.3, 0.28, 0.42, 0.28)
		_stars.append(star)
		bar.add_child(star)
	_board = Control.new()
	_board.name = "Board"
	_board.size_flags_horizontal = SIZE_EXPAND_FILL
	_board.clip_contents = true
	_board.draw.connect(_draw_wall)
	_board.gui_input.connect(_on_input)
	_board.resized.connect(_place_stage)
	row.add_child(_board)
	_stage = Node2D.new()
	_board.add_child(_stage)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	_stage.add_child(_front)
	till = ShopTill.create()
	_stage.add_child(till)
	_hand = Sprite2D.new()
	_hand.texture = CookArt.texture("hand")
	# The tip of the finger is at the position.
	_hand.offset = Vector2(50, 160)
	_hand.scale = Vector2.ONE * 0.62
	_hand.z_index = 50
	_hand.hide()
	_stage.add_child(_hand)
	_people.assign(range(1, ShopCustomer.KINDS + 1))
	_people.shuffle()
	_next_customer()


func _place_stage() -> void:
	if _stage == null or _board.size.y < 100.0:
		return
	var share := minf(_board.size.x / STAGE.x, _board.size.y / STAGE.y)
	_stage.scale = Vector2.ONE * share
	_stage.position = ((_board.size - STAGE * share) / 2.0).round()
	_board.queue_redraw()


func _draw_wall() -> void:
	var colors := SHOPS[shop]
	var wall := StyleBoxFlat.new()
	wall.bg_color = colors["wall"]
	wall.set_corner_radius_all(50)
	_board.draw_style_box(wall, Rect2(Vector2.ZERO, _board.size))
	for i in range(1, ceili(_board.size.x / 150.0)):
		_board.draw_line(Vector2(i * 150.0, 40), Vector2(i * 150.0, _board.size.y * 0.6), colors["line"], 34.0)


## The awning and the counter: in front of the customer.
func _draw_front() -> void:
	var color: Color = SHOPS[shop]["awning"]
	for i in range(-2, 19):
		var x := i * 120.0
		var points := PackedVector2Array([Vector2(x, -80), Vector2(x + 120, -80), Vector2(x + 120, 48)])
		points.append_array(CookArt.oval(Vector2(x + 60, 48), 60, 46, 0.0, PI))
		CookArt.fill(_front, points, color if i % 2 else Color("fffdf8"), 7.0)
	CookArt.box(_front, Rect2(-300, COUNTER, 2520, 300), Color("f3cf9c"), 0, 8)
	CookArt.box(_front, Rect2(-300, COUNTER_FRONT, 2520, 500), Color("dca566"), 0, 8)


# --- One customer after another ---

func pause(seconds: float) -> bool:
	var now := _round
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and now == _round


func _next_customer() -> void:
	_order = ShopOrders.make(shop, served)
	till.clear()
	customer = ShopCustomer.create(_people[served])
	_stage.add_child(customer)
	_stage.move_child(customer, 0)
	_put_up(SHOPS[shop]["script"].new())
	customer.walk(ShopCustomer.AT)


## The next thing to do comes up from below, and the last one goes away.
func _put_up(next: ShopStep) -> void:
	_changing = true
	_finger = -1
	if step:
		var old := step
		var out := old.create_tween()
		out.tween_property(old, "position:y", 1150.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.tween_callback(old.queue_free)
	step = next
	step.order = _order
	step.customer = customer
	step.till = till
	step.guided = guided
	step.position.y = 1150.0
	_stage.add_child(step)
	step.start()
	step.finished.connect(_on_step_finished)
	var up := step.create_tween()
	up.tween_interval(0.35)
	up.tween_property(step, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	up.tween_callback(func() -> void:
		_changing = false
		_idle = HINT_AFTER - 1.4 if guided else 0.0
		step.open())


func _on_step_finished() -> void:
	if step.get_script() != CHANGE:
		customer.mood = "smile"
		_put_up(CHANGE.new())
		return
	_changing = true
	_finger = -1
	served += 1
	earned += _order["total"]
	var star := _stars[served - 1]
	star.modulate = Color.WHITE
	star.pivot_offset = star.size / 2.0
	var grow := star.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(star, "scale", Vector2.ONE * 1.6, 0.2)
	grow.tween_property(star, "scale", Vector2.ONE, 0.25)
	var leaving := customer
	leaving.walk(ShopCustomer.AWAY)
	if served < CUSTOMERS:
		Sounds.play("done")
		if await pause(0.85):
			leaving.queue_free()
			_next_customer()
		return
	WritingProgress.finish("shop", shop, guided)
	Sounds.play("fanfare")
	Party.burst(self, _board.get_global_rect().get_center())
	if await pause(2.0):
		_show_end()


func _show_end() -> void:
	var page := MarginContainer.new()
	_new_page(page)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 26)
	page.add_child(column)
	# What's in the till today.
	var sum := HBoxContainer.new()
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_theme_constant_override("separation", 30)
	column.add_child(sum)
	var picture := WritingGame._picture("res://games/shop/art/till.svg")
	picture.custom_minimum_size = Vector2(170, 180)
	sum.add_child(picture)
	var words := GameLabel.create("%d kr" % earned, 120)
	words.name = "Earned"
	sum.add_child(words)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	column.add_child(row)
	var all := SHOPS.keys()
	var next: String = all[(all.find(shop) + 1) % all.size()]
	row.add_child(_card(shop, "Igen!", Vector2(520, 520), "Again"))
	row.add_child(_card(next, "Nästa", Vector2(520, 520), "Next"))
	page.add_child(_home_button("Home"))


# --- Fingers ---

func _on_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var moved := event as InputEventScreenDrag
	if touch and touch.pressed:
		_idle = 0.0
		if step and not _changing and _finger == -1:
			_finger = touch.index
			step.press(on_stage(touch.position))
	elif touch and touch.index == _finger:
		_let_go(on_stage(touch.position))
	elif moved and moved.index == _finger:
		_idle = 0.0
		if step:
			step.drag(on_stage(moved.position))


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
	var path := PackedVector2Array()
	var wait := HINT_AFTER if guided else HINT_AFTER_ALONE
	if step and not _changing and _finger == -1 and _idle > wait:
		path = step.hint()
	_hand.visible = not path.is_empty()
	if path.is_empty():
		return
	var time := fposmod(_idle - wait, HINT_TIME) / HINT_TIME
	if path.size() == 1:
		_hand.position = path[0] + Vector2(40, 50) * absf(sin(time * TAU))
		_hand.modulate.a = 1.0
	else:
		_hand.position = path[0].lerp(path[1], clampf((time - 0.1) / 0.75, 0.0, 1.0))
		_hand.modulate.a = clampf(minf(time * 8.0, (1.0 - time) * 8.0), 0.0, 1.0)
