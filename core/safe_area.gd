class_name SafeArea
extends MarginContainer
## Keeps its content clear of the camera notch and rounded corners.

const PADDING := 24.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_margins()
	# The notch changes side when the phone is flipped, without any resize signal.
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_update_margins)
	add_child(timer)


func _update_margins() -> void:
	var left := PADDING
	var top := PADDING
	var right := PADDING
	var bottom := PADDING
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if window.x > 0.0 and window.y > 0.0 and safe.has_area():
			var to_view := get_viewport_rect().size / window
			left = maxf(left, safe.position.x * to_view.x)
			top = maxf(top, safe.position.y * to_view.y)
			right = maxf(right, (window.x - safe.end.x) * to_view.x)
			bottom = maxf(bottom, (window.y - safe.end.y) * to_view.y)
	add_theme_constant_override("margin_left", roundi(left))
	add_theme_constant_override("margin_top", roundi(top))
	add_theme_constant_override("margin_right", roundi(right))
	add_theme_constant_override("margin_bottom", roundi(bottom))
