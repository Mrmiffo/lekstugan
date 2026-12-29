shader_type canvas_item;
// Makes everything it's drawn on see-through. Only for use inside a CanvasGroup.
render_mode unshaded, blend_mul;

void fragment() {
	COLOR = vec4(0.0);
}
