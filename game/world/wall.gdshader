shader_type spatial;
// Airport perimeter walls and fences (world/airport_walls.gd, wall_mesh.gd). UV = metres along, metres above the ground;
// UV2.x: 0 masonry (plaster, rubble stone or panels; piers, a coping, a stained foot), 1 the wire top of a wall (arms,
// strands, a barbed coil), 2 wire mesh on posts, 3 a railing (bars between pillars). Wire is cut out of an opaque surface, so it writes depth and needs no sorting: the share of a
// pixel that it covers is compared with a fixed screen pattern, solid up close and an even thin veil far away.
// Plain ALU, no textures, the same on every renderer. The uniforms are an airport's look (tools/ref/airport_wall_looks.json),
// set once.
render_mode cull_disabled, fog_disabled;

global uniform vec3 fog_color;
global uniform float haze_density;
#include "res://world/curvature.gdshaderinc"
#include "res://world/haze_sky.gdshaderinc"
global uniform float wetness;

uniform vec3 body = vec3(0.56, 0.52, 0.44);
uniform vec3 body2 = vec3(0.56, 0.52, 0.44);  // every second bay, where walls are painted in two colours in turn
uniform vec3 pier = vec3(0.60, 0.56, 0.48);
uniform vec3 coping = vec3(0.46, 0.43, 0.36);
uniform vec3 mortar = vec3(0.42, 0.42, 0.39);
uniform bool stone = false;
uniform float rows = 0.0;  // slabs above each other, 0 none
uniform float stain = 0.0;  // how much rain has streaked it, 0 to 1
uniform float bay = 3.0;  // m between piers and posts
uniform float head = 2.438;  // top of the masonry, m
uniform float coil_r = 0.19;  // radius of the barbed coil, m; 0 none
const vec3 STAIN = vec3(0.24, 0.21, 0.17);
const vec3 STEEL = vec3(0.34, 0.35, 0.35);
const float STONE_M = 0.4;  // size of a rubble stone
const float STREAK_M = 0.35;  // width of a rain streak
const float LOOP_M = 0.25;  // m between the loops of the coil
const float WIRE_M = 0.012;  // barbed tape

varying float v_dist;

void vertex() {
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += curve_local(MODEL_MATRIX, curve_drop((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

// Share of a pixel (fw periods wide) covered by lines that fill [0, w) of every period of x.
float line_cov(float x, float fw, float w) {
	float a = x - 0.5 * fw;
	float b = x + 0.5 * fw;
	return clamp((floor(b) * w + min(fract(b), w) - floor(a) * w - min(fract(a), w)) / fw, 0.0, 1.0);
}

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// Rubble masonry: the colour of the stones and their pale joints at p (in stones), fw stones per pixel.
vec3 rubble(vec2 p, float fw) {
	vec2 cell = floor(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float tint = 0.5;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 h = hash2(c);
			float d = length(c + 0.15 + 0.7 * h - p);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				tint = h.x;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float joint = 1.0 - smoothstep(0.06, 0.12 + fw, d2 - d1);
	return mix(body * (0.7 + 0.6 * tint), mortar, joint);
}

// Share of a pixel covered by the loops of a barbed coil: circles of radius coil_r, one every LOOP_M, resting on the wall.
float coil(vec2 p, float fw) {
	float mean = min(PI * WIRE_M / LOOP_M, 1.0) * step(abs(p.y - coil_r), coil_r);
	if (fw > 0.5 * LOOP_M) {
		return mean;
	}
	float cover = 0.0;
	float at = floor(p.x / LOOP_M);
	int reach = int(ceil(coil_r / LOOP_M)) + 1;
	for (int k = -reach; k <= reach; k++) {
		float d = abs(length(vec2(p.x - (at + float(k)) * LOOP_M, p.y - coil_r)) - coil_r);
		cover += clamp(0.5 + (0.5 * WIRE_M - d) / fw, 0.0, min(1.0, WIRE_M / fw));
	}
	return mix(min(cover, 1.0), mean, smoothstep(0.25, 0.5, fw / LOOP_M));
}

void fragment() {
	vec2 fw = max(fwidth(UV), vec2(1e-4));
	float at = UV.x / bay;
	float fb = fw.x / bay;
	vec3 col;
	if (UV2.x < 0.5) {
		float near = 1.0 - smoothstep(0.15, 0.35, fb);  // bays under a few pixels: their average
		float shade = mix(1.0, 0.9 + 0.2 * hash(floor(at)), near);
		vec3 panel = mix(body2, body, line_cov(at * 0.5, fb * 0.5, 0.5));
		col = panel * shade;
		if (stone) {
			float fs = max(fw.x, fw.y) / STONE_M;
			vec3 mean = mix(body, mortar, 0.25);
			col = fs < 0.7 ? mix(rubble(UV / STONE_M, fs), mean, smoothstep(0.3, 0.7, fs)) : mean;
		}
		if (rows > 0.5) {
			col *= 1.0 - 0.45 * line_cov(UV.y * rows / head, fw.y * rows / head, 0.02);
		}
		float sx = UV.x / STREAK_M;
		float streak = smoothstep(0.35, 0.9, mix(hash(floor(sx)), hash(floor(sx) + 1.0), smoothstep(0.0, 1.0, fract(sx))));
		streak = mix(streak, 0.27, smoothstep(0.2, 0.6, fw.x / STREAK_M));  // (0.27: its mean)
		col = mix(col, 0.4 * STAIN, stain * streak * clamp(0.3 + 0.7 * UV.y / head, 0.0, 1.0));
		float foot = 1.0 - smoothstep(0.0, 0.75, UV.y);
		col = mix(col, STAIN * min(1.0, 2.0 * body.g), 0.5 * foot * foot);
		col = mix(col, pier, line_cov(at, fb, 0.3 / bay));
		col = mix(col, coping, smoothstep(head - 0.12, head - 0.08, UV.y));
	} else {
		float cover;
		col = STEEL;
		if (UV2.x < 1.5) {
			cover = max(line_cov(at, fb, 0.06 / bay), line_cov((UV.y - head) / 0.3, fw.y / 0.3, 0.03));
			if (coil_r > 0.0) {
				cover = 1.0 - (1.0 - cover) * (1.0 - coil(vec2(UV.x, UV.y - head), max(fw.x, fw.y)));
			}
		} else if (UV2.x < 2.5) {
			float mesh = 1.0 - (1.0 - line_cov(UV.y / 0.11, fw.y / 0.11, 0.05)) * (1.0 - line_cov(UV.x / 0.11, fw.x / 0.11, 0.05));
			cover = 1.0 - (1.0 - line_cov(at, fb, 0.06 / bay)) * (1.0 - mesh);
		} else {
			float pillar = line_cov(at, fb, 0.35 / bay);
			float bars = 1.0 - (1.0 - line_cov(UV.x / 0.12, fw.x / 0.12, 0.2)) * (1.0 - line_cov(UV.y / 0.6, fw.y / 0.6, 0.08));
			cover = 1.0 - (1.0 - pillar) * (1.0 - bars);
			col = mix(0.25 * STEEL, pier, pillar / max(cover, 1e-3));
		}
		float pattern = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (cover <= pattern) {
			discard;
		}
	}
	col *= mix(1.0, 0.75, wetness);
	float haze = 1.0 - exp(-v_dist * haze_density);
	ALBEDO = col * (1.0 - haze);
	EMISSION = haze_color(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * haze;
	ROUGHNESS = mix(0.9, 0.6, wetness);
	SPECULAR = 0.3 * (1.0 - haze);
}
