extends ShopStep
## The customer wants so and so many of each. She counts them into the basket, and says when it's right.

const BASKET := Vector2(1085, 610)
const MOST := 14
## So many times she can say it's right when it isn't, before the dots help her to count.
const TRIES := 2

var counts: Dictionary[String, int] = {}
var in_basket: Array[Node2D] = []

var _bubble: Node2D
var _rows: Dictionary[String, Node2D] = {}
var _wrong := 0
var _front: Sprite2D


func start() -> void:
	var x := 170.0
	for vegetable in ShopOrders.VEGETABLES:
		counts[vegetable] = 0
		for at: Vector2 in [Vector2(-72, -58), Vector2(0, -74), Vector2(72, -58), Vector2(-38, -26), Vector2(40, -26)]:
			var one := ShopArt.fitted(vegetable, 128)
			one.position = Vector2(x, 925) + at
			add_child(one)
		add_sprite("crate", Vector2(x, 970), 112)
		var tag := ShopArt.price_tag(ShopOrders.VEGETABLES[vegetable][1])
		tag.position = Vector2(x, 984)
		add_child(tag)
		add_shelf(vegetable, Vector2(x, 920), Vector2(150, 140))
		x += 316.0
	add_sprite("basket_back", BASKET + Vector2(0, -60), 210).z_index = 1
	_front = add_sprite("basket_front", BASKET + Vector2(0, 65), 190)
	_front.z_index = 3
	add_ok(Vector2(1395, 660))
	ok.hide()
	_bubble = add_bubble(Rect2(425, 125, 420, 440))
	var wanted: Dictionary = order["counts"]
	var i := 0
	for vegetable: String in wanted:
		var row := Node2D.new()
		var high := 420.0 / wanted.size()
		row.position = Vector2(0, -210.0 + high * (i + 0.5))
		var picture := ShopArt.fitted(vegetable, minf(high * 0.86, 120.0))
		picture.position = Vector2(-20, 0)
		row.add_child(picture)
		var number := add_words(row, str(wanted[vegetable]), Vector2(-132, 0), roundi(minf(high * 0.82, 110.0)))
		number.name = "Number"
		row.draw.connect(_draw_dots.bind(row, vegetable))
		_bubble.add_child(row)
		_rows[vegetable] = row
		i += 1


## Two and two, so that five fit: full when it's in the basket, and red when it's one too many.
func _draw_dots(row: Node2D, vegetable: String) -> void:
	if not is_helping():
		return
	var wanted: int = order["counts"][vegetable]
	var many := maxi(wanted, mini(counts[vegetable], 6))
	for i in many:
		var at := Vector2(82 + 42 * (i % 3), (0.0 if many <= 3 else (-20.0 if i < 3 else 20.0)))
		row.draw_circle(at, 17, ShopArt.INK, true, -1.0, true)
		row.draw_circle(at, 12, Color("f2495c") if i >= wanted else Color("5cc796") if i < counts[vegetable] else Color.WHITE, true, -1.0, true)


func is_helping() -> bool:
	return guided or _wrong >= TRIES


func open() -> void:
	super()
	Sounds.play("plop", 1.3)
	show_popping(_bubble)


func make(item: String) -> Node2D:
	var node := Node2D.new()
	node.add_child(ShopArt.fitted(item, 132))
	node.set_meta("item", item)
	return node


func target() -> Rect2:
	return Rect2(BASKET + Vector2(-280, -300), Vector2(560, 470))


func accepts(_item: String) -> bool:
	return in_basket.size() < MOST


func give(item: String, node: Node2D) -> void:
	counts[item] += 1
	in_basket.append(node)
	Sounds.play("plop")
	till.add(ShopOrders.VEGETABLES[item][1], BASKET + Vector2(0, -190))
	if not ok.visible:
		show_popping(ok)
	_arrange()


func _arrange() -> void:
	for i in in_basket.size():
		var row := i / 5
		in_basket[i].z_index = 2
		fly(in_basket[i], BASKET + Vector2(-128 + 64 * (i % 5) + (22 if row % 2 else 0), -26 - 44 * row + (10 if i % 2 else 0)))
	for vegetable in _rows:
		_rows[vegetable].queue_redraw()


func is_right() -> bool:
	return counts.keys().all(func(one: String) -> bool: return counts[one] == order["counts"].get(one, 0))


func touched(at: Vector2) -> bool:
	if is_ok_touched(at):
		pop(ok, 1.0)
		_check()
		return true
	# Taking something out again.
	for i in range(in_basket.size() - 1, -1, -1):
		if at.distance_to(in_basket[i].position) < 52.0:
			var node := in_basket[i]
			var item: String = node.get_meta("item")
			in_basket.remove_at(i)
			counts[item] -= 1
			Sounds.play("pop")
			till.add(-ShopOrders.VEGETABLES[item][1], BASKET + Vector2(0, -190))
			node.z_index = 20
			put_away(node, shelf_of(item).at)
			_arrange()
			return true
	return false


func _check() -> void:
	if is_right():
		_bubble.create_tween().tween_property(_bubble, "modulate:a", 0.0, 0.3)
		ok.hide()
		var goods: Array[Node2D] = in_basket.duplicate()
		for part: Node2D in get_children():
			if part is Sprite2D and part.position.distance_to(BASKET) < 70.0:
				goods.append(part)
		all_right(goods)
		return
	_wrong += 1
	Sounds.play("undo")
	customer.shake()
	for vegetable in _rows:
		_rows[vegetable].queue_redraw()
		if counts[vegetable] != order["counts"][vegetable]:
			wiggle(_rows[vegetable])
	# What nobody has asked for.
	for node in in_basket:
		if not node.get_meta("item") in _rows:
			wiggle(node)


func hint() -> PackedVector2Array:
	if busy:
		return []
	for node in in_basket:
		if counts[node.get_meta("item")] > order["counts"].get(node.get_meta("item"), 0) and is_helping():
			return [_last_of(node.get_meta("item"))]
	for vegetable: String in order["counts"]:
		if counts[vegetable] < order["counts"][vegetable]:
			return [shelf_of(vegetable).at, BASKET + Vector2(0, -50)] if is_helping() or in_basket.is_empty() else []
	return [ok.position] if is_helping() else []


func _last_of(item: String) -> Vector2:
	for i in range(in_basket.size() - 1, -1, -1):
		if in_basket[i].get_meta("item") == item:
			return in_basket[i].position
	return ok.position
