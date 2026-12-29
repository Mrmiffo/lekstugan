extends "res://tests/judge.gd"
## Shows which letters are taken for another. Many are fine: only the shape counts, so c and C are the same.
## Set by the size of the list, to notice when a change makes the judging too generous. Run:
##   <godot> --headless --path . --script tests/judge_mixed.gd


func _init() -> void:
	_random.seed = 5
	var letters := LetterShapes.ALPHABET + LetterShapes.ALPHABET.to_lower()
	var mixed: Array[String] = []
	for wanted in letters:
		for written in letters:
			if wanted != written:
				var ok := 0
				for i in 6:
					ok += int(_write(written, wanted, 1.0))
				if ok > 1:
					mixed.append("%s for %s %d%%" % [written, wanted, ok * 100 / 6])
	print("wrong letters accepted (of %d pairs): %d: %s" % [letters.length() * (letters.length() - 1), mixed.size(), ", ".join(mixed)])
	var bad := mixed.size() > 75
	print("JUDGE: ", "FAILED" if bad else "OK")
	quit(1 if bad else 0)
