class_name ShopArt
## Finds the pictures. Some of the goods come from the kitchen.

const INK := CookArt.INK
const FOLDER := "res://games/shop/art/%s.svg"

static var _textures: Dictionary[String, Texture2D] = {}


static func texture(art: String) -> Texture2D:
	if not _textures.has(art):
		_textures[art] = load(FOLDER % art) if ResourceLoader.exists(FOLDER % art) else CookArt.texture(art)
	return _textures[art]


static func sprite(art: String, height: float) -> Sprite2D:
	var picture := Sprite2D.new()
	picture.texture = texture(art)
	picture.scale = Vector2.ONE * height / picture.texture.get_height()
	return picture


## As large as it can be without being larger than this, in any direction.
static func fitted(art: String, most: float) -> Sprite2D:
	var picture := Sprite2D.new()
	picture.texture = texture(art)
	picture.scale = Vector2.ONE * most / maxf(picture.texture.get_width(), picture.texture.get_height())
	return picture


## Words with their middle at a place. Their size isn't known before they are shown.
static func words(on: Node2D, text: String, at: Vector2, font_size: int) -> GameLabel:
	var label := GameLabel.create(text, font_size)
	label.add_theme_constant_override("outline_size", 0)
	label.ready.connect(func() -> void: center(label))
	label.set_meta("at", at)
	on.add_child(label)
	return label


## Has to be called when the words have changed.
static func center(label: Label) -> void:
	if label.is_inside_tree():
		label.reset_size()
		label.position = label.get_meta("at") - label.size / 2.0


## A small yellow sign with a price on it.
static func price_tag(price: int, more := "") -> Node2D:
	var tag := Node2D.new()
	var label := words(tag, "%d kr%s" % [price, more], Vector2.ZERO, 38)
	tag.draw.connect(func() -> void:
		var half := Vector2(label.get_minimum_size().x / 2.0 + 18.0, 28.0)
		CookArt.box(tag, Rect2(-half, half * 2.0), Color("fff6c9"), 16, 5))
	return tag
