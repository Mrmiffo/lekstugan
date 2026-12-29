extends CookStep
## Stir until it's smooth. Options: color (when it's done), vessel, tool.

const OPENING := Vector2(960, 640)
## How far the whisk has to travel.
const DISTANCE := 6500.0

var _vessel: CookVessel
var _tool: Sprite2D
var _from: Color
var _stirred := 0.0
var _last := Vector2.ZERO
var _stirring := false


func start() -> void:
	var kind: String = options.get("vessel", "bowl")
	_vessel = add_vessel(kind, OPENING)
	_from = _vessel.contents.color
	_tool = add_picture(options.get("tool", "whisk"), _in_bowl(OPENING), 460)
	# Held by the handle: the tip is where the finger is.
	_tool.offset = Vector2(0, -_tool.texture.get_height() * 0.44)


func press(at: Vector2) -> void:
	_stirring = true
	_last = _in_bowl(at)
	_tool.position = _last


func drag(at: Vector2) -> void:
	if not _stirring:
		return
	var to := _in_bowl(at)
	var moved := to - _last
	_last = to
	_tool.position = to
	_tool.rotation = lerpf(_tool.rotation, (to.x - OPENING.x) * 0.0009, 0.3)
	_stirred += moved.length()
	if moved.length() > 1.0:
		Sounds.hold("stir", 0.35 + moved.length() / 60.0)
	# Follows the direction she stirs in.
	var out := to - OPENING
	_vessel.spin += signf(out.cross(moved)) * moved.length() / 260.0
	var share := minf(_stirred / DISTANCE, 1.0)
	_vessel.contents.smooth = share
	_vessel.contents.color = _from.lerp(options["color"], share)
	if share >= 1.0:
		_stirring = false
		if options.get("vessel", "bowl") == "bowl":
			dish.dough = options["color"]
		splash(OPENING, options["color"], 14)
		finish()


func release(_at: Vector2) -> void:
	_stirring = false


func hint() -> PackedVector2Array:
	return CookArt.oval(OPENING + Vector2(0, 10), _vessel.rx * 0.6, _vessel.rx * 0.2)


func _in_bowl(at: Vector2) -> Vector2:
	var half := Vector2(_vessel.rx * 0.72, _vessel.rx * _vessel.view * 0.6)
	return OPENING + Vector2(0, 14) + ((at - OPENING) / half).limit_length(1.0) * half
