extends CookStep
## Cut cookies out of the rolled dough: pick a shape, then tap the dough.

const MIDDLE := Vector2(960, 610)
const HALF := Vector2(620, 330)
const MOST := 8
const APART := 205.0
const HINTS: Array[Vector2] = [Vector2(-390, 0), Vector2(-135, -165), Vector2(135, -165), Vector2(-135, 80), Vector2(135, 80)]

var _choices: CookChoices
var _check: Node2D


func start() -> void:
	_choices = CookChoices.new()
	_choices.tint = Color("a9c7dd")
	_choices.setup(["cookie_heart", "cookie_star", "cookie_man", "cookie_round"],
			[Vector2(170, 280), Vector2(170, 490), Vector2(170, 700), Vector2(170, 910)])
	add_child(_choices)
	_check = add_check()


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	if is_check_touched(_check, at):
		finish()
	elif not _choices.press(at):
		_cut(at)


func drag(at: Vector2) -> void:
	_choices.drag(at)


func release(at: Vector2) -> void:
	if _choices.release(at):
		_cut(at)


func hint() -> PackedVector2Array:
	if dish.cookies.size() < 4:
		for at in HINTS:
			if _is_free(at):
				return [MIDDLE + at]
	return [CHECK_AT] if _check.visible else []


func _cut(where: Vector2) -> void:
	var inside := (where - MIDDLE) / HALF
	if is_done or inside.length() > 1.05:
		return
	var at := inside.limit_length(0.76) * HALF
	if not _is_free(at):
		return
	dish.cookies.append({"art": _choices.picked, "at": at})
	Sounds.play("cut")
	splash(where, Color.WHITE, 8, 280)
	queue_redraw()
	if not _check.visible:
		_check.show()
		pop(_check, 1.0)
	if dish.cookies.size() == MOST:
		finish()


func _is_free(at: Vector2) -> bool:
	return not dish.cookies.any(func(cookie: Dictionary) -> bool: return at.distance_to(cookie["at"]) < APART)


func _draw() -> void:
	CookArt.fill_oval(self, MIDDLE, HALF.x, HALF.y, dish.dough, CookArt.LINE)
	for cookie in dish.cookies:
		var art := CookArt.texture(cookie["art"])
		CookArt.stamp(self, art, MIDDLE + cookie["at"] + Vector2(0, 7), 222, 0.0, Color("8a6a48"))
		CookArt.stamp(self, art, MIDDLE + cookie["at"], 215, 0.0, dish.dough.lightened(0.35))
