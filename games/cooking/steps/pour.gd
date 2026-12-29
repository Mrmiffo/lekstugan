extends CookStep
## Hold the bowl over the tins and it pours by itself. Options: into, count, from.

const TILT := -0.95
const SIZE := 0.62
const FILL_TIME := {"tin": 1.8, "cup": 0.9, "deep_plate": 1.8}

var _source: CookVessel
var _targets: Array[CookVessel] = []
var _stream: Node2D
var _held := false
var _offset := Vector2.ZERO
var _into: CookVessel
var _full := 1.0


func start() -> void:
	var into: String = options["into"]
	var count: int = options.get("count", 1)
	for i in count:
		var contents: CookDish.Contents = dish.pan(into) if count == 1 else CookDish.Contents.new()
		var target := CookVessel.create(into, contents)
		target.position = Vector2(760 + (i - (count - 1) / 2.0) * 340, 770)
		add_child(target)
		_targets.append(target)
	_source = add_vessel(options.get("from", "bowl"), Vector2(1500, 480), SIZE)
	_source.contents.hot = false
	_source.contents.boiling = 0.0
	_full = _source.contents.level
	_stream = Node2D.new()
	_stream.draw.connect(_draw_stream)
	add_child(_stream)


func press(at: Vector2) -> void:
	if at.distance_to(_source.position + Vector2(0, 60)) < 300.0:
		_held = true
		_offset = _source.position - at


func drag(at: Vector2) -> void:
	if _held:
		# Never lower than the edge of the tins, so it always lands inside.
		_source.position = (at + _offset).clamp(Vector2(200, 250), Vector2(1750, 520))


func release(_at: Vector2) -> void:
	_held = false


func hint() -> PackedVector2Array:
	for target in _targets:
		if target.contents.level < 1.0:
			var grip := _source.position + Vector2(0, 60)
			return [grip, Vector2(target.position.x - _lip().x, 420) + Vector2(0, 60)]
	return []


func _process(delta: float) -> void:
	_into = null
	if _held and not is_done:
		for target in _targets:
			var off := absf(_source.position.x + _lip().x - target.position.x)
			if target.contents.level < 1.0 and off < maxf(target.rx * 0.75, 150.0):
				_into = target
				break
	_source.rotation = lerpf(_source.rotation, TILT if _into else 0.0, 1.0 - exp(-9.0 * delta))
	if _into and _source.rotation < TILT * 0.75:
		_fill(_into.contents, delta / FILL_TIME[options["into"]])
	_stream.queue_redraw()


func _fill(contents: CookDish.Contents, amount: float) -> void:
	Sounds.hold("pour")
	contents.color = _source.contents.color
	contents.smooth = _source.contents.smooth
	if contents.lumps.is_empty():
		for lump in _source.contents.lumps:
			if lump["kind"] == "chunk":
				contents.lumps.append(lump.duplicate())
	contents.level = minf(contents.level + amount, 1.0)
	var poured := 0.0
	for target in _targets:
		poured += target.contents.level / _targets.size()
	_source.contents.level = _full * (1.0 - poured * 0.98)
	if contents.level >= 1.0:
		Sounds.play("plop")
		splash(_into.position, contents.color, 8, 300)
		if poured >= 0.999:
			_held = false
			finish()


## Where the bowl pours from, seen from its middle, when it's tilted.
func _lip() -> Vector2:
	return Vector2(-_source.rx * SIZE, 0).rotated(TILT)


func _draw_stream() -> void:
	if _into == null or _source.rotation > TILT * 0.75:
		return
	var from := _source.position + Vector2(-_source.rx * SIZE, 0).rotated(_source.rotation)
	var to := Vector2(from.x - 14, _into.position.y + 10)
	var width := 34.0 + 6.0 * sin(Time.get_ticks_msec() * 0.02)
	_stream.draw_line(from, to, _source.contents.color.darkened(0.12), width + 8.0, true)
	_stream.draw_line(from, to, _source.contents.color, width, true)
	CookArt.fill_oval(_stream, to, 46, 15, _source.contents.color.lightened(0.2))
