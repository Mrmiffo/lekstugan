extends ShopStep
## The goods come on the belt. Those with stripes are drawn across the scanner. Fruit and vegetables are weighed,
## and then she tells the scale what it is.

class Goods:
	var item: String
	## 0 for what is scanned.
	var kilos: int
	var node: Node2D
	## On its way to its place on the belt.
	var way: Tween


const BELT := Rect2(1190, 800, 900, 180)
const PLACES: Array[float] = [1320.0, 1540.0, 1760.0]
const ON_BELT := 862.0
const SCANNER := Vector2(960, 890)
const SCALE := Vector2(560, 880)
const ON_SCALE := Vector2(560, 765)
const BAG := Vector2(185, 860)
const PANEL := Rect2(425, 125, 760, 420)
const LIGHT := Color("ff4d5e")

var goods: Array[Goods] = []
## What is on the scale, waiting for her to say what it is.
var weighed: Goods
var choices: Dictionary[String, Node2D] = {}

var _in_hand: Goods
var _offset := Vector2.ZERO
var _last := Vector2.ZERO
var _belt: Node2D
var _run := 0.0
var _light: Node2D
var _panel: Node2D
var _sum: Label
var _weight: Label


func start() -> void:
	_belt = Node2D.new()
	_belt.draw.connect(_draw_belt)
	add_child(_belt)
	add_sprite("scanner", SCANNER, 210)
	_light = Node2D.new()
	_light.position = SCANNER
	_light.draw.connect(func() -> void: _light.draw_line(Vector2(-100, 0), Vector2(100, 0), LIGHT, 9.0, true))
	add_child(_light)
	var beat := _light.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	beat.tween_property(_light, "modulate:a", 0.35, 0.7)
	beat.tween_property(_light, "modulate:a", 1.0, 0.7)
	add_sprite("scale", SCALE, 270)
	_weight = add_words(self, "", SCALE + Vector2(0, 62), 58)
	_weight.add_theme_color_override("font_color", Color("9ff5b8"))
	add_sprite("bag", BAG, 330).z_index = 5
	_panel = add_bubble(PANEL)
	for about: Array in order["goods"]:
		var one := Goods.new()
		one.item = about[0]
		one.kilos = about[1]
		one.node = _picture(one)
		one.node.position = Vector2(2250 + 220 * goods.size(), ON_BELT)
		add_child(one.node)
		goods.append(one)


func _picture(one: Goods) -> Node2D:
	var node := Node2D.new()
	if one.kilos == 0:
		node.add_child(ShopArt.fitted(one.item, 190))
		var code := ShopArt.sprite("barcode", 50)
		code.position = Vector2(48, 66)
		node.add_child(code)
		return node
	# Two pieces for each kilo: what is more also weighs more.
	var places: Array = [Vector2(-44, 34), Vector2(44, 34), Vector2(0, -26), Vector2(0, 46), Vector2(-46, -12), Vector2(48, -14)]
	for i in one.kilos * 2:
		var piece := ShopArt.fitted(one.item, 118)
		piece.position = places[i]
		node.add_child(piece)
	return node


func _draw_belt() -> void:
	CookArt.box(_belt, BELT, Color("5a6078"), 30, 8)
	for i in 14:
		var x := BELT.position.x + fposmod(i * 70.0 - _run, 980.0)
		if x > BELT.position.x + 14 and x < BELT.end.x - 14:
			_belt.draw_line(Vector2(x, BELT.position.y + 14), Vector2(x, BELT.end.y - 14), Color("727a96"), 7.0)
	CookArt.box(_belt, Rect2(BELT.position.x - 4, BELT.end.y - 6, BELT.size.x, 40), Color("b9c4d6"), 14, 6)


func open() -> void:
	super()
	_roll()


## Everything moves up to the front.
func _roll() -> void:
	for i in goods.size():
		if goods[i] != _in_hand:
			_to_place(goods[i], 0.8)
	var from := _run
	create_tween().tween_method(func(run: float) -> void:
		_run = run
		_belt.queue_redraw(), from, from + 220.0, 0.8).set_trans(Tween.TRANS_SINE)


func place_of(one: Goods) -> Vector2:
	var number := goods.find(one)
	return Vector2(PLACES[number] if number < PLACES.size() else 2250.0 + 220.0 * (number - PLACES.size()), ON_BELT)


func _to_place(one: Goods, seconds := 0.35) -> void:
	one.node.z_index = 4
	if one.way:
		one.way.kill()
	one.way = fly(one.node, place_of(one), seconds)


func press(at: Vector2) -> void:
	if busy:
		return
	if weighed:
		for item in choices:
			if (at - _panel.position).distance_to(choices[item].position) < 88.0:
				_choose(item)
				return
		return
	var best := 125.0
	for one in goods:
		var away := at.distance_to(one.node.position)
		if away < best:
			best = away
			_in_hand = one
	if _in_hand:
		# She may catch it while it's still moving.
		if _in_hand.way:
			_in_hand.way.kill()
		_offset = _in_hand.node.position - at
		_last = _in_hand.node.position
		_in_hand.node.z_index = 20
		Sounds.play("pop")


