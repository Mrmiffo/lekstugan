class_name GameLabel
extends Label
## Every word in the games is one of these, so that they all follow the capital letters setting.


static func create(words: String, font_size: int) -> GameLabel:
	var label := GameLabel.new()
	label.text = words
	label.uppercase = Settings.capitals
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", IconButton.INK)
	label.add_theme_color_override("font_outline_color", Color.WHITE)
	label.add_theme_constant_override("outline_size", font_size / 4)
	return label
