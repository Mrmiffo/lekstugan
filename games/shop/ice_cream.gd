class_name IceCream
extends Node2D
## A cone with scoops and toppings. The tip of the cone is at the position.

const SCOOP := 175.0
const UP := 92.0
const CONE_HIGH := 235.0

var flavours: Array[String] = []
var toppings: Array[String] = []

var _scoops: Array[Sprite2D] = []
var _tops: Dictionary[String, Sprite2D] = {}


static func create(with: Array = [], topped: Array = []) -> IceCream:
	var ice := IceCream.new()
	ice._add("cone", CONE_HIGH, Vector2(0, -CONE_HIGH / 2.0))
	for flavour: String in with:
		ice.add_scoop(flavour)
	for topping: String in topped:
		ice.add_topping(topping)
	return ice


func _add(art: String, height: float, at: Vector2) -> Sprite2D:
	var sprite := ShopArt.sprite(art, height)
	sprite.position = at
	add_child(sprite)
	return sprite


## The middle of a scoop.
func place(number: int) -> Vector2:
	return Vector2(0, -CONE_HIGH - 42.0 - UP * number)


func top() -> Vector2:
	return place(maxi(flavours.size() - 1, 0))


func add_scoop(flavour: String) -> void:
	flavours.append(flavour)
	var scoop := _add("scoop_" + flavour, SCOOP * 100.0 / 120.0, place(flavours.size() - 1))
	_scoops.append(scoop)
	# The lower ones are in front, or the drops would cover them.
	scoop.z_index = 0
	_place_tops()


func add_topping(topping: String) -> void:
	toppings.append(topping)
	_tops[topping] = _add("top_" + topping, {"sauce": 112.0, "sprinkles": 98.0, "cherry": 92.0, "wafer": 175.0}[topping], Vector2.ZERO)
	_place_tops()


func _place_tops() -> void:
	# Sauce first, and the cherry on top of it all.
	var order := {"wafer": Vector2(58, -92), "sauce": Vector2(0, -26), "sprinkles": Vector2(0, -26), "cherry": Vector2(-8, -100)}
	for topping: String in order:
		if _tops.has(topping):
			var sprite := _tops[topping]
			sprite.position = top() + order[topping]
			if topping == "wafer":
				sprite.rotation = 0.42
				# Stuck into the uppermost scoop, from behind.
				if not _scoops.is_empty():
					move_child(sprite, _scoops[-1].get_index() - int(sprite.get_index() < _scoops[-1].get_index()))
			else:
				move_child(sprite, -1)
