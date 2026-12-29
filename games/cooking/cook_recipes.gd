class_name CookRecipes
## Everything she can make. A recipe is a list of steps; "do" is a file in steps/.
## To add a recipe: add an entry here, and a picture called dish_<id>.svg in art/.

const PINK := Color("ff9ec4")
const WHITE := Color("fffaf0")
const BROWN := Color("8d5a3b")
const BLUE := Color("9ad9f7")
const SWEETS := ["strawberry", "cherry", "blueberry", "sprinkles", "chocolate", "candle"]

const BAKE: Array[Dictionary] = [
	{"id": "cake", "title": "Tårta", "steps": [
		{"do": "crack", "title": "Knäck äggen", "count": 2},
		{"do": "add", "title": "Häll i", "items": ["sugar", "butter", "flour", "milk"]},
		{"do": "mix", "title": "Vispa", "color": Color("f8dd96")},
		{"do": "pour", "title": "Häll i formen", "into": "tin"},
		{"do": "oven", "title": "Grädda", "food": "cake", "heat": 175, "time": 10},
		{"do": "spread", "title": "Bred på grädde", "food": "cake", "colors": [PINK, WHITE, BROWN, BLUE]},
		{"do": "decorate", "title": "Dekorera", "food": "cake", "toppings": SWEETS},
		{"do": "eat", "title": "Smaklig måltid!", "food": "cake"},
	]},
	{"id": "muffins", "title": "Muffins", "steps": [
		{"do": "crack", "title": "Knäck ägget", "count": 1},
		{"do": "add", "title": "Häll i", "items": ["milk", "sugar", "cocoa", "flour"]},
		{"do": "mix", "title": "Vispa", "color": Color("a86f47")},
		{"do": "pour", "title": "Fyll formarna", "into": "cup", "count": 3},
		{"do": "oven", "title": "Grädda", "food": "muffins", "heat": 200, "time": 8},
		{"do": "spread", "title": "Bred på glasyr", "food": "muffins", "colors": [WHITE, PINK, BLUE, BROWN]},
		{"do": "decorate", "title": "Dekorera", "food": "muffins", "toppings": SWEETS},
		{"do": "eat", "title": "Smaklig måltid!", "food": "muffins"},
	]},
	{"id": "cookies", "title": "Kakor", "steps": [
		{"do": "add", "title": "Häll i", "items": ["butter", "sugar", "flour"]},
		{"do": "crack", "title": "Knäck ägget", "count": 1},
		{"do": "mix", "title": "Rör ihop degen", "tool": "spoon", "color": Color("f0cf9a")},
		{"do": "roll", "title": "Kavla degen", "shape": Vector2(620, 330)},
		{"do": "cut", "title": "Ta ut kakor"},
		{"do": "oven", "title": "Grädda", "food": "cookies", "heat": 200, "time": 6},
		{"do": "decorate", "title": "Dekorera", "food": "cookies",
			"toppings": ["sprinkles", "chocolate", "blueberry", "strawberry", "cherry"]},
		{"do": "eat", "title": "Smaklig måltid!", "food": "cookies"},
	]},
]
const COOK: Array[Dictionary] = [
	{"id": "pasta", "title": "Pasta", "steps": [
		{"do": "heat", "title": "Koka upp vattnet", "vessel": "pot", "water": Color("a9e0fb"), "level": 6},
		{"do": "add", "title": "Häll i pastan", "vessel": "pot", "items": ["pasta"]},
		{"do": "mix", "title": "Rör om", "vessel": "pot", "tool": "spoon", "color": Color("cdeaf5")},
		{"do": "chop", "title": "Hacka", "items": ["tomato", "onion"]},
		{"do": "heat", "title": "Värm pannan", "vessel": "pan", "water": Color("f3dc7a"), "level": 4},
		{"do": "add", "title": "Häll i", "vessel": "pan", "items": ["onion_cut", "tomato_cut", "tomato_jar"]},
		{"do": "mix", "title": "Rör om", "vessel": "pan", "tool": "spoon", "color": Color("e8503a")},
		{"do": "add", "title": "Lägg upp maten", "vessel": "plate", "items": ["pasta_cooked", "sauce", "cheese"]},
		{"do": "eat", "title": "Smaklig måltid!", "vessel": "plate", "tool": "fork"},
	]},
	{"id": "soup", "title": "Soppa", "steps": [
		{"do": "chop", "title": "Hacka", "items": ["carrot", "potato", "leek"]},
		{"do": "heat", "title": "Koka upp vattnet", "vessel": "pot", "water": Color("a9e0fb"), "level": 6},
		{"do": "add", "title": "Häll i", "vessel": "pot", "items": ["carrot_cut", "potato_cut", "leek_cut"]},
		{"do": "mix", "title": "Rör om", "vessel": "pot", "tool": "spoon", "color": Color("ffc869")},
		{"do": "pour", "title": "Häll upp soppan", "from": "pot", "into": "deep_plate"},
		{"do": "eat", "title": "Smaklig måltid!", "vessel": "deep_plate", "tool": "spoon"},
	]},
	{"id": "pizza", "title": "Pizza", "steps": [
		{"do": "add", "title": "Häll i", "items": ["water", "yeast", "flour", "oil"]},
		{"do": "mix", "title": "Rör ihop degen", "tool": "spoon", "color": Color("f7e1b5")},
		{"do": "roll", "title": "Kavla degen", "shape": Vector2(330, 330)},
		{"do": "spread", "title": "Bred på tomatsås", "food": "pizza", "colors": [Color("e8503a")]},
		{"do": "chop", "title": "Hacka", "items": ["paprika"]},
		{"do": "decorate", "title": "Lägg på", "food": "pizza",
			"toppings": ["cheese_bits", "paprika_ring", "mushroom", "salami", "olive", "basil"]},
		{"do": "oven", "title": "Grädda", "food": "pizza", "heat": 225, "time": 8},
		{"do": "eat", "title": "Smaklig måltid!", "food": "pizza"},
	]},
]

