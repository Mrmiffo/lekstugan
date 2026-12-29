class_name DigitReader
extends RefCounted
## Works out which digit she's writing, stroke by stroke, when she answers a question.
## That's how a wrong answer can be told apart from something that can't be read.
## It's a little easier to get the digit that's the right answer than any other.

enum Read { NOTHING, MORE, DIGIT }

## The right answer gives way to another digit only if that one fits this much better.
const MUCH_BETTER := 0.55
const FITS_WELL := 0.4

var wanted: String
var begun := false

## The digits it can still be, best first.
var _tries: Array[LetterTry] = []
var _costs: Dictionary[LetterTry, float] = {}


func _init(new_wanted: String, at: Vector2) -> void:
	wanted = new_wanted
	for digit in LetterShapes.DIGITS:
		for way in ways(digit):
			_tries.append(LetterTry.new(way, at))
			_costs[_tries[-1]] = 0.0


## Getting all digits ready takes a moment the first time. Better while a page opens than while she writes.
static func get_ready() -> void:
	DigitReader.new("0", Vector2.ZERO)


## All shapes that count as this digit. The first is the one she's shown.
static func ways(digit: String) -> Array[String]:
	var all: Array[String] = [digit]
	all.append_array(LetterShapes.OTHER_WAYS.get(digit, []))
	return all


## NOTHING: it doesn't belong to any digit, and is forgotten.
func add(stroke: PackedVector2Array) -> Read:
	var fits: Array[LetterTry] = []
	var results: Dictionary[LetterTry, Dictionary] = {}
	for attempt in _tries:
		var result := attempt.judge(stroke)
		if result["cost"] <= 1.0:
			fits.append(attempt)
			results[attempt] = result
	if fits.is_empty():
		return Read.NOTHING
	begun = true
	for attempt in fits:
		attempt.take(results[attempt])
		_costs[attempt] = results[attempt]["cost"]
	fits.sort_custom(func(a: LetterTry, b: LetterTry) -> bool: return _costs[a] < _costs[b])
	var finished := fits.filter(func(attempt: LetterTry) -> bool: return attempt.is_done())
	if not finished.is_empty():
		var best: LetterTry = finished[0]
		var limit := _costs[best]
		fits = fits.filter(func(attempt: LetterTry) -> bool:
			return attempt.letter[0] == best.letter[0] or _costs[attempt] < FITS_WELL or limit > _costs[attempt] * MUCH_BETTER)
	_tries = fits
	return Read.DIGIT if digit() != "" else Read.MORE


## The digit as it is now, or nothing if it isn't finished.
func digit() -> String:
	var found := ""
	for attempt in _tries:
		if attempt.is_done():
			if attempt.letter[0] == wanted:
				return wanted
			if found == "":
				found = attempt.letter[0]
	return found


## What she most likely was writing isn't finished, and she stopped in the middle of a line.
func stopped_short() -> bool:
	if not begun or digit() != "":
		return false
	var best := _tries[0]
	for attempt in _tries:
		if attempt.still_missing() < best.still_missing():
			best = attempt
	return best.stopped_short()


## It's a digit already, but more strokes would also make sense: a bar on the 7,
## or the rest of the digit that's the right answer.
func may_go_on() -> bool:
	var now := digit()
	return _tries.any(func(attempt: LetterTry) -> bool:
		if attempt.is_done():
			return attempt.letter[0] == now and attempt.may_go_on()
		# When it's right, another digit isn't worth waiting for.
		return now != wanted or attempt.letter[0] == wanted)
