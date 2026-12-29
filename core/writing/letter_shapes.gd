class_name LetterShapes
## How the letters and digits are written by hand: strokes in order, each from where the pen starts to where it stops.
## The shapes are the ones children learn at school (a round a, an l with a tail), not those of a font.
## The order follows Swedish school books: from the top down, and from left to right.
##
## A capital letter goes from 0 (the top) to 100 (the line it stands on). Small letters start at 36,
## and g, j, p, q and y reach down to 136.
##
## ";" is a new stroke. "|" splits a stroke where some children lift the pen: both ways are fine.
##   M x y                start here
##   L x y                straight line
##   C x1 y1 x2 y2 x y    curve
##   O x y rx ry a b      part of an oval, from angle a to b in degrees (0 is right, 90 is down)
##   D x y                a dot
##   R x y r              a small ring
##   Z                    it closes, so it may start a little earlier or later

const TOP := 0.0
const MIDDLE := 36.0
const LINE := 100.0
const BOTTOM := 136.0
## The highest there is: the ring on Å.
const ABOVE := -31.0
## Handwriting leans a little to the right.
const SLANT := 0.06
## Distance between the points of a stroke.
const STEP := 2.0

const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖ"
const DIGITS := "0123456789"
## Other ways to write a digit that are just as right, but aren't shown to her:
## a 1 with a flag, and a foot, a 4 that's open at the top, a 6 that isn't closed, a 7 with a bar
## and a 9 with a round tail.
const OTHER_WAYS: Dictionary[String, Array] = {"1": ["1*", "1_"], "4": ["4*"], "6": ["6*"], "7": ["7*"], "9": ["9*"]}

const _BOWL := "M47 43 C40 33 22 33 11 46 C-4 65 -4 101 17 101 C35 101 46 76 47 43"
const _BIG_A := "M35 0 L0 100 ; M35 0 L70 100 ; M13 62 L57 62"

