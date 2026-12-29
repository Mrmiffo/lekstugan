class_name CookKnob
extends Node2D
## A big dial with numbers. Turn it to the green mark.

const TURN := deg_to_rad(135.0)
const RADIUS := 240.0

var low := 0.0
var high := 10.0
var target := 5.0
## Distance between the numbers.
var mark := 1.0
var suffix := ""
var color := Color("ff8fab")
var value := 0.0:
	set(new_value):
		value = new_value
		queue_redraw()


func is_right() -> bool:
	return absf(value - target) <= (high - low) * 0.05


func is_touched(at: Vector2) -> bool:
	return at.distance_to(position) < RADIUS * 1.25


## Points the dial at a finger.
func turn_to(finger: Vector2, pressing: bool) -> void:
	var angle := Vector2.UP.angle_to(finger - position)
	var turned := remap(clampf(angle, -TURN, TURN), -TURN, TURN, low, high)
	# Don't jump from the last number to the first across the gap at the bottom.
	if pressing or absf(turned - value) < (high - low) * 0.6:
		if floori(turned / mark) != floori(value / mark):
			Sounds.play("tick", remap(turned, low, high, 0.8, 1.3))
		value = turned


func place(number: float, distance := RADIUS * 0.62) -> Vector2:
	return position + Vector2.UP.rotated(_angle(number)) * distance


func hint() -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in 13:
		path.append(place(lerpf(value, target, i / 12.0)))
	return path


func _angle(number: float) -> float:
	return remap(number, low, high, -TURN, TURN)


func _draw() -> void:
	draw_circle(Vector2(0, 16), RADIUS + 6, CookArt.INK)
	draw_circle(Vector2(0, 16), RADIUS - 2, Color("ffcb52"))
	draw_circle(Vector2.ZERO, RADIUS + 6, CookArt.INK)
	draw_circle(Vector2.ZERO, RADIUS, Color("fffdf8"))
	var reach := (high - low) * 0.05
	draw_arc(Vector2.ZERO, RADIUS - 22, _angle(target - reach) - PI / 2, _angle(target + reach) - PI / 2, 12,
			Color("52b788"), 40.0, true)
	var number := low
	while number <= high + 0.01:
		var out := Vector2.UP.rotated(_angle(number))
		draw_line(out * (RADIUS - 6), out * (RADIUS - 24), CookArt.INK, 6.0, true)
		CookArt.text(self, str(roundi(number)), out * (RADIUS - 64), 40)
		number += mark
	draw_circle(Vector2.ZERO, 124, CookArt.INK)
	draw_circle(Vector2.ZERO, 118, CookArt.shadow(color))
	draw_circle(Vector2(-7, -8), 107, color)
	CookArt.gloss(self, CookArt.oval(Vector2.ZERO, 90, 90, PI * 1.08, PI * 1.38), 12.0)
	var points := Vector2.UP.rotated(_angle(value))
	draw_line(points * 20, points * 100, CookArt.INK, 34.0, true)
	draw_line(points * 24, points * 98, Color.WHITE, 20.0, true)
