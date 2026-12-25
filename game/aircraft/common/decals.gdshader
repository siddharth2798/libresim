shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, skip_vertex_transform;
stencil_mode read, compare_not_equal, 90; // not in an open doorway (CabinDoorModel.PORTAL_REF): the skin there is still in the model
// Signs a little off the skin (tools/blender/a320_hires/decals.py). sheet: R ink, G bare metal plate, B holes. COLOR = the ink;
// where it would not be read on the paint under the sign, it becomes white or near-black, so signs work on every livery.
// UV2 = the paint pixel under the sign, one for the whole sign; COLOR.a tells which paint sheet.
uniform sampler2D sheet : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paint : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D paint_engine : hint_default_white, filter_linear_mipmap, repeat_disable;

const float CONTRAST = 0.28; // least difference in brightness (0 dark .. 1 light, as the eye sees it)

varying flat vec3 ink;

float luma(vec3 srgb) {
	return dot(srgb, vec3(0.2126, 0.7152, 0.0722));
}

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	VERTEX = at.xyz * 0.9994; // towards the eye along the sight line: never fights with the skin, and does not move on screen
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A mean of about 30 cm of paint. The level is counted from the 1 x 1 end: the same area on the 4K and the 8K sheet.
	float lod = max(0.0, log2(float(textureSize(paint, 0).x)) - 7.0);
	vec3 under = COLOR.a > 0.5 ? textureLod(paint_engine, UV2, 3.0).rgb : textureLod(paint, UV2, lod).rgb;
	float back = luma(under);
	vec3 want = COLOR.rgb;
	ink = abs(back - luma(want)) >= CONTRAST ? want : (back < 0.5 ? vec3(0.93) : vec3(0.05));
}

void fragment() {
	vec3 s = texture(sheet, UV).rgb;
	float plate = s.g * (1.0 - s.r);
	vec3 col = mix(ink * ink, vec3(0.50, 0.51, 0.52), clamp(plate / max(max(s.r, s.g), 0.001), 0.0, 1.0));
	ALBEDO = mix(col, vec3(0.01), s.b);
	METALLIC = plate * 0.8 * (1.0 - s.b);
	ROUGHNESS = mix(0.42, 0.34, plate);
	ALPHA = max(s.r, s.g);
}
