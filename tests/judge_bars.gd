extends "res://tests/judge_people.gd"
## Measures letters with a bar, as children make them: first the rest, like an upside down V, and then the bar,
## which can be high or low, long or short, and a bit askew. Run:
##   <godot> --headless --path . --script tests/judge_bars.gd

const BARS_ROUNDS := 150
## Everything but the bar, in one or more strokes, then the bar: how high and low, from and to where.
## An A gets its bar between the legs. What comes after the bar is last.
const LETTERS: Dictionary[String, Dictionary] = {
	"A": {"ways": ["M0 100 L35 0 L70 100", "M35 0 L0 100 ; M35 0 L70 100", "M0 100 L35 0 ; M35 0 L70 100"], "high": 40.0, "low": 86.0},
	"Å": {"ways": ["M0 100 L35 0 L70 100"], "high": 40.0, "low": 86.0, "after": "R 35 -18 11"},
	"Ä": {"ways": ["M0 100 L35 0 L70 100"], "high": 40.0, "low": 86.0, "after": "D 21 -15 ; D 49 -15"},
	"H": {"ways": ["M0 0 L0 100 ; M58 0 L58 100"], "high": 30.0, "low": 70.0, "from": 0.0, "to": 58.0},
	"E": {"ways": ["M0 0 L0 100 ; M0 0 L50 0", "M50 0 L0 0 L0 100"], "high": 32.0, "low": 66.0, "from": 0.0, "to": 40.0, "after": "M0 100 L50 100"},
	"F": {"ways": ["M0 0 L0 100 ; M0 0 L50 0", "M50 0 L0 0 L0 100"], "high": 32.0, "low": 70.0, "from": 0.0, "to": 36.0},
	"f": {"ways": ["M36 5 C28 -5 13 -1 13 22 L13 100"], "high": 26.0, "low": 56.0, "from": -3.0, "to": 31.0},
	"t": {"ways": ["M13 14 L13 82 C13 101 26 105 36 93"], "high": 28.0, "low": 52.0, "from": -3.0, "to": 33.0},
}
## Not a bar on an A: beside it, above, below, straight down, and a big ring.
const NOT_BARS: Array[String] = ["M95 60 L130 60", "M10 -22 L60 -22", "M0 122 L70 122", "M35 10 L35 95", "O 35 60 30 30 -90 -450", "M5 45 L65 95"]


func _init() -> void:
	_random.seed = 3
	var bad := false
	for letter in LETTERS:
		var results: Dictionary[String, int] = {}
		for i in BARS_ROUNDS:
			var result := _with_bar(letter, LETTERS[letter])
			results[result] = results.get(result, 0) + 1
		var ok: int = results.get("ok", 0)
		print("%s: %.1f%% accepted. %s" % [letter, ok * 100.0 / BARS_ROUNDS, results])
		bad = bad or ok < BARS_ROUNDS * 0.93 or results.has("taken away")
	var wrong: Dictionary[String, int] = {}
	for n in NOT_BARS.size():
		for i in 20:
			var tried := LetterTry.new("A", Vector2(60, 0))
			var place := _place()
			for part in LetterShapes._read("M0 100 L35 0 L70 100 ; " + NOT_BARS[n]):
				var result := tried.judge(_soft(_wobbly(place * part.points, 0.5)))
				if result["cost"] <= 1.0:
					tried.take(result)
			if tried.is_done():
				wrong[NOT_BARS[n]] = wrong.get(NOT_BARS[n], 0) + 1
	print("Not bars, but taken as one, of 20 each: ", wrong)
	# The whole letter may still fit if it's twisted a bit, so a few of the most similar ones get through.
	bad = bad or wrong.values().any(func(count: int) -> bool: return count > 6)
	print("JUDGE: ", "FAILED" if bad else "OK")
	quit(1 if bad else 0)


func _place() -> Transform2D:
	var high := _random.randf_range(0.5, 1.0)
	return Transform2D(Vector2(high * _random.randf_range(0.75, 1.25), 0), Vector2(_random.randf_range(-0.1, 0.1) * high, high),
			Vector2(60 + _random.randf_range(-20, 20), _random.randf_range(5, 30)))


func _with_bar(letter: String, about: Dictionary) -> String:
	var place := _place()
	var tried := LetterTry.new(letter, Vector2(60, 0))
	var y := _random.randf_range(about["high"], about["low"])
	var from: float = about.get("from", 35.0 - 0.35 * y) - _random.randf_range(-6.0, 16.0)
	var to: float = about.get("to", 35.0 + 0.35 * y) + _random.randf_range(-6.0, 16.0)
	var askew := _random.randf_range(-0.12, 0.12) * (to - from)
	var way: String = about["ways"][_random.randi() % about["ways"].size()]
	# Read together, or each of them would be moved to the left edge.
	var parts := LetterShapes._read("%s ; M%f %f L%f %f%s" % [way, from, y - askew, to, y + askew, " ; " + about["after"] if about.has("after") else ""])
	var bar := way.count(";") + 1
	for part in parts:
		# Everything goes away when she's slow with the bar.
		if part.stroke == bar and tried.stopped_short():
			return "taken away"
		var stroke := place * part.points
		if part.stroke <= bar:
			if part.stroke == bar and _random.randf() < 0.25:
				stroke.reverse()
			stroke = _soft(_wobbly(stroke, 0.5))
		var result := tried.judge(stroke)
		if result["cost"] > 1.0:
			return ["rest refused", "bar refused", "refused after the bar"][signi(part.stroke - bar) + 1]
		tried.take(result)
	return "ok" if tried.is_done() else "not finished"
