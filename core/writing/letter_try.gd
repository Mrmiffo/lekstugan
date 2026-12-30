class_name LetterTry
extends RefCounted
## One letter or digit being written. Compares everything she has written so far with the whole shape.
## Only the shape counts: not how large it is, where on the paper, in which order or direction the lines
## come, or where she lifts the finger.
## The shape is stretched and moved until it fits her writing as well as it can. Then
##  - all she has written must be close to the shape, or the new stroke doesn't belong to it
##  - all of the shape must have something written along it, or it isn't finished
## Everything is measured in LetterShapes' way: 100 is the height of a capital letter.

const Kind := LetterShapes.Kind

## How far off a stroke may be on average, and the worst quarter of it.
const SLACK := 6.8
const SLACK_WORST := 12.0
## A line in the wrong direction counts as this much further off.
const TURNED := 7.0
## How small and large it may be, and how much wider or narrower than the model.
const SMALLEST := 0.3
const LARGEST := 1.6
const STRETCH := 1.8
const LEAN := 0.32
## This much of the shape may be missing in one place, and this share of each part.
const GAP := 15.0
const MISSING := 0.2
## It counts as written when there's a line this close by, less if that goes another way.
const NEAR := 11.0
const CORNER := 30.0
## How much there must be in all, compared to the length of the shape.
const ENOUGH := 0.78
## Anything smaller than this is a dot.
const DOT := 16.0
## Above this cost it could still turn out to be something better.
const UNSURE := 0.6
## How far from its place a dot or ring may be.
const MARK_REACH := 30.0
## Half a line could be the beginning of anything, so that has to fit a bit better.
## And the rest of the letter must have room on the paper.
const HALF := 1.1
## Bars can be high or low and stick out: what matters is that they join or cross the right lines.
## For each letter: which stroke the bar is, and the highest and lowest it can be. It either joins the two strokes
## before it, or is about where the model has it.
const BARS: Dictionary[String, Dictionary] = {
	"A": {"stroke": 2, "high": 28.0, "low": 93.0, "joins": true},
	"Å": {"stroke": 2, "high": 28.0, "low": 93.0, "joins": true},
	"Ä": {"stroke": 2, "high": 28.0, "low": 93.0, "joins": true},
	"H": {"stroke": 2, "high": 18.0, "low": 82.0, "joins": true},
	"E": {"stroke": 2, "high": 22.0, "low": 78.0, "joins": false},
	"F": {"stroke": 2, "high": 22.0, "low": 82.0, "joins": false},
	"f": {"stroke": 1, "high": 18.0, "low": 66.0, "joins": false},
	"t": {"stroke": 1, "high": 18.0, "low": 62.0, "joins": false},
}
## How much too short it may be, how far it may stick out, and how much it may slope.
const BAR_SHORT := 13.0
const BAR_OUT := 28.0
const BAR_SLOPE := 0.45
const BAR_BEND := 9.0

## The paper to write on.
static var paper := Rect2(-20, -40, 300, 185)

var letter: String
## What isn't written yet.
var left: Array[LetterShapes.Part] = []
## From the model to where her letter is.
var pose := Transform2D.IDENTITY
var begun := false

var _shape: Shape
## How well it fits so far.
var _cost := 0.0
var _ink: Array[PackedVector2Array] = []
## Dots and rings she has made.
var _marks: Array[LetterShapes.Part] = []


func _init(new_letter: String, at: Vector2) -> void:
	letter = new_letter
	pose.origin = at
	_shape = Shape.of(letter)
	left.assign(LetterShapes.parts(letter))


func copy() -> LetterTry:
	var other := LetterTry.new(letter, Vector2.ZERO)
	other.left = left.duplicate()
	other.pose = pose
	other.begun = begun
	other._cost = _cost
	other._ink = _ink.duplicate()
	other._marks = _marks.duplicate()
	return other


func is_done() -> bool:
	return left.is_empty()


## She has stopped in the middle of a line. That's something else than having whole lines left to make.
func stopped_short() -> bool:
	if left.is_empty() or _ink.is_empty():
		return false
	var all := LetterShapes.parts(letter)
	return left.all(func(part: LetterShapes.Part) -> bool:
		return not all.has(part) or all.any(func(other: LetterShapes.Part) -> bool:
			return other.stroke == part.stroke and not left.has(other)))


