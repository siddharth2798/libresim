// Cumulonimbus towers above the deck (docs/CLOUD-PLAN.md C3): up to 4 storm cells (CloudTower.cells: the CloudStorm
// cells, nearest first) drawn as a column from the deck top (tower_z0) to tower_top that leans downwind (tower_lean at
// the top) and spreads into an anvil, eroded by the C1 3D noise. The GDScript twin is world/cloud_tower.gd (the
// physics adds the same density). A ray marches a tower only where it crosses a cell's bounding cylinder above the
// deck, with its own short march (tower_steps), so empty sky costs one bounding test per cell.
// Included after volumetric_clouds.gdshader's qroots(), sun_energy() and the density include.

uniform vec4 tower_cells[4];  // east, north (world m), cell radius m, strength 0..1
uniform int tower_n = 0;  // cells in use (0: no towers: Low, Medium, the fallback, or no storm)
uniform float tower_z0 = 4000.0;  // m AMSL: the deck top, where the towers leave the march slab
uniform float tower_top = 11000.0;  // m AMSL: CloudField.CB_TOP_M
uniform vec2 tower_lean = vec2(0.0);  // m (east, north): the top's offset downwind (CloudTower.lean)
uniform int tower_steps = 16;  // march steps across the towers on a ray

const float TOWER_CORE_K = 1.1;  // CloudTower.CORE_K
const float TOWER_ANVIL_K = 3.2;  // CloudTower.ANVIL_K
const float TOWER_ANVIL_M = 1600.0;  // CloudTower.ANVIL_M
const float TOWER_TOP_FADE_M = 300.0;  // CloudTower.TOP_FADE_M
const float TOWER_BULGE_M = 6000.0;  // CloudTower.BULGE_M
const float TOWER_BULGE_K = 0.7;  // CloudTower.BULGE_K
const float TOWER_TURRET_M = 2000.0;  // CloudTower.TURRET_M
const float TOWER_TURRET_K = 0.35;  // CloudTower.TURRET_K
const float TOWER_ERODE = 1.0;  // CloudTower.ERODE
const float TOWER_SHARP = 3.0;  // CloudTower.SHARP
const float TOWER_MAX_M = 60000.0;  // CloudTower.REACH_M: towers are marched this far (beyond the deck's max_dist)

float tower_radius(float r, float zn, float height_m) {
	float a = clamp(TOWER_ANVIL_M / max(height_m, 1.0), 0.05, 0.5);
	return r * (TOWER_CORE_K * (1.0 - 0.15 * zn) + (TOWER_ANVIL_K - TOWER_CORE_K) * smoothstep(1.0 - a, 1.0, zn));
}

// CloudTower.density for one cell; zn is the height share in the tower.
float tower_cell_density(vec3 p, vec4 cell, float step_m) {
	if (p.z <= tower_z0 || p.z >= tower_top) return 0.0;
	float zn = (p.z - tower_z0) / (tower_top - tower_z0);
	vec2 axis = cell.xy + tower_lean * zn * zn;
	float bulge = (textureLod(detail_3d, p / TOWER_BULGE_M, 0.0).r - 0.5) * TOWER_BULGE_K  // swells and pinches ...
		+ (textureLod(detail_3d, p / TOWER_TURRET_M, 0.0).r - 0.5) * TOWER_TURRET_K;  // ... with turrets (cauliflower)
	float inside = 1.0 - length(p.xy - axis) / (tower_radius(cell.z, zn, tower_top - tower_z0) * (1.0 + bulge));
	if (inside <= -0.2) return 0.0;
	float fade = 1.0 - smoothstep(tower_top - TOWER_TOP_FADE_M, tower_top, p.z);
	float detail = textureLod(detail_3d, p / DETAIL_M, clamp(log2(step_m / DETAIL_TEXEL) - 3.0, 0.0, 2.0)).r;
	float thin = 1.0 - 0.6 * smoothstep(0.75, 1.0, zn) * smoothstep(0.3, 1.0, 1.0 - inside);
	return clamp((inside * 1.2 + 0.3 - (1.0 - detail) * TOWER_ERODE) * TOWER_SHARP * cell.w, 0.0, 1.0) * fade * thin;
}

