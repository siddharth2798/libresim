shader_type spatial;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
render_mode blend_mul, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#else
// Mobile keeps its picture at half brightness: a multiplying layer would halve what is under it. Black by alpha has no scale.
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#endif
stencil_mode read, compare_not_equal, 90; // not over an open doorway (CabinDoorModel.PORTAL_REF)
// Next pass on the fuselage paint only (material_finish.gd): dirt and rivets. It multiplies what is already drawn, so stains
// are dark by day and never glow at night, and the livery under it stays the paint. Two independent strengths, chosen by the
// player (common/finish_detail.gd): wear (the baked map of tools/a320_surface_maps.py: R grime, G soot, B worn edges; plus soot
// behind the nozzles) and rivets (drawn here from the structural position, x aft, y right, z up, no texture).
// amount 0 (the menu preview, and a flight that has not started) draws nothing.
uniform mat4 aircraft_inv = mat4(1.0);
uniform vec3 cg = vec3(0.0);
uniform float amount = 0.0;
uniform float wear = 0.5;
uniform float rivets = 1.0;
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float nozzle_count = 0.0;
uniform vec3 nozzle0 = vec3(0.0);
uniform vec3 nozzle1 = vec3(0.0);
uniform vec3 nozzle2 = vec3(0.0);
uniform vec3 nozzle3 = vec3(0.0);
uniform vec3 dir0 = vec3(1.0, 0.0, 0.0);
uniform vec3 dir1 = vec3(1.0, 0.0, 0.0);
uniform vec3 dir2 = vec3(1.0, 0.0, 0.0);
uniform vec3 dir3 = vec3(1.0, 0.0, 0.0);

const float FRAME = 0.533; // m between fuselage frames
const float RIB = 0.72; // m between wing ribs
const float PITCH = 0.028; // m between rivets
const float HEAD = 0.0032; // m, radius of a flush rivet head

varying vec3 ap;
varying vec3 an;

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	ap = (aircraft_inv * world).xyz;
	an = mat3(aircraft_inv) * (mat3(MODEL_MATRIX) * NORMAL);
}

// Soft soot along the plume, structural metres.
float plume(vec3 p, vec3 nozzle, vec3 dir) {
	vec3 d = normalize(dir);
	float along = dot(p - nozzle, d);
	float t = clamp(along, 0.4, 7.0);
	float r = length(p - (nozzle + d * t));
	return exp(-r * r / (2.4 * 2.4)) * smoothstep(0.0, 1.2, along) * smoothstep(8.0, 3.5, along);
}

// A row of rivets: q.x = metres from the row, q.y = metres along it, px = size of a pixel in metres. Edges are one pixel soft
// at any distance; heads thinner than a pixel fade by their area instead of flickering.
float row(vec2 q, float px) {
	q.y = (fract(q.y / PITCH) - 0.5) * PITCH;
	float r = max(HEAD, px * 0.5);
	return (1.0 - smoothstep(r - px * 0.5, r + px * 0.5, length(q))) * min(1.0, HEAD * HEAD / (r * r) * 1.5);
}

float near(float v, float pitch) {
	return (fract(v / pitch + 0.5) - 0.5) * pitch;
}

float rivet_rows(vec3 st, vec3 n, float px) {
	float side = abs(st.y);
	if (side < 2.2 && st.x > -14.5 && st.x < 15.0) { // the fuselage: double rows at every other frame, one at the rest, and lap joints
		float arc = atan(st.y, st.z) * 1.98;
		float f = near(st.x, FRAME * 2.0);
		float a = max(row(vec2(abs(f) - 0.016, arc), px), row(vec2(near(st.x + FRAME, FRAME * 2.0), arc), px));
		return max(a, row(vec2(abs(near(arc, 1.31)) - 0.018, st.x), px));
	}
	if (side >= 2.2 && abs(n.z) > 0.6) { // wing: ribs, and spars parallel to the leading edge
		float sweep = st.x - side * 0.47;
		return max(row(vec2(near(side, RIB), st.x), px), row(vec2(near(sweep, 1.05), side), px));
	}
	return 0.0;
}

void fragment() {
	vec3 keep = vec3(1.0);
	vec3 st = vec3(ap.z + cg.x, ap.x + cg.y, ap.y + cg.z);
	float px = max(length(dFdx(ap)), length(dFdy(ap))); // outside every branch: derivatives need it
	vec3 w = texture(wear_map, UV).rgb;
	if (amount > 0.001) {
		float soot = w.g;
		if (wear > 0.0) {
			vec3 n = an / max(length(an), 0.001);
			float open = 0.35 * smoothstep(0.35, -0.2, n.y); // the free plume soils what faces it from above
			if (nozzle_count >= 1.0) soot = max(soot, open * plume(st, nozzle0, dir0));
			if (nozzle_count >= 2.0) soot = max(soot, open * plume(st, nozzle1, dir1));
			if (nozzle_count >= 3.0) soot = max(soot, open * plume(st, nozzle2, dir2));
			if (nozzle_count >= 4.0) soot = max(soot, open * plume(st, nozzle3, dir3));
			keep *= mix(vec3(1.0), vec3(0.50, 0.46, 0.41), clamp(w.r * wear, 0.0, 0.9));
			keep *= mix(vec3(1.0), vec3(0.30, 0.27, 0.24), clamp(soot * wear * 0.6, 0.0, 0.85));
			keep *= mix(vec3(1.0), vec3(0.62, 0.62, 0.63), clamp(w.b * wear * 0.8, 0.0, 0.9));
		}
		float far = smoothstep(0.012, 0.004, px); // gone from about 12 mm a pixel: 12 to 15 m away at 1080p
		if (rivets > 0.0 && far > 0.0) {
			keep *= 1.0 - 0.30 * rivets * far * rivet_rows(st, an, px);
		}
		keep = mix(vec3(1.0), keep, amount);
	}
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	ALBEDO = keep;
#else
	ALBEDO = vec3(0.0);
	ALPHA = 1.0 - dot(keep, vec3(0.2126, 0.7152, 0.0722));
#endif
}