## Only a dot or ring is left to make.
func misses_mark() -> bool:
	return begun and not left.is_empty() and left.all(func(part: LetterShapes.Part) -> bool: return part.kind in [Kind.DOT, Kind.RING])


## How much is left to write, in points.
func still_missing() -> int:
	var count := 0
	for part in left:
		count += part.points.size()
	return count


## Most of it is there, only whole lines are left and they have room: it's worth keeping when she needs help.
func is_mostly_done() -> bool:
	var all := 0
	for part in LetterShapes.parts(letter):
		all += part.points.size()
	return begun and not left.is_empty() and not stopped_short() and still_missing() * 2 < all \
			and left.all(func(part: LetterShapes.Part) -> bool: return paper.encloses(_bounds(place(part.points))))


## Finished, but with fewer lines than it usually has, or not looking much like it yet.
## She may be about to add something.
func may_go_on() -> bool:
	return is_done() and (_cost > UNSURE or _ink.size() + _marks.size() < LetterShapes.parts(letter)[-1].stroke + 1)


func place(points: PackedVector2Array) -> PackedVector2Array:
	return pose * points


## How well the stroke fits, together with what's there already: up to 1 is good enough, lower is better.
## Use take() with the same result to accept it.
func judge(stroke: PackedVector2Array) -> Dictionary:
	if stroke.is_empty():
		return {"cost": INF}
	var box := _bounds(stroke)
	var reach := maxf(box.size.x, box.size.y)
	var mark := _judge_mark(stroke, box.get_center(), reach)
	# A small a may look like the ring on top of it. As long as there's more of the letter to write, that's first.
	var is_ring: bool = mark.has("mark") and mark["mark"].kind == Kind.RING
	var more := left.any(func(part: LetterShapes.Part) -> bool: return not part.kind in [Kind.DOT, Kind.RING])
	if mark["cost"] <= 1.0 and not (is_ring and more):
		return mark
	if reach < 8.0 and _ink.is_empty():
		return {"cost": INF}
	if _is_bar(stroke):
		return {"cost": 0.5, "mark": left[0]}
	var ink := _ink.duplicate()
	ink.append(stroke)
	var fit := _shape.fit(ink, pose if begun else Transform2D.IDENTITY, begun)
	fit["ink"] = ink
	return mark if fit["cost"] > 1.0 and mark["cost"] <= 1.0 else fit


func take(result: Dictionary) -> void:
	if result.has("mark"):
		_marks.append(result["mark"])
		left.erase(result["mark"])
		return
	_ink = result["ink"]
	pose = result["pose"]
	_cost = result["cost"]
	begun = true
	left = result["left"]
	for part in LetterShapes.parts(letter):
		if part.kind in [Kind.DOT, Kind.RING] and not _marks.has(part):
			left.append(part)
	if BARS.has(letter):
		# The lines it joins cover a little of the bar, but it's either there or not.
		var bar := _bar()
		for i in range(left.size() - 1, -1, -1):
			if left[i].stroke == bar.stroke:
				if _marks.has(bar):
					left.remove_at(i)
				else:
					left[i] = bar


## She has followed the first part that was left.
func take_first() -> void:
	var part: LetterShapes.Part = left.pop_front()
	if part.kind in [Kind.DOT, Kind.RING]:
		_marks.append(part)
	else:
		_ink.append(place(part.points))
	begun = true


## She has followed the first part a bit of the way.
func take_half(on_paper: PackedVector2Array) -> void:
	_ink.append(on_paper)


func _judge_mark(stroke: PackedVector2Array, at: Vector2, reach: float) -> Dictionary:
	var best := {"cost": INF}
	for part in left:
		if part.kind == Kind.DOT:
			if reach >= DOT:
				continue
		elif part.kind == Kind.RING:
			if reach < 6.0 or reach > 46.0 or LetterShapes.length_of(stroke) < reach * 1.35:
				continue
		else:
			continue
		# Without the rest of the letter it can be anywhere.
		var cost := 0.5
		if not _ink.is_empty():
			cost = (pose.affine_inverse() * at).distance_to(part.bounds().get_center()) / MARK_REACH
		if cost < best["cost"]:
			best = {"cost": cost, "mark": part}
	return best


func _bar() -> LetterShapes.Part:
	for part in LetterShapes.parts(letter):
		if part.stroke == BARS[letter]["stroke"]:
			return part
	return null


