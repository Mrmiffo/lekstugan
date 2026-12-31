class_name Money
extends Node2D
## A coin or a note. The colours and sizes are like those of Swedish money, so that she knows them again.

const VALUES: Array[int] = [1, 2, 5, 10, 20, 50, 100]
const NOTES: Array[int] = [20, 50, 100]
## In millimetres. Yes, the ten is smaller than the five.
const WIDE: Dictionary[int, float] = {1: 19.5, 2: 22.5, 5: 23.75, 10: 20.5, 20: 120.0, 50: 126.0, 100: 133.0}
const COLORS: Dictionary[int, Color] = {1: Color("e39a6b"), 2: Color("e39a6b"), 5: Color("ffd257"), 10: Color("ffd257"),
		20: Color("b79be8"), 50: Color("ffb074"), 100: Color("86bdf2")}
## Pixels for each millimetre. Notes are shown smaller than they are beside the coins.
const COIN_SCALE := 5.6
const NOTE_SCALE := 2.0

var value := 1


static func create(new_value: int) -> Money:
	var money := Money.new()
	money.value = new_value
	var is_note := new_value in NOTES
	var picture := Sprite2D.new()
	picture.texture = ShopArt.texture(("note_%d" if is_note else "coin_%d") % new_value)
	picture.scale = Vector2.ONE * WIDE[new_value] * (NOTE_SCALE if is_note else COIN_SCALE) / picture.texture.get_width()
	money.add_child(picture)
	# On a note it's beside the picture.
	ShopArt.words(money, str(new_value), Vector2(-size_of(new_value).x * 0.2 if is_note else 0.0, 0), 76 if is_note else 64)
	return money


static func size_of(which: int) -> Vector2:
	if which in NOTES:
		return Vector2(WIDE[which], 66.0) * NOTE_SCALE
	return Vector2.ONE * WIDE[which] * COIN_SCALE


## As few coins and notes as possible.
static func fewest(amount: int) -> Array[int]:
	var all: Array[int] = []
	for i in range(VALUES.size() - 1, -1, -1):
		while amount >= VALUES[i]:
			all.append(VALUES[i])
			amount -= VALUES[i]
	return all


static func sum(all: Array[int]) -> int:
	return all.reduce(func(so_far: int, one: int) -> int: return so_far + one, 0)
