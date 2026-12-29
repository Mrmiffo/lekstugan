class_name CareView
extends Control
## Somebody who has hurt themselves, up close, and what's in the ambulance's bag. She drags the right thing to them.
## They think of what they need. The wrong thing just goes back to its place.

signal finished

## What hurts, what helps, and how it looks when it's on. Where, and how wide, is measured in the drawing of the
## person, which is 128 x 176: the same places on all of them.
const SORES: Dictionary[String, Dictionary] = {
	"knee": {"thing": "plaster", "on": "plaster", "at": Vector2(75.5, 139), "wide": 25.0, "sore_wide": 17.0},
	"arm": {"thing": "bandage", "on": "bandage_on", "at": Vector2(36, 101), "wide": 29.0, "sore_wide": 20.0},
	"head": {"thing": "ice", "on": "ice", "at": Vector2(82, 23), "wide": 34.0, "sore_wide": 26.0},
	"tears": {"thing": "teddy", "on": "teddy", "at": Vector2(64, 98), "wide": 44.0, "sore_wide": 34.0, "sore_at": Vector2(64, 52)},
}
const PERSON := Vector2(128, 176)
const HINT_AFTER := 3.0

var who := 1
## What still hurts. The first one is what they are thinking of.
var left: Array[String] = []

var _body: Node2D
var _person: Sprite2D
var _sores: Dictionary[String, Sprite2D] = {}
var _bubble: Sprite2D
var _wish: Sprite2D
var _things: Dictionary[String, Sprite2D] = {}
var _cards: Array[Panel] = []
var _hand: Sprite2D
var _finger := -1
var _held := ""
var _idle := 0.0
var _busy := false


static func create(new_who: int, sores: Array[String]) -> CareView:
	var view := CareView.new()
	view.who = new_who
	view.left = sores.duplicate()
	return view


