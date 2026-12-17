shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The faint disc a turning propeller leaves (aircraft/common/prop_disc.gd): lit like the blades (dark at night unless a
// lamp or the cabin light falls on it), thicker towards the hub where the blades sweep a smaller circle, with the painted
// tips as a lighter ring. UV 0..1 across the blade circle. alpha 0 draws nothing (stopped or windmilling slowly).
uniform float alpha = 0.0;
uniform vec3 blade_color : source_color = vec3(0.05);
uniform vec3 tip_color : source_color = vec3(0.05);
uniform float hub = 0.12;       // spinner radius / tip radius: the disc starts there
uniform float tip_from = 2.0;   // radius fraction where the tip paint starts (2 = none)
uniform float blades = 3.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < hub || alpha <= 0.0) {
		discard;
	}
	// share of the circle the blades cover at this radius (chord about 0.12 of the tip radius)
	float cover = clamp(blades * 0.12 / (6.2832 * max(r, 0.2)), 0.0, 1.0);
	float edge = (1.0 - smoothstep(0.95, 1.0, r)) * smoothstep(hub, hub + 0.05, r);
	float tip = smoothstep(tip_from - 0.015, tip_from + 0.015, r);
	ALBEDO = mix(blade_color, tip_color, tip);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	float a = alpha * edge * (0.3 + 0.7 * cover) * mix(1.0, 1.6, tip);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	a *= 0.6;  // lights a transparent surface less there: the same alpha read as a dark disc over the cowling at night
#endif
	ALPHA = a;
}
