class_name Words
## All words with a picture, for every game about words. This is the only place to add one:
##
##     "anka": NIGHT % "duck",
##
## The word as it's spelled, in small letters, and any picture in the project. That's all: the games sort the
## words by length, and make pages and levels out of them. The test `words` tells if something is wrong with one.
##
## A good word is one she'd say when she sees the picture, without thinking twice.

const KITCHEN := "res://games/cooking/art/%s.svg"
const STAMP := "res://games/drawing/stamps/%s.svg"
const MEADOW := "res://core/meadow/%s.svg"
const ICON := "res://core/icons/%s.svg"
const MENU := "res://menu/%s.svg"
const CITY := "res://games/city/art/%s.svg"
const NIGHT := "res://games/night/art/%s.svg"
const SHOP := "res://games/shop/art/%s.svg"
## Pictures that are only for the words: figures from the puzzles (make_scenes.py) and a few more (make_art.py).
const OWN := "res://games/words/art/%s.svg"

## Shortest and longest that the games have room for.
const LEAST := 2
const MOST := 9

const ALL: Dictionary[String, String] = {
	# Rita and the meadow
	"sol": STAMP % "sun",
	"bil": STAMP % "car",
	"hus": STAMP % "house",
	"katt": STAMP % "cat",
	"hund": STAMP % "dog",
	"fisk": STAMP % "fish",
	"krona": STAMP % "crown",
	"blomma": STAMP % "flower",
	"hjärta": STAMP % "heart",
	"fjäril": STAMP % "butterfly",
	"stjärna": STAMP % "star",
	"regnbåge": STAMP % "rainbow",
	"moln": MEADOW % "cloud",
	"gräs": MEADOW % "grass",
	"penna": ICON % "pencil",
	"pensel": ICON % "brush",
	"pussel": MENU % "puzzle",
	# Köket
	"ost": KITCHEN % "cheese",
	"lök": KITCHEN % "onion",
	"ägg": KITCHEN % "egg",
	"ugn": KITCHEN % "step_oven",
	"hand": KITCHEN % "hand",
	"sked": KITCHEN % "spoon",
	"kniv": KITCHEN % "knife",
	"visp": KITCHEN % "whisk",
	"ljus": KITCHEN % "candle",
	"smör": KITCHEN % "butter",
	"mjöl": KITCHEN % "flour",
	"olja": KITCHEN % "oil",
	"skål": KITCHEN % "step_bowl",
	"tomat": KITCHEN % "tomato",
	"morot": KITCHEN % "carrot",
	"pizza": KITCHEN % "dish_pizza",
	"pasta": KITCHEN % "dish_pasta",
	"soppa": KITCHEN % "dish_soup",
	"tårta": KITCHEN % "dish_cake",
	"kakor": KITCHEN % "dish_cookies",
	"svamp": KITCHEN % "mushroom",
	"mjölk": KITCHEN % "milk",
	"kavel": KITCHEN % "pin",
	"gaffel": KITCHEN % "fork",
	"muffin": KITCHEN % "dish_muffins",
	"socker": KITCHEN % "sugar",
	"vatten": KITCHEN % "water",
	"blåbär": KITCHEN % "blueberry",
	"paprika": KITCHEN % "paprika",
	"potatis": KITCHEN % "potato",
	"choklad": OWN % "chocolate",
	"körsbär": KITCHEN % "cherry",
	"kastrull": KITCHEN % "step_stove",
	"purjolök": KITCHEN % "leek",
	"kockmössa": KITCHEN % "chef_hat",
	"jordgubbe": KITCHEN % "strawberry",
	# Affär
	"påse": SHOP % "bag",
	"äpple": SHOP % "apple",
	"banan": SHOP % "banana",
	"gurka": SHOP % "cucumber",
	"glass": OWN % "ice_cream",
	# Brandkår, Polis and Ambulans
	"eld": CITY % "flame",
	"träd": CITY % "tree",
	"tjuv": CITY % "robber",
	"nalle": CITY % "teddy",
	"stege": OWN % "ladder",
	"plåster": CITY % "plaster",
	"sjukhus": CITY % "hospital",
	"polisbil": CITY % "police_car",
	"brandbil": CITY % "fire_engine",
	"ambulans": CITY % "ambulance",
	# Godnatt
	"toa": NIGHT % "toilet_open",
	"säng": NIGHT % "bed",
	"måne": NIGHT % "moon",
	"tvål": NIGHT % "soap",
	"anka": NIGHT % "duck",
	"kran": NIGHT % "faucet",
	"korg": NIGHT % "basket",
	"dino": NIGHT % "toy_dino",
	"lampa": NIGHT % "lamp_on",
	"mössa": NIGHT % "cap_1",
	"tröja": OWN % "shirt",
	"byxor": OWN % "trousers",
	"kanin": OWN % "rabbit",
	"spegel": NIGHT % "mirror",
	"handduk": NIGHT % "towel",
	"pyjamas": NIGHT % "pyjamas_1",
	"fönster": NIGHT % "window_night",
	"tandkräm": NIGHT % "tube",
	"bläckfisk": NIGHT % "toy_octopus",
	# Pussel and Färglägg
	"ren": OWN % "reindeer",
	"gran": OWN % "gran",
	"palm": OWN % "palm",
	"slott": OWN % "castle",
	"drake": OWN % "dragon",
	"raket": OWN % "rocket",
	"tomte": OWN % "tomte",
	"lucia": OWN % "lucia",
	"fågel": OWN % "bird",
	"paket": OWN % "gift",
	"snäcka": OWN % "shell",
	"snögubbe": OWN % "snowman",
	"enhörning": OWN % "unicorn",
}

## Pictures that are easily taken for each other. Never together where she has to tell them apart.
## Only needed for words that are about as long.
const ALIKE: Array[Array] = [
	["träd", "gran", "palm", "gräs"],
	["anka", "fågel"],
	["dino", "drake"],
	["skål", "soppa"],
	["mjöl", "socker"],
	["spegel", "fönster"],
]

static var _sorted: Array[String] = []


## From short to long, and otherwise in the order above.
static func list() -> Array[String]:
	if _sorted.is_empty():
		var order := ALL.keys()
		_sorted.assign(order)
		_sorted.sort_custom(func(a: String, b: String) -> bool:
			return a.length() < b.length() or (a.length() == b.length() and order.find(a) < order.find(b)))
	return _sorted


static func picture(word: String) -> String:
	return ALL[word]


static func are_alike(a: String, b: String) -> bool:
	return ALIKE.any(func(group: Array) -> bool: return a in group and b in group)