func _ready() -> void:
	var paper := WritingGame.make_card(Vector2.ZERO, 50)
	(paper.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("e2f6f3")
	add_child(paper)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_body = Node2D.new()
	add_child(_body)
	_person = _sprite("patient_%d_sad" % who, PERSON.x)
	_person.position = PERSON / 2.0
	_body.add_child(_person)
	for sore in left:
		var about := SORES[sore]
		var mark := _sprite("sore_" + sore, about["sore_wide"])
		mark.position = about.get("sore_at", about["at"])
		_body.add_child(mark)
		_sores[sore] = mark
	_bubble = _sprite("bubble", 1.0)
	add_child(_bubble)
	_wish = Sprite2D.new()
	add_child(_wish)
	for sore: String in SORES:
		var card := WritingGame.make_card(Vector2.ZERO, 40)
		add_child(card)
		_cards.append(card)
	for sore: String in SORES:
		var thing := _sprite(SORES[sore]["thing"], 1.0)
		thing.z_index = 10
		add_child(thing)
		_things[SORES[sore]["thing"]] = thing
	_hand = Sprite2D.new()
	_hand.texture = CookArt.texture("hand")
	# The tip of the finger is at the position.
	_hand.offset = Vector2(50, 160)
	_hand.scale = Vector2.ONE * 0.62
	_hand.z_index = 50
	_hand.hide()
	add_child(_hand)
	gui_input.connect(_on_input)
	resized.connect(_place)
	_place()


func _sprite(art: String, wide: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(CityMap.ART % art)
	_widen(sprite, wide)
	return sprite


static func _widen(sprite: Sprite2D, wide: float) -> void:
	sprite.scale = Vector2.ONE * wide / sprite.texture.get_width()


## Pixels for each unit of the drawing.
func unit() -> float:
	return size.y * 0.9 / PERSON.y


func thing_wide() -> float:
	return size.y * 0.19


func home_of(thing: String) -> Vector2:
	var i := _things.keys().find(thing)
	return Vector2(size.x * 0.86, size.y * (0.14 + 0.24 * i))


## The middle of the sore place, or of where the thing goes.
func place_of(sore: String) -> Vector2:
	return _body.position + (SORES[sore]["at"] as Vector2) * unit()


func _place() -> void:
	if size.y < 100.0:
		return
	_body.scale = Vector2.ONE * unit()
	_body.position = Vector2(size.x * 0.45, size.y * 0.5) - PERSON * unit() / 2.0
	_widen(_bubble, size.y * 0.42)
	_bubble.position = Vector2(size.x * 0.45 - unit() * 70.0, size.y * 0.24)
	_wish.position = _bubble.position + Vector2(0, -size.y * 0.02)
	for i in _cards.size():
		_cards[i].size = Vector2(size.y * 0.3, size.y * 0.22)
	for thing in _things:
		_widen(_things[thing], thing_wide())
		if thing != _held:
			_things[thing].position = home_of(thing)
		var card := _cards[_things.keys().find(thing)]
		card.position = home_of(thing) - card.size / 2.0
	_show_wish()


func _show_wish() -> void:
	if left.is_empty():
		return
	_wish.texture = load(CityMap.ART % SORES[left[0]]["thing"])
	_widen(_wish, size.y * 0.19)
	var full := _wish.scale
	_wish.scale = full * 0.3
	_wish.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_wish, "scale", full, 0.35)


func _on_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and not _busy:
			for thing in _things:
				if _cards[_things.keys().find(thing)].get_rect().has_point(event.position):
					_finger = event.index
					_held = thing
					_idle = 0.0
					Sounds.play("pop")
					_widen(_things[thing], thing_wide() * 1.25)
					_things[thing].position = event.position
		elif not event.pressed and event.index == _finger:
			_drop(event.position)
	elif event is InputEventScreenDrag and event.index == _finger:
		_things[_held].position = event.position


func _notification(what: int) -> void:
	# The finger's release may never come.
	if what == NOTIFICATION_APPLICATION_PAUSED and _finger != -1:
		_drop(Vector2(-1000, -1000))


func _drop(at: Vector2) -> void:
	var thing := _held
	_finger = -1
	_held = ""
	_idle = 0.0
	# Anywhere on the person will do.
	var on_person := Rect2(_body.position, PERSON * unit()).grow(20.0).has_point(at)
	for sore in left:
		if on_person and SORES[sore]["thing"] == thing:
			_help(sore)
			return
	var back := _things[thing].create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	back.tween_property(_things[thing], "position", home_of(thing), 0.35)
	_widen(_things[thing], thing_wide())
	if on_person:
		# Look here: this is what they need.
		Sounds.play("undo")
		var full := Vector2.ONE * size.y * 0.42 / _bubble.texture.get_width()
		var jump := _bubble.create_tween()
		jump.tween_property(_bubble, "scale", full * 1.12, 0.12)
		jump.tween_property(_bubble, "scale", full, 0.2)


func _help(sore: String) -> void:
	_busy = true
	left.erase(sore)
	var about := SORES[sore]
	var thing := _things[about["thing"]]
	var on := _sprite(about["on"], about["wide"])
	on.position = (thing.position - _body.position) / unit()
	var full := on.scale
	on.scale = full * 1.4
	_body.add_child(on)
	var settle := on.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	settle.tween_property(on, "position", about["at"], 0.3)
	settle.parallel().tween_property(on, "scale", full, 0.3)
	_sores[sore].create_tween().tween_property(_sores[sore], "modulate:a", 0.0, 0.3)
	# There's more of it in the bag.
	thing.position = home_of(about["thing"])
	_widen(thing, thing_wide())
	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree():
		return
	Sounds.play("stamp")
	Sounds.play("done")
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	if not left.is_empty():
		_busy = false
		_show_wish()
		return
	_bubble.hide()
	_wish.hide()
	_person.texture = load(CityMap.ART % ("patient_%d_happy" % who))
	Sounds.play("sparkle")
	Party.burst(self, _bubble.position)
	await get_tree().create_timer(1.5).timeout
	if is_inside_tree():
		finished.emit()


func _process(delta: float) -> void:
	if _finger == -1 and not _busy:
		_idle += delta
	_hand.visible = _idle > HINT_AFTER and _finger == -1 and not _busy
	if not _hand.visible:
		return
	# Takes the right thing to the right place, again and again.
	var part := clampf(fposmod((_idle - HINT_AFTER) / 1.9, 1.0) * 1.35, 0.0, 1.0)
	_hand.position = home_of(SORES[left[0]]["thing"]).lerp(place_of(left[0]), smoothstep(0.0, 1.0, part))