const _SHAPES: Dictionary[String, String] = {
	"A": _BIG_A,
	"B": "M0 0 L0 100 ; M0 0 L22 0 C51 0 51 46 22 46 L1 46 | M1 46 L25 46 C61 46 61 100 25 100 L0 100",
	"C": "O 38 50 37 50 -50 -308",
	"D": "M0 0 L0 100 ; M0 0 L20 0 C82 0 82 100 20 100 L0 100",
	"E": "M0 0 L0 100 ; M0 0 L50 0 ; M0 47 L36 47 ; M0 100 L50 100",
	"F": "M0 0 L0 100 ; M0 0 L50 0 ; M0 47 L36 47",
	"G": "M61 11 C48 -5 26 -3 13 14 C-5 38 -4 72 11 90 C28 109 62 100 68 58 ; M42 58 L68 58 | M68 58 L68 100",
	"H": "M0 0 L0 100 ; M58 0 L58 100 ; M0 47 L58 47",
	"I": "M0 0 L0 100",
	"J": "M36 0 L36 70 C36 107 6 109 0 88",
	"K": "M0 0 L0 100 ; M54 0 L2 50 | M2 50 L58 100",
	"L": "M0 0 L0 100 | M0 100 L50 100",
	"M": "M10 0 L0 100 ; M10 0 L42 100 | M42 100 L76 0 | M76 0 L88 100",
	"N": "M0 0 L0 100 ; M0 0 L60 100 | M60 100 L60 0",
	"O": "O 40 50 40 50 -62 -422",
	"P": "M0 0 L0 100 ; M0 0 L24 0 C60 0 60 54 24 54 L0 54",
	"Q": "O 40 50 40 50 -62 -422 ; M48 74 L70 104",
	"R": "M0 0 L0 100 ; M0 0 L24 0 C58 0 58 49 24 49 L6 49 | M6 49 L56 100",
	"S": "M58 11 C48 -4 10 -5 8 23 C6 50 63 46 61 75 C58 107 13 107 0 86",
	"T": "M32 0 L32 100 ; M0 0 L64 0",
	"U": "M0 0 L0 62 C0 113 64 113 64 62 L64 0",
	"V": "M0 0 L32 100 | M32 100 L64 0",
	"W": "M0 0 L16 100 | M16 100 L50 0 | M50 0 L78 100 | M78 100 L104 0",
	"X": "M4 0 L62 100 ; M62 0 L0 100",
	"Y": "M0 0 L30 50 | M30 50 L62 0 ; M30 50 L30 100",
	"Z": "M4 0 L60 0 | M60 0 L0 100 | M0 100 L62 100",
	"Å": _BIG_A + " ; R 35 -18 11",
	"Ä": _BIG_A + " ; D 21 -15 ; D 49 -15",
	"Ö": "O 40 50 40 50 -62 -422 ; D 26 -15 ; D 54 -15",
	"a": _BOWL + " | M47 38 L47 100",
	"b": "M0 0 L0 100 | M0 80 C4 50 18 35 31 36 C56 39 53 101 21 101 C12 101 4 97 0 90",
	"c": "O 27 68 27 33 -48 -308",
	"d": _BOWL + " | M47 0 L47 100",
	"e": "M1 72 C24 72 45 64 45 50 C45 31 21 32 11 45 C-6 66 -4 101 22 101 C33 101 41 96 46 88",
	"f": "M36 5 C28 -5 13 -1 13 22 L13 100 ; M-3 36 L31 36",
	"g": _BOWL + " | M47 38 L47 108 C47 143 6 144 -2 122",
	"h": "M0 0 L0 100 | M0 78 C4 50 16 36 29 36 C41 36 45 45 45 58 L45 100",
	"i": "M0 36 L0 100 ; D 0 16",
	"j": "M20 36 L20 114 C20 139 3 141 -5 129 ; D 20 16",
	"k": "M0 0 L0 100 ; M42 36 L2 66 | M2 66 L45 100",
	"l": "M0 0 L0 84 C0 101 11 104 20 95",
	"m": "M0 36 L0 100 | M0 78 C4 50 14 36 25 36 C36 36 39 45 39 58 L39 100 | M39 78 C43 50 53 36 64 36 C75 36 78 45 78 58 L78 100",
	"n": "M0 36 L0 100 | M0 78 C4 50 16 36 28 36 C40 36 44 45 44 58 L44 100",
	"o": "O 27 68 27 33 -62 -422",
	"p": "M0 36 L0 136 | M0 80 C4 50 18 35 31 36 C56 39 53 101 21 101 C12 101 4 97 0 90",
	"q": _BOWL + " | M47 38 L47 136",
	"r": "M0 36 L0 100 | M0 78 C4 50 16 34 33 39",
	"s": "M41 43 C33 33 8 33 7 51 C6 69 44 66 43 84 C41 106 9 105 0 91",
	"t": "M13 14 L13 82 C13 101 26 105 36 93 ; M-3 36 L33 36",
	"u": "M0 36 L0 74 C0 113 44 112 46 60 L46 40 | M46 36 L46 100",
	"v": "M0 36 L22 100 | M22 100 L46 36",
	"w": "M0 36 L14 100 | M14 100 L38 36 | M38 36 L56 100 | M56 100 L78 36",
	"x": "M2 36 L44 100 ; M44 36 L0 100",
	"y": "M0 36 L0 74 C0 113 44 112 46 60 L46 40 | M46 36 L46 108 C46 143 5 144 -3 122",
	"z": "M3 36 L44 36 | M44 36 L0 100 | M0 100 L45 100",
	"å": _BOWL + " | M47 38 L47 100 ; R 25 12 11",
	"ä": _BOWL + " | M47 38 L47 100 ; D 13 16 ; D 38 16",
	"ö": "O 27 68 27 33 -62 -422 ; D 15 16 ; D 40 16",
	"0": "O 31 50 31 50 -55 -415",
	"1": "M0 0 L0 100",
	"1*": "M0 26 L26 0 | M26 0 L26 100",
	"1_": "M0 26 L24 0 | M24 0 L24 100 ; M2 100 L46 100",
	"2": "M3 14 C12 -5 52 -7 52 24 C52 46 32 62 0 100 | M0 100 L56 100",
	"3": "M4 11 C14 -5 55 -6 55 23 C55 41 40 46 25 46 | M25 46 C46 46 62 55 62 74 C62 107 13 108 0 87",
	"4": "M4 0 L4 58 | M4 58 L66 58 ; M48 0 L48 100",
	"4*": "M42 0 L0 66 | M0 66 L70 66 ; M50 34 L50 100",
	"5": "M12 0 L8 45 | M8 45 C22 34 62 34 62 69 C62 107 14 107 0 87 ; M12 0 L54 0",
	"6": "M46 0 C16 14 0 42 0 68 C0 111 60 111 60 72 C60 36 10 36 1 64",
	"6*": "M46 0 C16 14 0 42 0 68 C0 111 60 111 60 72 C60 56 50 47 34 47",
	"7": "M0 0 L56 0 | M56 0 L18 100",
	"7*": "M0 0 L56 0 | M56 0 L18 100 ; M16 46 L56 46",
	"8": "M51 11 C39 -5 6 -4 6 22 C6 46 62 46 62 74 C62 109 0 109 0 74 C0 46 56 46 56 22 C56 17 54 14 51 11 Z",
	"9*": "O 26 26 26 26 0 -360 | M52 26 C52 64 44 96 8 100",
	"9": "M52 14 C40 -7 0 -3 0 28 C0 64 48 60 53 16 | M54 8 L44 100",
	"+": "M29 27 L29 85 ; M0 56 L58 56",
	"-": "M0 56 L52 56",
	"=": "M0 43 L54 43 ; M0 69 L54 69",
	"·": "D 0 56",
	"/": "M44 0 L0 100",
}

