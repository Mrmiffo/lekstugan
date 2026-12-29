extends "res://tests/judge.gd"
## Measures how well real-looking handwriting is read: other proportions, round corners, and the finger
## lifted anywhere, or not at all. Run:
##   <godot> --headless --path . --script tests/judge_people.gd


const SHAPES := 14


func _init() -> void:
	_random.seed = 11
	var bad := false
	var slowest := 0
	for sort in ["one go", "lifted anywhere"]:
		var asked := 0
		var fine := 0
		var weak: Array[String] = []
		var answer := 0
		var wrong := 0
		var mixed: Dictionary[String, int] = {}
		for digit in People.DIGITS:
			for n in People.DIGITS[digit].size():
				var ok := 0
				for i in SHAPES:
					var strokes := _natural(LetterShapes._read(People.DIGITS[digit][n]), sort != "one go")
					ok += int(_accepted(strokes, DigitReader.ways(digit)))
					var start := Time.get_ticks_usec()
					var read := _read_digit(strokes, digit)
					slowest = maxi(slowest, Time.get_ticks_usec() - start)
					answer += int(read == digit)
					# The same writing, when something else is the right answer.
					var other := str((int(digit) + 1 + i % 9) % 10)
					read = _read_digit(strokes, other)
					wrong += int(read == other)
					if read == other:
						mixed["%s as %s" % [digit, other]] = mixed.get("%s as %s" % [digit, other], 0) + 1
				asked += SHAPES
				fine += ok
				if ok < SHAPES * 0.9:
					weak.append("%s(%d) %d%%" % [digit, n + 1, ok * 100 / SHAPES])
		print("%s: %.1f%% accepted, %.1f%% as an answer, %.1f%% wrong digits taken as right %s. Weak: %s" % [sort, fine * 100.0 / asked,
				answer * 100.0 / asked, wrong * 100.0 / asked, mixed, ", ".join(weak)])
		bad = bad or fine < asked * 0.95 or answer < asked * 0.93 or wrong > asked * 0.03
	for lifted in [false, true]:
		var weak: Array[String] = []
		var total := 0
		var letters := LetterShapes.ALPHABET + LetterShapes.ALPHABET.to_lower()
		for letter in letters:
			var ok := 0
			for i in 10:
				ok += int(_accepted(_natural(LetterShapes.parts(letter), lifted), [letter]))
			total += ok
			if ok < 8:
				weak.append("%s %d%%" % [letter, ok * 10])
		print("letters, %s: %.1f%% accepted. Weak: %s" % ["lifted anywhere" if lifted else "one go", total * 10.0 / letters.length(), ", ".join(weak)])
		bad = bad or total * 10.0 / letters.length() < 93.0
	print("slowest digit: %.1f ms" % (slowest / 1000.0))
	print("JUDGE: ", "FAILED" if bad else "OK")
	quit(1 if bad else 0)


func _accepted(strokes: Array[PackedVector2Array], ways: Array) -> bool:
	var tries: Array[LetterTry] = []
	for way in ways:
		tries.append(LetterTry.new(way, Vector2(60, 0)))
	for i in strokes.size():
		var fits: Array[LetterTry] = []
		for attempt in tries:
			var result := attempt.judge(strokes[i])
			if result["cost"] <= 1.0:
				attempt.take(result)
				fits.append(attempt)
		# It may be finished before the last little bit.
		if fits.is_empty():
			return tries.any(func(t: LetterTry) -> bool: return t.is_done())
		tries = fits
	return tries.any(func(t: LetterTry) -> bool: return t.is_done())


func _read_digit(strokes: Array[PackedVector2Array], wanted: String) -> String:
	var reader := DigitReader.new(wanted, Vector2(60, 0))
	for stroke in strokes:
		if reader.add(stroke) == DigitReader.Read.NOTHING:
			break
	return reader.digit()


func _natural(parts: Array[LetterShapes.Part], lifted: bool) -> Array[PackedVector2Array]:
	# From half the size to a bit too large, and not always on the line.
	var high := _random.randf_range(0.5, 1.15)
	var wide := high * _random.randf_range(0.8, 1.25)
	var lean := _random.randf_range(-0.12, 0.1)
	var at := Vector2(60 + _random.randf_range(-25, 25), _random.randf_range(-15, 45))
	# It has to be on the paper.
	for part in parts:
		at.y = clampf(at.y, LetterTry.paper.position.y + 5.0 - part.bounds().position.y * high, LetterTry.paper.end.y - 5.0 - part.bounds().end.y * high)
	var place := Transform2D(Vector2(wide, 0), Vector2(lean * high, high), at)
	var strokes: Array[PackedVector2Array] = []
	var last := -1
	for part in parts:
		if part.stroke == last:
			strokes[-1].append_array(part.points)
		else:
			strokes.append(part.points.duplicate())
		last = part.stroke
	var out: Array[PackedVector2Array] = []
	for stroke in strokes:
		var line := _soft(_wobbly(place * stroke, 0.6 * high)) if stroke.size() > 1 else place * stroke
		if lifted and line.size() > 24 and _random.randf() < 0.6:
			var cut := _random.randi_range(8, line.size() - 9)
			out.append(line.slice(0, cut + _random.randi_range(0, 2)))
			out.append(line.slice(cut))
		else:
			out.append(line)
	return out


## Nobody makes sharp corners with a finger.
func _soft(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		var from := maxi(i - 3, 0)
		var to := mini(i + 3, line.size() - 1)
		var reach := mini(i - from, to - i)
		var sum := Vector2.ZERO
		for k in range(i - reach, i + reach + 1):
			sum += line[k]
		out.append(sum / (2 * reach + 1))
	return out
