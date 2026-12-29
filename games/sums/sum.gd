class_name Sum
extends RefCounted
## A question such as 3 + 4 = _ or 3 + _ = 7, and how they are made for each level.

## The levels, from easy to hard.
const LEVELS: Array[String] = ["small", "teens", "tens", "three", "times"]
const ROUND := 5
## This many in each round have the gap somewhere before the equals sign.
const GAPS := 2

var numbers: Array[int] = []
## What's between the numbers: + - · or /
var signs: Array[String] = []
var result := 0
## Which number is missing. The result is the one after the last.
var gap := 0


func _init(new_numbers: Array[int], new_signs: Array[String]) -> void:
	numbers = new_numbers
	signs = new_signs
	gap = numbers.size()
	result = numbers[0]
	for i in signs.size():
		match signs[i]:
			"+": result += numbers[i + 1]
			"-": result -= numbers[i + 1]
			"·": result *= numbers[i + 1]
			"/": result /= numbers[i + 1]


func answer() -> int:
	return result if gap == numbers.size() else numbers[gap]


## The parts in order, with "_" for what's missing.
func tokens() -> Array[String]:
	var all: Array[String] = []
	for i in numbers.size():
		if i > 0:
			all.append(signs[i - 1])
		all.append("_" if gap == i else str(numbers[i]))
	all.append("=")
	all.append("_" if gap == numbers.size() else str(result))
	return all


func text() -> String:
	return " ".join(tokens())


## The questions of a round, all different, with both kinds of sums and some gaps.
## Alone, she also gets sums that pass a ten, like 8 + 5 or 52 - 27.
static func make_round(level: String, alone: bool, random: RandomNumberGenerator) -> Array[Sum]:
	var kinds: Array[Array] = []
	match level:
		"three": kinds = [["+", "+"], ["+", "-"], ["-", "+"], ["-", "-"], ["+", "+"]]
		"times": kinds = [["·"], ["/"], ["·"], ["/"], ["·"]]
		_: kinds = [["+"], ["-"], ["+"], ["-"], ["+"] if random.randf() < 0.5 else ["-"]]
	_shuffle(kinds, random)
	# The first one is always of the usual kind.
	var with_gap: Array = range(1, ROUND)
	_shuffle(with_gap, random)
	with_gap.resize(GAPS)
	var all: Array[Sum] = []
	var used: Array[String] = []
	while all.size() < ROUND:
		var new_signs: Array[String] = []
		new_signs.assign(kinds[all.size()])
		var sum := make(level, new_signs, alone, random)
		var plain := sum.text()
		if used.has(plain):
			continue
		# 6 + 0 and 4 - 4 are hardly sums. Seldom, then, and never first.
		if (sum.numbers.has(0) or sum.result == 0) and (all.is_empty() or random.randf() < 0.8):
			continue
		used.append(plain)
		if with_gap.has(all.size()):
			sum.gap = random.randi_range(0, sum.numbers.size() - 1)
		all.append(sum)
	return all


static func make(level: String, new_signs: Array[String], alone: bool, random: RandomNumberGenerator) -> Sum:
	while true:
		var found: Array[int] = []
		match level:
			"small":
				found = _two(new_signs[0], random.randi_range(1, 10), 0, 0, random)
			"teens":
				found = _two(new_signs[0], random.randi_range(11, 20), 1, 1, random)
			"tens":
				found = _two(new_signs[0], random.randi_range(21, 100), 10, 1, random)
				# Half of them are easier: 30 + 40 and 52 + 6.
				if random.randf() < 0.5 and found[1] >= 10 and (found[0] % 10 or found[1] % 10):
					continue
			"three":
				found = [random.randi_range(1, 9), random.randi_range(1, 6), random.randi_range(1, 6)]
			"times":
				var a := random.randi_range(1, 5)
				var b := random.randi_range(1, 5)
				if (a == 1 or b == 1) and random.randf() < 0.7:
					continue
				found = [a if new_signs[0] == "·" else a * b, b]
		var sum := Sum.new(found, new_signs.duplicate())
		if level == "three" and not sum._stays_small():
			continue
		if level in ["teens", "tens"] and not alone and sum._passes_ten():
			continue
		return sum
	return null


## Two numbers where the largest in the sum, the result of + or the start of -, is this one.
static func _two(new_sign: String, largest: int, least_first: int, least_second: int, random: RandomNumberGenerator) -> Array[int]:
	var second := random.randi_range(least_second, largest - least_first)
	return [largest - second if new_sign == "+" else largest, second]


func _stays_small() -> bool:
	var now := numbers[0]
	for i in signs.size():
		now += numbers[i + 1] if signs[i] == "+" else -numbers[i + 1]
		if now < 0 or now > 10:
			return false
	return true


func _passes_ten() -> bool:
	if signs[0] == "+":
		return numbers[0] % 10 + numbers[1] % 10 >= 10
	return numbers[0] % 10 < numbers[1] % 10


static func _shuffle(list: Array, random: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[j]
		list[j] = kept
