extends CookStep
## Drag things into the bowl, pot or onto the plate. Options: items (from the pantry), vessel.

const OPENING := Vector2(960, 640)
const SLOTS := {1: [330], 2: [330, 1590], 3: [175, 455, 1700], 4: [175, 455, 1465, 1745]}

var _vessel: CookVessel
var _items: Array[Node2D] = []
var _held: Node2D
var _offset := Vector2.ZERO
var _pouring := false


func start() -> void:
	_vessel = add_vessel(options.get("vessel", "bowl"), OPENING)
	var names: Array = options["items"]
	for i in names.size():
		_add_item(CookRecipes.PANTRY[names[i]], Vector2(SLOTS[names.size()][i], 790))


func press(at: Vector2) -> void:
	if _pouring:
		return
	for item in _items:
		if at.distance_to(item.position) < 190.0 and (_held == null
				or at.distance_to(item.position) < at.distance_to(_held.position)):
			_held = item
	if _held:
		_offset = _held.position - at
		_held.z_index = 10
		Sounds.play("pop")


func drag(at: Vector2) -> void:
	if _held == null:
		return
	_held.position = at + _offset
	if absf(_held.position.x - OPENING.x) < 330.0 and _held.position.y < 800.0:
		_pour(_held)
		_held = null


func release(_at: Vector2) -> void:
	if _held:
		Sounds.play("drop")
		_held.z_index = 0
		_held.create_tween().tween_property(_held, "position", _held.get_meta("home"), 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_held = null


func hint() -> PackedVector2Array:
	if _pouring or _items.is_empty():
		return []
	return [_items[0].position, OPENING - Vector2(0, 160)]


func _add_item(thing: Dictionary, at: Vector2) -> void:
	var item := Node2D.new()
	item.position = at
	item.set_meta("home", at)
	item.set_meta("thing", thing)
	add_child(item)
	if thing.has("art"):
		var picture := add_picture(thing["art"], Vector2.ZERO, 250)
		picture.reparent(item, false)
	else:
		var full := CookDish.Contents.new()
		for i in 4:
			full.add(thing["color"], thing["kind"], 5)
		var bowl := CookVessel.create("small", full)
		bowl.scale = Vector2.ONE * 1.15
		item.add_child(bowl)
	var label := CookArt.label(thing["word"], 48)
	item.add_child(label)
	label.reset_size()
	label.position = Vector2(-label.size.x / 2.0, 135)
	item.set_meta("label", label)
	_items.append(item)


func _pour(item: Node2D) -> void:
	_pouring = true
	_items.erase(item)
	var thing: Dictionary = item.get_meta("thing")
	(item.get_meta("label") as Label).hide()
	say(thing["word"], Vector2(960, 200))
	var tween := create_tween()
	if thing.has("whole"):
		tween.tween_property(item, "position", Vector2(960, 380), 0.2)
		tween.tween_property(item, "position", OPENING, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(item, "scale", Vector2.ONE * 0.6, 0.3)
		tween.tween_callback(func() -> void:
			item.hide()
			Sounds.play("plop")
			splash(OPENING, thing["color"], 12)
			_vessel.contents.add(thing["color"], thing["kind"]))
	else:
		tween.tween_property(item, "position", Vector2(1120, 380), 0.25)
		tween.parallel().tween_property(item, "rotation", -2.0, 0.35)
		tween.tween_callback(_stream.bind(Vector2(1010, 420), thing["color"]))
		tween.tween_callback(_sound_of.bind(thing))
		tween.tween_interval(0.35)
		for i in 3:
			tween.tween_callback(_fill.bind(thing, 3))
			tween.tween_interval(0.2)
		tween.tween_property(item, "position", Vector2(1500, -300), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		item.queue_free()
		_pouring = false
		if _items.is_empty():
			finish())


func _fill(thing: Dictionary, count: int) -> void:
	var contents := _vessel.contents
	var before := contents.level
	contents.add(thing["color"], thing["kind"], count)
	contents.level = minf(before + 0.075, 1.0) if before > 0.0 else 0.2


func _sound_of(thing: Dictionary) -> void:
	if thing.has("wet"):
		Sounds.hold("pour", 1.0, 0.9)
	elif thing["kind"] == "soft":
		Sounds.hold("powder", 1.0, 0.9)
	else:
		Sounds.play("rattle")


func _stream(from: Vector2, color: Color) -> void:
	var bits := CPUParticles2D.new()
	bits.position = from
	bits.z_index = 5
	bits.amount = 60
	bits.lifetime = 0.32
	bits.one_shot = true
	bits.explosiveness = 0.0
	bits.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bits.emission_rect_extents = Vector2(26, 8)
	bits.direction = Vector2.DOWN
	bits.spread = 6.0
	bits.initial_velocity_min = 380.0
	bits.initial_velocity_max = 480.0
	bits.gravity = Vector2(0, 1500)
	bits.texture = CookArt.texture("crumb")
	bits.scale_amount_min = 0.2
	bits.scale_amount_max = 0.45
	bits.color = color
	add_child(bits)
	bits.emitting = true
	# One-shot particles are born over one lifetime: repeat for the whole pour.
	var repeat := bits.create_tween()
	for i in 2:
		repeat.tween_interval(0.34)
		repeat.tween_callback(bits.restart)
	repeat.tween_interval(0.7)
	repeat.tween_callback(bits.queue_free)
