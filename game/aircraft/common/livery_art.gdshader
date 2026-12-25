shader_type canvas_item;
// One picture laid over one side of the aircraft (livery_art.gd). UV is the place in the side view (livery_view.gd): u 0 nose
// .. 1 tail, v 0 fin tip .. 1 belly. `area` is the rectangle the picture fills, `root` the line between fuselage and fin.
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);  // x, y, width, height
uniform vec4 crop = vec4(0.5, 0.5, 1.0, 1.0);  // centre and size of the shown part of the picture
uniform vec4 root = vec4(0.0, 0.0, 1.0, 0.0);
uniform int part = 0;  // LiveryView: 0 everything, 1 the side, 2 the fin
uniform bool turned = false;  // seen from the other side: the picture still reads the right way round

void fragment() {
	vec2 a = (UV - area.xy) / area.zw;
	bool fin = UV.x > root.x && UV.y < mix(root.y, root.w, (UV.x - root.x) / (root.z - root.x));
	bool inside = a.x >= 0.0 && a.x <= 1.0 && a.y >= 0.0 && a.y <= 1.0 && (part == 0 || fin == (part == 2));
	a.x = turned ? 1.0 - a.x : a.x;
	vec4 c = texture(TEXTURE, crop.xy + (a - 0.5) * crop.zw);
	COLOR = inside ? c : vec4(0.0);
}
