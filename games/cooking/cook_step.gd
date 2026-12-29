class_name CookStep
extends Node2D
## One step of a recipe. The steps in steps/ build on this.
## Everything is placed on a stage of 1920x1080, and touches arrive in the same measure.

signal finished

## Where the table starts when we look at it from the side, and from above.
const FROM_SIDE := 640.0
const FROM_ABOVE := 150.0
const CHECK_AT := Vector2(1730, 850)
const CHECK := preload("res://core/icons/check.svg")

var options: Dictionary
var dish: CookDish
var is_done := false

var _word: Label


## Called once the step is on the stage.
func start() -> void:
	pass


func press(_at: Vector2) -> void:
	pass


func drag(_at: Vector2) -> void:
	pass


func release(_at: Vector2) -> void:
	pass


## What the helping hand shows: a path to follow, one point to tap, or nothing to do right now.
func hint() -> PackedVector2Array:
	return PackedVector2Array()


func table_top() -> float:
	return FROM_SIDE


func finish() -> void:
	if not is_done:
		is_done = true
		finished.emit()


func add_vessel(kind: String, at: Vector2, size := 1.0) -> CookVessel:
	var vessel := CookVessel.create(kind, dish.pan(kind))
	vessel.position = at
	vessel.scale = Vector2.ONE * size
	add_child(vessel)
	return vessel


func add_picture(art: String, at: Vector2, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = CookArt.texture(art)
	sprite.position = at
	sprite.scale = Vector2.ONE * height / sprite.texture.get_height()
	add_child(sprite)
	return sprite


func add_check() -> Node2D:
	var check := Node2D.new()
	check.position = CHECK_AT
	check.draw.connect(func() -> void:
		check.draw_circle(Vector2.ZERO, 112, CookArt.INK)
		check.draw_circle(Vector2.ZERO, 104, Color("359a72"))
		check.draw_circle(Vector2(-6, -8), 95, Color("5cc796"))
		CookArt.gloss(check, CookArt.oval(Vector2.ZERO, 80, 80, PI * 1.08, PI * 1.38), 12.0)
		CookArt.stamp(check, CHECK, Vector2.ZERO, 150))
	check.hide()
	add_child(check)
	return check


func is_check_touched(check: Node2D, at: Vector2) -> bool:
	return check.visible and at.distance_to(CHECK_AT) < 140.0


## A word that pops up, so she sees how it's written.
func say(word: String, at: Vector2, font_size := 90) -> void:
	if is_instance_valid(_word):
		_word.queue_free()
	var label := CookArt.label(word, font_size)
	_word = label
	add_child(label)
	label.z_index = 20
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	label.position = at - label.size / 2.0
	label.scale = Vector2.ONE * 0.3
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


## Crumbs, flour or splashes flying about.
func splash(at: Vector2, color: Color, count := 14, force := 420.0) -> void:
	var bits := CPUParticles2D.new()
	bits.position = at
	bits.z_index = 15
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.amount = count
	bits.lifetime = 0.7
	bits.direction = Vector2.UP
	bits.spread = 80.0
	bits.gravity = Vector2(0, 1500)
	bits.initial_velocity_min = force * 0.5
	bits.initial_velocity_max = force
	var is_party := force >= 700.0
	bits.texture = CookArt.texture("spark" if is_party else "crumb")
	bits.scale_amount_min = 0.25 if is_party else 0.15
	bits.scale_amount_max = 0.7 if is_party else 0.35
	if is_party:
		bits.angle_max = 360.0
		bits.angular_velocity_min = -300.0
		bits.angular_velocity_max = 300.0
	bits.color = color
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


func pop(node: Node2D, size: float) -> void:
	node.scale = Vector2.ONE * size * 0.6
	node.create_tween().tween_property(node, "scale", Vector2.ONE * size, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
