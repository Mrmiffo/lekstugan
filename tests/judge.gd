extends SceneTree
## Measures how well freehand letters are judged, with simulated writing. Run:
##   <godot> --headless --path . --script tests/judge.gd
## 1. Letters written well, a bit and very wobbly must be accepted.
## judge_mixed.gd shows which letters are taken for each other.

const ROUNDS := 60
var _random := RandomNumberGenerator.new()


func _init() -> void:
	_random.seed = 5
	var letters := LetterShapes.ALPHABET + LetterShapes.ALPHABET.to_lower()
	var bad := false
	for wobble in [0.0, 1.0, 1.5]:
		var fails: Array[String] = []
		var total := 0
		for letter in letters:
			var ok := 0
			for i in ROUNDS:
				ok += int(_write(letter, letter, wobble))
			total += ok
			if ok < ROUNDS * (0.9 if wobble < 1.5 else 0.75):
				fails.append("%s %d%%" % [letter, ok * 100 / ROUNDS])
		var share := total * 100.0 / ROUNDS / letters.length()
		print("wobble %.1f: %.1f%% accepted. Weak: %s" % [wobble, share, ", ".join(fails)])
		bad = bad or share < {0.0: 100.0, 1.0: 97.0, 1.5: 85.0}[wobble]
	print("JUDGE: ", "FAILED" if bad else "OK")
	quit(1 if bad else 0)


## True if every stroke is accepted, and the letter is finished with the last one.
func _write(written: String, wanted: String, wobble: float, backwards := false) -> bool:
	var tried := LetterTry.new(wanted, Vector2(60, 0))
	for stroke in _strokes(written, wobble, backwards):
		if tried.is_done() and not tried.may_go_on():
			return false
		var result := tried.judge(stroke)
		if result["cost"] > 1.0:
			return false
		tried.take(result)
	return tried.is_done()


## The letter as somebody might write it.
func _strokes(written: String, wobble: float, backwards := false) -> Array[PackedVector2Array]:
	var size := 1.0 + _random.randf_range(-0.14, 0.14) * wobble
	var wide := size * (1.0 + _random.randf_range(-0.1, 0.1) * wobble)
	var lean := _random.randf_range(-0.07, 0.07) * wobble
	var at := Vector2(60 + _random.randf_range(-30, 30) * wobble, _random.randf_range(-7, 7) * wobble)
	var letter := Transform2D(Vector2(wide, 0), Vector2(lean * size, size), at)
	var strokes: Array[PackedVector2Array] = []
	var last := -1
	for part in LetterShapes.parts(written):
		# Now and then the finger is lifted between two parts of a stroke.
		if part.stroke == last and _random.randf() > 0.3:
			strokes[-1].append_array(part.points)
		else:
			strokes.append(part.points.duplicate())
		last = part.stroke
	for i in strokes.size():
		if backwards:
			strokes[i].reverse()
		strokes[i] = _wobbly(letter * strokes[i], wobble)
	return strokes


## Each stroke lands a little wrong, is a bit too long or short, and sways.
func _wobbly(stroke: PackedVector2Array, wobble: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var middle := LetterTry._middle(stroke)
	var slip := Vector2(_random.randf_range(-5, 5), _random.randf_range(-5, 5)) * wobble
	var turn := _random.randf_range(-0.07, 0.07) * wobble
	var grow := 1.0 + _random.randf_range(-0.08, 0.08) * wobble
	var phase := Vector2(_random.randf(), _random.randf()) * TAU
	var speed := _random.randf_range(0.03, 0.09)
	for i in stroke.size():
		var sway := Vector2(sin(i * 2.0 * speed + phase.x), cos(i * 2.4 * speed + phase.y)) * 2.6 * wobble
		var shake := Vector2(_random.randfn(), _random.randfn()) * 0.5 * wobble
		out.append((stroke[i] - middle).rotated(turn) * grow + middle + slip + sway + shake)
	return out
