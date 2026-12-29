extends "res://tests/judge.gd"
## Measures how well digits are read, with simulated writing. Run:
##   <godot> --headless --path . --script tests/judge_digits.gd
## 1. The right digit must be accepted, also when it's wobbly.
## 2. Another digit must be read as what it is, and almost never be taken for the right answer.


func _init() -> void:
	_random.seed = 7
	var all: Array[String] = []
	for digit in LetterShapes.DIGITS:
		all.append_array(DigitReader.ways(digit))
	var bad := false
	for wobble in [0.0, 1.0, 1.5]:
		var weak: Array[String] = []
		var total := 0
		for digit in all:
			var ok := 0
			for i in ROUNDS:
				ok += int(_read(digit, digit[0], wobble) == digit[0])
			total += ok
			if ok < ROUNDS * (0.95 if wobble < 1.5 else 0.8):
				weak.append("%s %d%%" % [digit, ok * 100 / ROUNDS])
		var share := total * 100.0 / ROUNDS / all.size()
		print("wobble %.1f: %.1f%% read right. Weak: %s" % [wobble, share, ", ".join(weak)])
		bad = bad or share < {0.0: 100.0, 1.0: 97.0, 1.5: 85.0}[wobble]
	for wobble in [0.0, 1.0]:
		var taken: Array[String] = []
		var other: Dictionary[String, int] = {}
		var accepted := 0
		var right := 0
		var count := 0
		for written in all:
			for wanted in LetterShapes.DIGITS:
				if wanted == written[0]:
					continue
				var wrong := 0
				for i in 12:
					var read := _read(written, wanted, wobble)
					wrong += int(read == wanted)
					right += int(read == written[0])
					count += 1
					if read != wanted and read != written[0]:
						var what := "%s as %s" % [written, read if read else "nothing"]
						other[what] = other.get(what, 0) + 1
				accepted += wrong
				if wrong > 1:
					taken.append("%s for %s %d%%" % [written, wanted, wrong * 100 / 12])
		print("another digit, wobble %.1f: %.1f%% read as what it is, %.1f%% taken for the right answer: %s" % [
				wobble, right * 100.0 / count, accepted * 100.0 / count, ", ".join(taken)])
		print("   misread: ", other)
		bad = bad or accepted > count * 0.02
	print("JUDGE: ", "FAILED" if bad else "OK")
	quit(1 if bad else 0)


## What it's read as, when this is the right answer.
func _read(written: String, wanted: String, wobble: float) -> String:
	var reader := DigitReader.new(wanted, Vector2(60, 0))
	for stroke in _strokes(written, wobble):
		if reader.add(stroke) == DigitReader.Read.NOTHING:
			return ""
	return reader.digit()
