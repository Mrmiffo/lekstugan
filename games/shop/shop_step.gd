class_name ShopStep
extends CookStep
## What she does for a customer: first serving, then giving change. The customer and the till stay where they are,
## and everything else is here. She takes things from the shelves (add_shelf) and puts them in target().
## A tap is enough: then it flies there by itself.

class Shelf:
	var item: String
	var at: Vector2
	var half: Vector2


const OK_SIZE := 88.0
const TAP := 40.0

var order: Dictionary
var customer: ShopCustomer
var till: ShopTill
var guided := true
var shelves: Array[Shelf] = []
## True while something happens that she has to wait for.
var busy := true
var ok: Node2D

var _held: Node2D
var _from: Shelf
var _start := Vector2.ZERO


## The customer has arrived.
func open() -> void:
	busy = false


# --- For each step to fill in ---

func make(_item: String) -> Node2D:
	return null


func target() -> Rect2:
	return Rect2()


func accepts(_item: String) -> bool:
	return true


func give(_item: String, _node: Node2D) -> void:
	pass


func refuse(_item: String) -> void:
	Sounds.play("undo")
	customer.shake()


## Something else than a shelf. True if there was something.
func touched(_at: Vector2) -> bool:
	return false


# --- Fingers ---

func add_shelf(item: String, at: Vector2, half: Vector2) -> void:
	var shelf := Shelf.new()
	shelf.item = item
	shelf.at = at
	shelf.half = half
	shelves.append(shelf)


func shelf_of(item: String) -> Shelf:
	for shelf in shelves:
		if shelf.item == item:
			return shelf
	return null


func press(at: Vector2) -> void:
	if busy or touched(at):
		return
	for shelf in shelves:
		if Rect2(shelf.at - shelf.half, shelf.half * 2.0).has_point(at):
			_from = shelf
			_start = at
			_held = make(shelf.item)
			_held.position = at
			_held.z_index = 20
			add_child(_held)
			pop(_held, 1.0)
			Sounds.play("pop")
			return


func drag(at: Vector2) -> void:
	if _held:
		_held.position = at


func release(at: Vector2) -> void:
	if _held == null:
		return
	var node := _held
	_held = null
	var is_there := target().has_point(at)
	if is_there or at.distance_to(_start) < TAP:
		if accepts(_from.item):
			give(_from.item, node)
			return
		refuse(_from.item)
	else:
		Sounds.play("drop")
	put_away(node, _from.at)


func put_away(node: Node2D, to: Vector2) -> void:
	var back := fly(node, to, 0.3)
	back.parallel().tween_property(node, "scale", node.scale * 0.5, 0.3)
	back.tween_callback(node.queue_free)


func fly(node: Node2D, to: Vector2, seconds := 0.25) -> Tween:
	var tween := node.create_tween()
	tween.tween_property(node, "position", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tween


# --- Small parts ---

func add_ok(at: Vector2) -> void:
	ok = Node2D.new()
	ok.position = at
	ok.draw.connect(func() -> void:
		ok.draw_circle(Vector2.ZERO, OK_SIZE, ShopArt.INK, true, -1.0, true)
		ok.draw_circle(Vector2.ZERO, OK_SIZE - 7, Color("359a72"), true, -1.0, true)
		ok.draw_circle(Vector2(-4, -7), OK_SIZE - 15, Color("5cc796"), true, -1.0, true)
		CookArt.stamp(ok, CHECK, Vector2.ZERO, OK_SIZE * 1.35))
	add_child(ok)


func is_ok_touched(at: Vector2) -> bool:
	return ok and ok.visible and at.distance_to(ok.position) < OK_SIZE + 24.0


func add_sprite(art: String, at: Vector2, height: float) -> Sprite2D:
	var sprite := ShopArt.sprite(art, height)
	sprite.position = at
	add_child(sprite)
	return sprite


## What the customer says, in a white bubble. Put pictures in it.
func add_bubble(area: Rect2) -> Node2D:
	var bubble := Node2D.new()
	bubble.position = area.get_center()
	var half := area.size / 2.0
	bubble.draw.connect(func() -> void:
		var tail := PackedVector2Array([Vector2(-half.x + 12, -20), Vector2(-half.x - 62, 34), Vector2(-half.x + 12, 50)])
		CookArt.box(bubble, Rect2(-half, area.size), Color("fffdf8"), 48, 8)
		bubble.draw_colored_polygon(tail, Color("fffdf8"))
		bubble.draw_polyline(PackedVector2Array([tail[0] - Vector2(8, 0), tail[1], tail[2] - Vector2(8, 0)]), ShopArt.INK, 8.0, true))
	add_child(bubble)
	bubble.hide()
	return bubble


func add_words(on: Node2D, words: String, at: Vector2, font_size: int) -> Label:
	return ShopArt.words(on, words, at, font_size)


func set_words(label: Label, words: String, at: Vector2) -> void:
	label.text = words
	label.set_meta("at", at)
	ShopArt.center(label)


func show_popping(node: Node2D) -> void:
	node.show()
	pop(node, 1.0)


func wiggle(node: Node2D) -> void:
	var tween := node.create_tween().set_trans(Tween.TRANS_SINE)
	for turn: float in [-0.12, 0.12, -0.08, 0.0]:
		tween.tween_property(node, "rotation", turn, 0.09)


## False when she has left in the meantime.
func after(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree() and not is_done


## The customer is happy with everything.
func all_right(goods: Array[Node2D]) -> void:
	busy = true
	customer.mood = "happy"
	customer.hop()
	Sounds.play("done")
	if not await after(0.7):
		return
	for one in goods:
		one.z_index = 8
		var away := fly(one, customer.position + Vector2(60, 90), 0.5)
		away.parallel().tween_property(one, "scale", one.scale * 0.35, 0.5)
		away.tween_callback(one.hide)
	if await after(0.75):
		finish()
