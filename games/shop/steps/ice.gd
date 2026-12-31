extends ShopStep
## The customer shows which ice cream it should be: these flavours, and this on top.

const TIP := Vector2(1130, 735)

var cone: IceCream
## What is still missing.
var flavours: Array[String] = []
var toppings: Array[String] = []

var _bubble: Node2D
var _holder: Sprite2D


func start() -> void:
	flavours.assign(order["flavours"])
	toppings.assign(order["toppings"])
	var x := 130.0
	for flavour in ShopOrders.FLAVOURS:
		add_sprite("tub_" + flavour, Vector2(x, 925), 174)
		_add_price(ShopOrders.SCOOP, Vector2(x, 1034))
		add_shelf(flavour, Vector2(x, 930), Vector2(102, 125))
		x += 208.0
	x = 1395.0
	for topping in ShopOrders.TOPPINGS:
		add_sprite("jar_" + topping, Vector2(x, 915), 178)
		_add_price(ShopOrders.TOPPINGS[topping][1], Vector2(x, 1034))
		add_shelf(topping, Vector2(x, 930), Vector2(76, 125))
		x += 154.0
	cone = IceCream.create()
	cone.position = TIP
	add_child(cone)
	_holder = add_sprite("holder", TIP + Vector2(0, 5), 92)
	_bubble = add_bubble(Rect2(425, 125, 400, 440))
	var wish := IceCream.create(order["flavours"], order["toppings"])
	var high: float = 250.0 + 92.0 * order["flavours"].size() + 110.0
	wish.scale = Vector2.ONE * minf(395.0 / high, 0.86)
	wish.position = Vector2(0, high * wish.scale.y / 2.0)
	_bubble.add_child(wish)


func _add_price(price: int, at: Vector2) -> void:
	var tag := ShopArt.price_tag(price)
	tag.position = at
	add_child(tag)


func open() -> void:
	super()
	Sounds.play("plop", 1.3)
	show_popping(_bubble)


func make(item: String) -> Node2D:
	var node := Node2D.new()
	node.add_child(ShopArt.sprite("scoop_" + item, 146) if item in ShopOrders.FLAVOURS else ShopArt.sprite("top_" + item, 130))
	say(ShopOrders.FLAVOURS[item] if item in ShopOrders.FLAVOURS else ShopOrders.TOPPINGS[item][0], Vector2(625, 665), 84)
	return node


func target() -> Rect2:
	return Rect2(TIP + Vector2(-230, -660), Vector2(460, 730))


func accepts(item: String) -> bool:
	return item in flavours or (item in toppings and not cone.flavours.is_empty())


func give(item: String, node: Node2D) -> void:
	var is_scoop := item in flavours
	if is_scoop:
		flavours.erase(item)
	else:
		toppings.erase(item)
	node.queue_free()
	if is_scoop:
		cone.add_scoop(item)
		Sounds.play("plop")
		till.add(ShopOrders.SCOOP, TIP + cone.top() + Vector2(190, 0))
	else:
		cone.add_topping(item)
		Sounds.play({"sprinkles": "rattle", "sauce": "squeeze"}.get(item, "drop"))
		till.add(ShopOrders.TOPPINGS[item][1], TIP + cone.top() + Vector2(190, 0))
		if item == "sprinkles":
			splash(TIP + cone.top() + Vector2(0, -80), Color("ff8fab"), 10, 260)
	cone.scale = Vector2(1.08, 0.92)
	cone.create_tween().tween_property(cone, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if flavours.is_empty() and toppings.is_empty():
		_bubble.create_tween().tween_property(_bubble, "modulate:a", 0.0, 0.3)
		all_right([cone] as Array[Node2D])


func hint() -> PackedVector2Array:
	if busy:
		return []
	# As in the picture: from below.
	var next: String = flavours[0] if not flavours.is_empty() else toppings[0]
	return [shelf_of(next).at, TIP + cone.top() + Vector2(0, -60)]