func drag(at: Vector2) -> void:
	if _in_hand == null:
		return
	var to := at + _offset
	_in_hand.node.position = to
	# Also when the finger is so fast that it's never seen right above it.
	var nearest := Geometry2D.get_closest_point_to_segment(SCANNER, _last, to)
	_last = to
	# What is to be weighed just passes.
	# Held by the edge it's enough that the finger is there.
	if _in_hand.kilos == 0 and (nearest.distance_to(SCANNER) < 120.0 or at.distance_to(SCANNER) < 120.0):
		_scan()


func release(at: Vector2) -> void:
	if _in_hand == null:
		return
	var one := _in_hand
	_in_hand = null
	var on_scale := Rect2(SCALE + Vector2(-200, -330), Vector2(400, 480))
	if on_scale.has_point(one.node.position) or on_scale.has_point(at):
		if one.kilos:
			_weigh(one)
			return
		Sounds.play("undo")
		wiggle(one.node)
	elif one.node.position.distance_to(SCANNER) < 170.0:
		# There are no stripes on it.
		Sounds.play("undo")
		wiggle(one.node)
	else:
		Sounds.play("drop")
	_to_place(one)


func _scan() -> void:
	var one := _in_hand
	_in_hand = null
	Sounds.play("beep")
	var flash := Sprite2D.new()
	flash.texture = load("res://games/city/art/puff.svg")
	flash.position = SCANNER
	flash.modulate = Color(LIGHT, 0.9)
	flash.scale = Vector2.ONE * 420.0 / flash.texture.get_width()
	flash.z_index = 19
	add_child(flash)
	var out := flash.create_tween()
	out.tween_property(flash, "modulate:a", 0.0, 0.4)
	out.tween_callback(flash.queue_free)
	say(ShopOrders.PACKAGES[one.item][0], SCANNER + Vector2(0, -215), 80)
	till.add(ShopOrders.price_of(one.item, 0), SCANNER + Vector2(0, -130))
	_pack(one)


func _pack(one: Goods) -> void:
	goods.erase(one)
	one.node.z_index = 4
	var away := one.node.create_tween()
	away.tween_property(one.node, "position", BAG + Vector2(0, -290), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	away.parallel().tween_property(one.node, "scale", Vector2.ONE * 0.75, 0.45)
	away.tween_property(one.node, "position", BAG + Vector2(0, -20), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	away.tween_callback(func() -> void:
		one.node.queue_free()
		Sounds.play("paper"))
	if goods.is_empty():
		busy = true
		if await after(1.0):
			all_right([] as Array[Node2D])
		return
	_roll()


# --- The scale ---

func _weigh(one: Goods) -> void:
	busy = true
	weighed = one
	one.node.z_index = 4
	fly(one.node, ON_SCALE + Vector2(0, -20), 0.2)
	Sounds.play("drop")
	for kilos in one.kilos:
		if not await after(0.35):
			return
		Sounds.play("tick")
		set_words(_weight, "%d kg" % (kilos + 1), SCALE + Vector2(0, 62))
	var items: Array = ShopOrders.BY_WEIGHT.keys().filter(func(item: String) -> bool: return item != one.item)
	items.shuffle()
	items = items.slice(0, 3) + [one.item]
	items.shuffle()
	for child in _panel.get_children():
		child.queue_free()
	choices.clear()
	for i in items.size():
		var choice := Node2D.new()
		choice.position = Vector2(-270 + 180 * i, -60)
		choice.draw.connect(func() -> void:
			CookArt.box(choice, Rect2(-80, -80, 160, 168), Color("e8dcc4"), 30, 0)
			CookArt.box(choice, Rect2(-80, -84, 160, 162), Color("fff6c9"), 30, 6))
		choice.add_child(ShopArt.fitted(items[i], 116))
		var tag := ShopArt.price_tag(ShopOrders.BY_WEIGHT[items[i]][1], "/kg")
		tag.scale = Vector2.ONE * 0.92
		tag.position = Vector2(0, 116)
		choice.add_child(tag)
		_panel.add_child(choice)
		choices[items[i]] = choice
	_sum = add_words(_panel, "", Vector2(0, 144), 72)
	show_popping(_panel)
	busy = false


func _choose(item: String) -> void:
	var one := weighed
	if item != one.item:
		Sounds.play("undo")
		wiggle(choices[item])
		choices[item].create_tween().tween_property(choices[item], "modulate:a", 0.35, 0.3)
		return
	busy = true
	Sounds.play("right")
	pop(choices[item], 1.15)
	var each: int = ShopOrders.BY_WEIGHT[item][1]
	set_words(_sum, "%d × %d kr = %d kr" % [one.kilos, each, one.kilos * each] if one.kilos > 1 else "%d kr" % each, Vector2(0, 148))
	say(ShopOrders.BY_WEIGHT[item][0], ON_SCALE + Vector2(0, -150), 80)
	till.add(one.kilos * each, _panel.position + Vector2(40, 340))
	if not await after(1.5):
		return
	weighed = null
	choices.clear()
	_panel.hide()
	set_words(_weight, "", SCALE)
	busy = false
	_pack(one)


func hint() -> PackedVector2Array:
	if busy:
		return []
	if weighed:
		return [_panel.position + choices[weighed.item].position]
	if goods.is_empty():
		return []
	return [goods[0].node.position, ON_SCALE if goods[0].kilos else SCANNER]