## Whether this is the bar, when that's what comes next.
func _is_bar(stroke: PackedVector2Array) -> bool:
	if not begun or left.is_empty() or not BARS.has(letter) or left[0] != _bar():
		return false
	var about := BARS[letter]
	var line := pose.affine_inverse() * stroke
	var from := line[0]
	var to := line[-1]
	if from.x > to.x:
		from = line[-1]
		to = line[0]
	var wide := to.x - from.x
	if wide < 8.0 or absf(to.y - from.y) > wide * BAR_SLOPE:
		return false
	for at in line:
		if absf(at.y - lerpf(from.y, to.y, (at.x - from.x) / wide)) > BAR_BEND or at.x < from.x - BAR_BEND or at.x > to.x + BAR_BEND:
			return false
	var y := (from.y + to.y) / 2.0
	if y < about["high"] or y > about["low"]:
		return false
	var first := left[0].points[0].x
	var last := left[0].points[-1].x
	if about["joins"]:
		var parts := LetterShapes.parts(letter)
		first = _across_at(parts[0].points, y)
		last = _across_at(parts[1].points, y)
	# It can't be so short that it doesn't get anywhere.
	return wide > (last - first) * 0.5 and from.x > first - BAR_OUT and from.x < first + BAR_SHORT \
			and to.x < last + BAR_OUT and to.x > last - BAR_SHORT * (1.0 if about["joins"] else 1.6)


## Where a line is at this height.
static func _across_at(line: PackedVector2Array, y: float) -> float:
	var best := line[0]
	for at in line:
		if absf(at.y - y) < absf(best.y - y):
			best = at
	return best.x


