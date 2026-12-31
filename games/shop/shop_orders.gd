class_name ShopOrders
## What everything costs, and what the customers want. All prices are whole kronor, and different enough
## that she needs all the coins.

const SCOOP := 8
const FLAVOURS: Dictionary[String, String] = {"vanilla": "Vanilj", "chocolate": "Choklad", "strawberry": "Jordgubb",
		"pear": "Päron", "blueberry": "Blåbär", "orange": "Apelsin"}
## Its name, and what it costs. For what is weighed: what a kilo costs.
const TOPPINGS: Dictionary[String, Array] = {"sprinkles": ["Strössel", 2], "sauce": ["Chokladsås", 3], "cherry": ["Körsbär", 4], "wafer": ["Rån", 5]}
const VEGETABLES: Dictionary[String, Array] = {"potato": ["Potatis", 1], "carrot": ["Morot", 2], "onion": ["Lök", 3],
		"tomato": ["Tomat", 4], "paprika": ["Paprika", 5], "cucumber": ["Gurka", 6]}
const PACKAGES: Dictionary[String, Array] = {"pasta_bag": ["Pasta", 9], "sugar": ["Socker", 10], "tomato_jar": ["Tomatsås", 11],
		"milk": ["Mjölk", 12], "flour": ["Mjöl", 13], "butter": ["Smör", 14], "cocoa": ["Kakao", 16]}
const BY_WEIGHT: Dictionary[String, Array] = {"potato": ["Potatis", 3], "carrot": ["Morötter", 4], "apple": ["Äpplen", 5],
		"banana": ["Bananer", 6], "tomato": ["Tomater", 7]}
## The first customer buys a little, the last one more. They pay with at most 20, 50 and 100 kronor.
const MOST: Array[int] = [20, 50, 100]


## What is wanted by customer number 0, 1 or 2.
##   ice: flavours, toppings   vegetables: counts   grocery: goods, as [name, kilos], with 0 for what is scanned
static func make(shop: String, number: int) -> Dictionary:
	while true:
		var order: Dictionary = {"ice": _ice, "vegetables": _vegetables, "grocery": _grocery}[shop].call(number)
		order["total"] = total(order)
		if order["total"] < MOST[number]:
			order["paid"] = payment(order["total"], MOST[number])
			return order
	return {}


static func total(order: Dictionary) -> int:
	var all: int = order.get("flavours", []).size() * SCOOP
	for topping: String in order.get("toppings", []):
		all += TOPPINGS[topping][1]
	for vegetable: String in order.get("counts", {}):
		all += VEGETABLES[vegetable][1] * order["counts"][vegetable]
	for one: Array in order.get("goods", []):
		all += price_of(one[0], one[1])
	return all


static func price_of(name_of: String, kilos: int) -> int:
	return BY_WEIGHT[name_of][1] * kilos if kilos else PACKAGES[name_of][1]


## What the customer pays with: always more than it costs, and nothing that isn't needed.
static func payment(price: int, most: int) -> Array[int]:
	var ways: Array[Array] = []
	for way: Array in [[10], [20], [50], [100], [20, 20], [50, 20], [50, 20, 20]]:
		var worth := 0
		for one: int in way:
			worth += one
		if worth > price and worth <= most and worth - int(way[-1]) < price:
			ways.append(way)
	var paid: Array[int] = []
	paid.assign(ways.pick_random())
	return paid


static func _some(from: Array, count: int) -> Array:
	var all := from.duplicate()
	all.shuffle()
	return all.slice(0, count)


static func _ice(number: int) -> Dictionary:
	var flavours := []
	for i in number + 1:
		flavours.append(FLAVOURS.keys().pick_random())
	return {"flavours": flavours, "toppings": _some(TOPPINGS.keys(), [1, randi_range(1, 2), 2][number])}


static func _vegetables(number: int) -> Dictionary:
	var counts := {}
	for vegetable: String in _some(VEGETABLES.keys(), number + 2 if number < 2 else randi_range(3, 4)):
		counts[vegetable] = randi_range(1, 3 + mini(number, 1))
	return {"counts": counts}


static func _grocery(number: int) -> Dictionary:
	var goods := []
	for package: String in _some(PACKAGES.keys(), [1, randi_range(1, 2), randi_range(2, 3)][number]):
		goods.append([package, 0])
	for loose: String in _some(BY_WEIGHT.keys(), [1, 1, 2][number]):
		goods.append([loose, randi_range(1, mini(number, 1) + 2)])
	goods.shuffle()
	return {"goods": goods}