float tower_density(vec3 p, float step_m) {
	float d = 0.0;
	for (int i = 0; i < min(tower_n, 4); i++) {
		d = max(d, tower_cell_density(p, tower_cells[i], step_m));
	}
	return d;
}

// The stretch [ta, tb] of the ray inside the towers' height band and inside at least one bounding cylinder (the widest
// anvil plus the lean), clipped to [0, t_max]; ta > tb when it misses. Ignores curvature (towers are near enough).
vec2 tower_span(vec3 ro, vec3 rd, float t_max) {
	vec2 none = vec2(1e30, -1e30);
	if (tower_n <= 0) return none;
	float tz0 = 0.0, tz1 = t_max;
	if (abs(rd.z) > 1e-6) {
		float a = (tower_z0 - ro.z) / rd.z, b = (tower_top - ro.z) / rd.z;
		tz0 = max(min(a, b), 0.0);
		tz1 = min(max(a, b), t_max);
	} else if (ro.z < tower_z0 || ro.z > tower_top) {
		return none;
	}
	if (tz1 <= tz0) return none;
	vec2 span = none;
	float lean = length(tower_lean);
	vec2 d2 = rd.xy;
	float dd = max(dot(d2, d2), 1e-9);
	for (int i = 0; i < min(tower_n, 4); i++) {
		vec4 c = tower_cells[i];
		// centred halfway up the lean: the axis runs from c (base) to c + lean (top), so half the lean plus the anvil
		// the eroded edge reaches 0.2 beyond the radius, the bulges swell it by up to half their sum (CloudTower.SWELL)
		float rb = c.z * TOWER_ANVIL_K * 1.2 * (1.0 + 0.5 * (TOWER_BULGE_K + TOWER_TURRET_K)) + lean * 0.5;
		vec2 o = ro.xy - (c.xy + tower_lean * 0.5);
		float rb2 = rb * rb;
		float b = dot(o, d2) / dd, cc = (dot(o, o) - rb2) / dd;
		float disc = b * b - cc;
		if (disc < 0.0) continue;
		float s = sqrt(disc);
		float a0 = max(-b - s, tz0), a1 = min(-b + s, tz1);
		if (a1 > a0) span = vec2(min(span.x, a0), max(span.y, a1));
	}
	return span;
}

// March the towers over span (front to back into light / acc, like march()): lit with the same phase and
// multiple-scattering terms as the deck, self-shadowed by two samples up the sun ray, brighter towards the top.
void tower_march(vec3 ro, vec3 rd, vec2 span, float jit, vec3 sun_enu, vec4 pk, int oct, float away, inout vec3 light, inout vec3 acc) {
	if (span.y <= span.x) return;
	int n = max(tower_steps, 1);
	float dt = (span.y - span.x) / float(n);
	float t = span.x + dt * jit;
	for (int i = 0; i < n; i++) {
		vec3 p = ro + rd * t;
		float d = tower_density(p, dt);
		if (d > 0.01) {
			float od = (tower_density(p + sun_enu * 250.0, max(dt, 250.0)) + tower_density(p + sun_enu * 800.0, max(dt, 800.0))) * 0.5 * light_absorb * 2.0;
			float zn = clamp((p.z - tower_z0) / (tower_top - tower_z0), 0.0, 1.0);
			float hl = 0.55 + 0.45 * zn;
			vec3 c = ambient * (1.0 - exp(-od) * hl) + sun_color * (sun_energy(od, pk, oct, away) * hl) + bolt_light(p);
			float a = 1.0 - exp(-d * dt * 0.006);
			light += acc.x * a * c;
			acc.y += acc.x * a * t;
			acc.z += acc.x * a;
			acc.x *= 1.0 - a;
			if (acc.x < 0.03) break;
		}
		t += dt;
	}
}