static func _middle(points: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in points:
		sum += point
	return sum / points.size()


static func _bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


## A letter without its dots and rings, made ready for comparing. Made once and shared.
class Shape:
	## Size of the squares in the map of what's nearest.
	const CELL := 6.0
	const AROUND := 30.0

	static var _all: Dictionary[String, Shape] = {}

	var parts: Array[LetterShapes.Part] = []
	## All points in a row, which way the line goes there, and where each part begins.
	var points := PackedVector2Array()
	var ways := PackedVector2Array()
	var starts := PackedInt32Array()
	## The nearest point for each square.
	var _near := PackedInt32Array()
	var _corner: Vector2
	var _across := 0
	var _down := 0
	## Points on another line of the shape that lies on top, like the way back up in an n.
	var _twins: Array[PackedInt32Array] = []
	## Boxes around pieces of the shape that she may have begun with.
	var _pieces: Array[Rect2] = []
	## So many of them are the whole shape or whole parts.
	var _whole := 0


	static func of(letter: String) -> Shape:
		if not _all.has(letter):
			_all[letter] = Shape.new(LetterShapes.parts(letter))
		return _all[letter]


	func _init(all: Array[LetterShapes.Part]) -> void:
		for part in all:
			if part.kind in [Kind.DOT, Kind.RING]:
				continue
			parts.append(part)
			starts.append(points.size())
			points.append_array(part.points)
			ways.append_array(directions(part.points))
		starts.append(points.size())
		var box := LetterTry._bounds(points)
		_corner = box.position - Vector2.ONE * AROUND
		_across = ceili((box.size.x + 2.0 * AROUND) / CELL)
		_down = ceili((box.size.y + 2.0 * AROUND) / CELL)
		_near.resize(_across * _down)
		for y in _down:
			for x in _across:
				var at := _corner + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
				var best := INF
				for i in points.size():
					var away := at.distance_squared_to(points[i])
					if away < best:
						best = away
						_near[y * _across + x] = i
		for i in points.size():
			var twins := PackedInt32Array()
			for k in points.size():
				if absi(i - k) > 6 and points[i].distance_to(points[k]) < 7.0 and absf(ways[i].cross(ways[k])) < 0.5:
					twins.append(k)
			_twins.append(twins)
		_pieces.append(box)
		for first in parts.size():
			for last in range(first, parts.size()):
				_add_piece(points.slice(starts[first], starts[last + 1]))
		_whole = _pieces.size()
		for first in parts.size():
			var line := parts[first].points
			for share: float in [0.35, 0.5, 0.7]:
				var cut := int(line.size() * share)
				_add_piece(line.slice(0, cut))
				_add_piece(line.slice(line.size() - cut))


	func _add_piece(line: PackedVector2Array) -> void:
		var box := LetterTry._bounds(line)
		for other in _pieces:
			if other.position.distance_to(box.position) + other.end.distance_to(box.end) < 12.0:
				return
		_pieces.append(box)


	static func directions(line: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in line.size():
			out.append((line[mini(i + 2, line.size() - 1)] - line[maxi(i - 2, 0)]).normalized())
		return out


	## Finds where the shape fits the writing best.
	func fit(ink: Array[PackedVector2Array], before: Transform2D, begun: bool) -> Dictionary:
		var length := 0.0
		for stroke in ink:
			length += LetterShapes.length_of(stroke)
		var step := clampf(length / 48.0, 2.0, 6.0)
		var lines: Array[PackedVector2Array] = []
		var dirs: Array[PackedVector2Array] = []
		var rough := PackedVector2Array()
		var box := Rect2(ink[0][0], Vector2.ZERO)
		for stroke in ink:
			var line := LetterShapes.even(stroke, step) if stroke.size() > 1 else stroke
			lines.append(line)
			dirs.append(directions(line))
			for i in line.size():
				box = box.expand(line[i])
				if i % 4 == 0 or i == line.size() - 1:
					rough.append(line[i])
		# Where it was before and the whole shape are always worth a closer look. For the other
		# places it could be, a quick look tells which ones are.
		var tries: Array[Transform2D] = []
		if begun:
			tries.append(before)
		for piece in _pieces:
			tries.append(_onto(piece, box))
		var ranked: Array[Vector2] = []
		for i in tries.size():
			if i <= int(begun):
				ranked.append(Vector2(-1.0, i))
				continue
			# A line can be any line at any size. Then a whole one of the usual size is most likely.
			var odd := 2.0 * absf(log(tries[i].y.y)) + (2.0 if i >= _whole + int(begun) else 0.0)
			ranked.append(Vector2(_quick(rough, tries[i]) + odd + 0.05 * i, i))
		ranked.sort()
		var best := {"cost": INF}
		for i in mini(4 + int(begun), ranked.size()):
			var pose := tries[int(ranked[i].y)]
			for round in 4:
				pose = _closer(lines, pose)
			var result := _measure(lines, dirs, pose)
			# What makes the letter complete is what she most likely means.
			if result["cost"] > 1.0:
				result["rank"] = result["cost"] + 10.0
			else:
				var has := _covered(result["near"], lines, pose)
				result["left"] = _missing(has)
				if result["left"].is_empty() and _length(lines, pose) < points.size() * LetterShapes.STEP * ENOUGH:
					# An o isn't an a, however close its side is to where the stem should be.
					result["left"] = [_thinnest(has)] as Array[LetterShapes.Part]
				if not result["left"].is_empty():
					result["cost"] = _as_beginning(result["cost"], result["left"], has, pose)
				result["rank"] = (10.0 if result["cost"] > 1.0 else 0.0) + result["cost"] * 0.3 + has.count(0) / float(points.size()) + 0.1 * _begun_parts(has) + 0.04 * _first_part(has)
			if result["rank"] < best.get("rank", INF):
				best = result
			if best["cost"] <= 1.0 and best["left"].is_empty():
				break
		return best


	static func _onto(piece: Rect2, box: Rect2) -> Transform2D:
		var high := box.size.y / piece.size.y if piece.size.y > 14.0 else 0.0
		var wide := box.size.x / piece.size.x if piece.size.x > 14.0 else 0.0
		if high == 0.0:
			high = wide
		if wide == 0.0:
			wide = high
		return _pose(wide, high, 0.0, box.get_center(), piece.get_center())


	## Within what's allowed, and so that this point of the model lands there.
	static func _pose(wide: float, high: float, lean: float, at: Vector2, from: Vector2) -> Transform2D:
		high = clampf(high, SMALLEST, LARGEST)
		wide = clampf(wide, maxf(high / STRETCH, SMALLEST * 0.7), high * STRETCH)
		lean = clampf(lean, -LEAN * high, LEAN * high)
		var pose := Transform2D(Vector2(wide, 0), Vector2(lean, high), Vector2.ZERO)
		pose.origin = at - pose * from
		return pose


	func _nearest(at: Vector2) -> int:
		var x := clampi(int((at.x - _corner.x) / CELL), 0, _across - 1)
		var y := clampi(int((at.y - _corner.y) / CELL), 0, _down - 1)
		return _near[y * _across + x]


	func _quick(rough: PackedVector2Array, pose: Transform2D) -> float:
		var sum := 0.0
		var on_model := pose.affine_inverse() * rough
		for at in on_model:
			sum += at.distance_to(points[_nearest(at)])
		return sum / rough.size()


	## Moves and stretches the shape a bit, towards the points that are nearest now.
	func _closer(lines: Array[PackedVector2Array], pose: Transform2D) -> Transform2D:
		var back := pose.affine_inverse()
		var from := PackedVector2Array()
		var to := PackedVector2Array()
		for line in lines:
			var on_model := back * line
			for i in line.size():
				from.append(points[_nearest(on_model[i])])
			to.append_array(line)
		var a := LetterTry._middle(from)
		var b := LetterTry._middle(to)
		var yy := 0.0
		var y_to := 0.0
		for i in from.size():
			var y := from[i].y - a.y
			yy += y * y
			y_to += y * (to[i].y - b.y)
		# When there's little to go by, it stays as it is.
		var hold := from.size() * 60.0
		var high := (y_to + hold * pose.y.y) / (yy + hold)
		var xx := 0.0
		var x_to := 0.0
		var lean := pose.y.x
		for i in from.size():
			var x := from[i].x - a.x
			xx += x * x
			x_to += x * (to[i].x - b.x - lean * (from[i].y - a.y))
		var wide := (x_to + hold * pose.x.x) / (xx + hold)
		var off := 0.0
		for i in from.size():
			off += (from[i].y - a.y) * (to[i].x - b.x - wide * (from[i].x - a.x))
		lean = off / (yy + hold * 2.0)
		return _pose(wide, high, lean, b, a)


	func _measure(lines: Array[PackedVector2Array], dirs: Array[PackedVector2Array], pose: Transform2D) -> Dictionary:
		var back := pose.affine_inverse()
		var near: Array[PackedInt32Array] = []
		var cost := 0.0
		var all := 0.0
		var count := 0
		# Small writing is less exact.
		var kind := clampf(1.0 / sqrt(pose.y.y), 1.0, 1.5)
		# And lines made one by one don't end up exactly where they should.
		var apart := 1.3 if lines.size() > 1 else 1.0
		for n in lines.size():
			var on_model := back * lines[n]
			var size := on_model.size()
			var found := PackedInt32Array()
			var offs := PackedFloat32Array()
			var sum := 0.0
			for i in size:
				var at := on_model[i]
				var middle := _nearest(at)
				var way := back.basis_xform(dirs[n][i]).normalized()
				var best := INF
				var nearest := middle
				for k in range(maxi(middle - 3, 0), mini(middle + 4, points.size())):
					var off := at.distance_to(points[k]) + TURNED * absf(way.cross(ways[k]))
					if off < best:
						best = off
						nearest = k
				found.append(nearest)
				offs.append(best)
				sum += best
			near.append(found)
			all += sum
			count += size
			var worst := 0.0
			var window := maxi(size / 4, 3)
			var piece := 0.0
			for i in size:
				piece += offs[i]
				if i >= window:
					piece -= offs[i - window]
				if i >= window - 1:
					worst = maxf(worst, piece / window)
			cost = maxf(cost, maxf(sum / size / SLACK, worst / SLACK_WORST) / kind / apart)
		# The rest is for choosing between letters: how much it had to be stretched.
		cost = maxf(cost, all / count / SLACK / kind)
		cost += 0.25 * maxf(absf(log(pose.x.x / pose.y.y)) - 0.25, 0.0)
		return {"cost": cost, "near": near, "pose": pose}


	## Which points of the shape have something written along them.
	func _covered(near: Array[PackedInt32Array], lines: Array[PackedVector2Array], pose: Transform2D) -> PackedByteArray:
		var has := PackedByteArray()
		has.resize(points.size())
		var back := pose.affine_inverse()
		for n in near.size():
			var line := near[n]
			for i in line.size():
				# Up to the next one, if it's on the same line.
				var from := line[i]
				var to := line[i + 1] if i + 1 < line.size() and absi(line[i + 1] - from) < 9 else from
				for k in range(maxi(mini(from, to) - 1, 0), mini(maxi(from, to) + 2, points.size())):
					has[k] = 1
		for i in points.size():
			if has[i] == 0:
				for k in _twins[i]:
					if has[k] == 1:
						has[i] = 2
						break
		# Nobody makes corners as sharp as the shape has them: close by is fine too.
		if has.has(0):
			var at := PackedVector2Array()
			var way := PackedVector2Array()
			for line in lines:
				var on_model := back * line
				at.append_array(on_model)
				way.append_array(directions(on_model))
			for row in _gaps(has):
				# But a whole line that isn't there is missing, even when another one is close.
				if (row.y - row.x) * LetterShapes.STEP > CORNER:
					continue
				for i in range(row.x, row.y):
					for k in at.size():
						if absf(at[k].x - points[i].x) < NEAR and absf(at[k].y - points[i].y) < NEAR \
								and at[k].distance_to(points[i]) + TURNED * absf(way[k].cross(ways[i])) < NEAR:
							has[i] = 2
							break
		return has


	func _as_beginning(cost: float, left_over: Array[LetterShapes.Part], has: PackedByteArray, pose: Transform2D) -> float:
		for part in left_over:
			if not LetterTry.paper.encloses(LetterTry._bounds(pose * part.points)):
				return INF
		# Nobody begins in the middle of a line.
		var gap := int(GAP / LetterShapes.STEP)
		for n in parts.size():
			var row := has.slice(starts[n], starts[n + 1])
			var is_first := n == 0 or parts[n - 1].stroke != parts[n].stroke
			var is_last := n == parts.size() - 1 or parts[n + 1].stroke != parts[n].stroke
			# Where another line crosses it, a little of it is written too.
			if row.count(0) > row.size() * 0.75 or not is_first or not is_last:
				continue
			var from := 0
			while row[from] == 0:
				from += 1
			var to := row.size() - 1
			while row[to] == 0:
				to -= 1
			if from > gap and row.size() - 1 - to > gap:
				return INF
		return cost * (HALF if left_over.any(func(part: LetterShapes.Part) -> bool: return not parts.has(part)) else 1.0)


	## Most begin from the left: a single stem of an H is the first one.
	func _first_part(has: PackedByteArray) -> int:
		for n in parts.size():
			if has.slice(starts[n], starts[n + 1]).count(0) < (starts[n + 1] - starts[n]) * 0.8:
				return n
		return parts.size()


	func _begun_parts(has: PackedByteArray) -> int:
		var count := 0
		for n in parts.size():
			var share := has.slice(starts[n], starts[n + 1]).count(0) / float(starts[n + 1] - starts[n])
			count += int(share > MISSING and share < 1.0 - MISSING)
		return count


	static func _length(lines: Array[PackedVector2Array], pose: Transform2D) -> float:
		var back := pose.affine_inverse()
		var length := 0.0
		for line in lines:
			length += LetterShapes.length_of(back * line)
		return length


	## The part that has least of its own.
	func _thinnest(has: PackedByteArray) -> LetterShapes.Part:
		var best := 0
		var least := INF
		for n in parts.size():
			var share := has.slice(starts[n], starts[n + 1]).count(1) / float(starts[n + 1] - starts[n])
			if share < least:
				least = share
				best = n
		return parts[best]


	## Where nothing is written: from the first point up to, but not including, the last.
	func _gaps(has: PackedByteArray) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for n in parts.size():
			var from := -1
			for i in range(starts[n], starts[n + 1] + 1):
				var empty := i < starts[n + 1] and has[i] == 0
				if empty and from == -1:
					from = i
				elif not empty and from != -1:
					out.append(Vector2i(from, i))
					from = -1
		return out


	## The parts, or pieces of them, that aren't written yet.
	func _missing(has: PackedByteArray) -> Array[LetterShapes.Part]:
		var out: Array[LetterShapes.Part] = []
		for n in parts.size():
			var first := -1
			var last := -1
			var count := 0
			var row := 0
			var longest := 0
			for i in range(starts[n], starts[n + 1]):
				if has[i] == 0:
					count += 1
					row += 1
					longest = maxi(longest, row)
					last = i
					if first == -1:
						first = i
				else:
					row = 0
			var size := starts[n + 1] - starts[n]
			if longest * LetterShapes.STEP <= GAP and count <= maxf(size * MISSING, 4.0):
				continue
			if count > size * 0.8:
				out.append(parts[n])
				continue
			var rest := LetterShapes.Part.new()
			rest.stroke = parts[n].stroke
			rest.points = points.slice(maxi(first - 1, starts[n]), last + 1)
			out.append(rest)
		return out
