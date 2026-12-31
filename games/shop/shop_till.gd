class_name ShopTill
extends Node2D
## The till. Shows what everything costs so far.

const AT := Vector2(1690, 400)
const HEIGHT := 470.0
const DISPLAY := Vector2(0, -145)

var sum := 0

var _label: Label
var _picture: Sprite2D
var _shown := 0
## What has arrived: the display counts towards it.
var _arrived := 0
var _next_tick := 0.0


static func create() -> ShopTill:
	var till := ShopTill.new()
	till.position = AT
	till._picture = ShopArt.sprite("till", HEIGHT)
	till.add_child(till._picture)
	till._label = ShopArt.words(till, "", DISPLAY, 96)
	till._label.add_theme_color_override("font_color", Color("9ff5b8"))
	till._show(0)
	return till


func _show(kronor: int) -> void:
	_shown = kronor
	_label.text = "%d kr" % kronor
	ShopArt.center(_label)


func clear() -> void:
	sum = 0
	_arrived = 0
	_show(0)


func _process(delta: float) -> void:
	_next_tick -= delta
	if _shown == _arrived or _next_tick > 0.0:
		return
	# Never slow, also when it's a lot.
	_next_tick = 0.05
	_show(_shown + signi(_arrived - _shown) * ceili(absi(_arrived - _shown) / 12.0))
	Sounds.play("tick")


## The price flies here from the goods, and the number counts up. Or down, when something is put back.
func add(price: int, from: Vector2) -> void:
	sum += price
	var words := GameLabel.create("%s%d kr" % ["+" if price > 0 else "−", absi(price)], 76)
	get_parent().add_child(words)
	words.z_index = 25
	words.reset_size()
	words.pivot_offset = words.size / 2.0
	words.position = from - words.size / 2.0
	var fly := words.create_tween()
	fly.tween_property(words, "position:y", words.position.y - 70.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fly.tween_interval(0.15)
	fly.tween_property(words, "position", position + DISPLAY - words.size / 2.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fly.parallel().tween_property(words, "scale", Vector2.ONE * 0.5, 0.4).set_ease(Tween.EASE_IN)
	fly.tween_callback(func() -> void:
		_arrived += price
		words.queue_free())


func hop() -> void:
	var up := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.tween_property(self, "scale", Vector2.ONE * 1.1, 0.12)
	up.tween_property(self, "scale", Vector2.ONE, 0.2)
