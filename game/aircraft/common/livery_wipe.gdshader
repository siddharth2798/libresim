shader_type canvas_item;
render_mode blend_disabled;
// Clears the footprint of a mesh to nothing (livery_art.gd): each pass of the art starts from an empty sheet there.

void fragment() {
	COLOR = vec4(0.0);
}