enum Kind { LINE, CURVE, LOOP, DOT, RING }


## A part of a stroke that the pen can do in one go.
class Part:
	var kind := Kind.CURVE
	## Which stroke it belongs to, from 0.
	var stroke := 0
	## Evenly spaced, from start to end.
	var points := PackedVector2Array()
	## Straight parts that go sideways or up may also be drawn the other way,
	## for example by a left-handed child.
	var both_ways := false

	func middle() -> Vector2:
		return points[points.size() / 2] if kind == Kind.LINE else bounds().get_center()

	func bounds() -> Rect2:
		var rect := Rect2(points[0], Vector2.ZERO)
		for point in points:
			rect = rect.expand(point)
		return rect


static var _parts: Dictionary[String, Array] = {}


## The letter's parts in order. Its left edge is at 0. Don't change them: they are shared.
static func parts(letter: String) -> Array[Part]:
	if not _parts.has(letter):
		_parts[letter] = _read(_SHAPES[letter])
	return _parts[letter] as Array[Part]


static func has(letter: String) -> bool:
	return _SHAPES.has(letter)


static func width(letter: String) -> float:
	var right := 0.0
	for part in parts(letter):
		right = maxf(right, part.bounds().end.x)
	return right


## The same line with evenly spaced points, either this far apart or this many.
static func even(line: PackedVector2Array, step: float, count := 0) -> PackedVector2Array:
	var length := length_of(line)
	if count == 0:
		count = maxi(roundi(length / step), 1) + 1
	var out := PackedVector2Array()
	var i := 0
	var passed := 0.0
	for n in count:
		var want := length * n / (count - 1)
		while i < line.size() - 2 and passed + line[i].distance_to(line[i + 1]) < want:
			passed += line[i].distance_to(line[i + 1])
			i += 1
		var piece := line[i].distance_to(line[i + 1]) if line.size() > 1 else 0.0
		out.append(line[i].lerp(line[i + 1], clampf((want - passed) / piece, 0.0, 1.0)) if piece > 0.0 else line[i])
	return out


static func length_of(line: PackedVector2Array) -> float:
	var length := 0.0
	for i in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
	return length


static func _read(shape: String) -> Array[Part]:
	var found: Array[Part] = []
	var strokes := shape.split(";")
	for i in strokes.size():
		for text in strokes[i].split("|"):
			var part := _read_part(text)
			part.stroke = i
			found.append(part)
	var left := INF
	for part in found:
		left = minf(left, part.bounds().position.x)
	for part in found:
		part.points = Transform2D(0.0, Vector2(-left, 0)) * part.points
	return found


static func _read_part(text: String) -> Part:
	var part := Part.new()
	for command in ["M", "L", "C", "O", "D", "R", "Z"]:
		text = text.replace(command, " %s " % command)
	var words := text.split(" ", false)
	var line := PackedVector2Array()
	var straight := true
	var i := 0
	while i < words.size():
		var command := words[i]
		var n: Array[float] = []
		i += 1
		while i < words.size() and words[i].is_valid_float():
			n.append(words[i].to_float())
			i += 1
		match command:
			"M", "L":
				line.append(Vector2(n[0], n[1]))
			"C":
				straight = false
				var from := line[-1]
				for k in range(1, 41):
					line.append(from.bezier_interpolate(Vector2(n[0], n[1]), Vector2(n[2], n[3]), Vector2(n[4], n[5]), k / 40.0))
			"O":
				straight = false
				if absf(n[5] - n[4]) >= 360.0:
					part.kind = Kind.LOOP
				for k in 121:
					line.append(Vector2(n[0], n[1]) + Vector2.from_angle(deg_to_rad(lerpf(n[4], n[5], k / 120.0))) * Vector2(n[2], n[3]))
			"Z":
				part.kind = Kind.LOOP
			"D":
				part.kind = Kind.DOT
				line.append(Vector2(n[0], n[1]))
			"R":
				straight = false
				part.kind = Kind.RING
				for k in 41:
					line.append(Vector2(n[0], n[1]) + Vector2.from_angle(-PI / 2.0 - TAU * k / 40.0) * n[2])
	for k in line.size():
		line[k].x += (LINE - line[k].y) * SLANT
	if part.kind == Kind.DOT:
		part.points = line
		return part
	part.points = even(line, STEP)
	if straight:
		part.kind = Kind.LINE
		part.both_ways = line[-1].y < line[0].y + 10.0
	return part