## What goes in the bowls and pots. "kind" is how it looks once it's in there:
## soft things disappear when stirred, the others stay visible.
## "wet" things sound like it. Without "art" it's shown as a small bowl of the thing.
const PANTRY := {
	"sugar": {"word": "Socker", "art": "sugar", "color": Color("ffffff"), "kind": "soft"},
	"flour": {"word": "Mjöl", "art": "flour", "color": Color("fff3dc"), "kind": "soft"},
	"cocoa": {"word": "Kakao", "art": "cocoa", "color": Color("7a4a2e"), "kind": "soft"},
	"milk": {"word": "Mjölk", "art": "milk", "color": Color("fdfdfd"), "kind": "soft", "wet": true},
	"water": {"word": "Vatten", "art": "water", "color": Color("bfe9fb"), "kind": "soft", "wet": true},
	"oil": {"word": "Olja", "art": "oil", "color": Color("e9d85f"), "kind": "soft", "wet": true},
	"butter": {"word": "Smör", "art": "butter", "color": Color("ffe169"), "kind": "soft", "whole": true},
	"yeast": {"word": "Jäst", "art": "yeast", "color": Color("d8c3a0"), "kind": "soft", "whole": true},
	"pasta": {"word": "Pasta", "art": "pasta_bag", "color": Color("ffcf5c"), "kind": "pasta"},
	"tomato_jar": {"word": "Tomatsås", "art": "tomato_jar", "color": Color("e5383b"), "kind": "soft", "wet": true},
	"cheese": {"word": "Ost", "art": "cheese", "color": Color("ffe58a"), "kind": "grated"},
	"tomato": {"word": "Tomat", "art": "tomato"},
	"onion": {"word": "Lök", "art": "onion"},
	"carrot": {"word": "Morot", "art": "carrot"},
	"potato": {"word": "Potatis", "art": "potato"},
	"leek": {"word": "Purjolök", "art": "leek"},
	"paprika": {"word": "Paprika", "art": "paprika"},
	"tomato_cut": {"word": "Tomat", "color": Color("ff4d4d"), "kind": "chunk"},
	"onion_cut": {"word": "Lök", "color": Color("f4e6b8"), "kind": "chunk"},
	"carrot_cut": {"word": "Morot", "color": Color("ff9f1c"), "kind": "chunk"},
	"potato_cut": {"word": "Potatis", "color": Color("f3dc9b"), "kind": "chunk"},
	"leek_cut": {"word": "Purjolök", "color": Color("8ecb5a"), "kind": "chunk"},
	"pasta_cooked": {"word": "Pasta", "color": Color("ffd873"), "kind": "pasta"},
	"sauce": {"word": "Sås", "color": Color("e8503a"), "kind": "sauce", "wet": true},
}
