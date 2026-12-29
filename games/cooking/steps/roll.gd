extends CookStep
## Roll the dough flat. Options: shape (half the size when it's done).

const MIDDLE := Vector2(960, 610)
const DISTANCE := 4200.0

var _pin: Sprite2D
var _rolled := 0.0
var _last := Vector2.ZERO
var _rolling := false


func start() -> void:
	_pin = add_picture("pin", MIDDLE + Vector2(0, 260), 250)


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	_rolling = true
	_last = at


func drag(at: Vector2) -> void:
	if not _rolling:
		return
	var moved := at - _last
	_last = at
	_pin.position = at.clamp(MIDDLE - Vector2(500, 330), MIDDLE + Vector2(500, 330))
	if absf(at.y - MIDDLE.y) < 420.0:
		if moved.length() > 1.0:
			Sounds.hold("roll", 0.4 + moved.length() / 70.0)
		_rolled = minf(_rolled + moved.length() / DISTANCE, 1.0)
		queue_redraw()
	if _rolled >= 1.0:
		_rolling = false
		finish()


func release(_at: Vector2) -> void:
	_rolling = false


func hint() -> PackedVector2Array:
	return [MIDDLE + Vector2(0, 250), MIDDLE - Vector2(0, 250), MIDDLE + Vector2(0, 250)]


func _draw() -> void:
	# Flour on the table.
	for i in 40:
		var at := MIDDLE + Vector2.from_angle(i * 2.4) * Vector2(780, 400) * sqrt((i + 0.5) / 40.0)
		draw_circle(at, 5.0 + i % 4 * 3.0, Color(1, 1, 1, 0.5))
	var half := Vector2(170, 150).lerp(options["shape"], _rolled)
	var points := PackedVector2Array()
	for i in 60:
		var angle := TAU * i / 60.0
		# Lumpy at first, even when it's rolled out.
		var bump := 1.0 + 0.05 * (1.0 - _rolled) * sin(angle * 5.0) + 0.012 * sin(angle * 9.0)
		points.append(MIDDLE + Vector2.from_angle(angle) * half * bump)
	CookArt.fill(self, points, dish.dough, CookArt.LINE)
	CookArt.fill_oval(self, MIDDLE - half * 0.2, half.x * 0.6, half.y * 0.55, dish.dough.lightened(0.3))
