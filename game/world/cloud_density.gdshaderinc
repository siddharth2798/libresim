// Cloud density at an ENU point: the cumulus layer's shape, shared by the raymarch (volumetric_clouds.gdshader) and
// the parity probe (tests/cloud_parity.gdshader). Its CPU twin is CloudField.density (world/cloud_field.gd); the C1
// numbers below are CloudShape's (world/cloud_shape.gd; tests/test_cloud_shape.gd compares them).
// shape_3d 0 (Low, Medium, the Compatibility fallback): the coverage map turned into domes, eroded by a 2D detail
// noise, as before C1. shape_3d 1 (High and up, docs/CLOUD-PLAN.md C1): the lookups swirl along a curl warp, each
// cell has its own top inside the slab, and a 3D noise erodes billowy edges that change with height. Both lean
// downwind with the wind shear (shear: metres per 900 m of height; free, so on every path).

uniform sampler2D noise_lo : filter_linear_mipmap, repeat_enable;  // coverage (seamless)
uniform sampler2D noise_hi : filter_linear_mipmap, repeat_enable;  // 2D detail (seamless), shape_3d 0
uniform sampler2D shape_tex : filter_linear_mipmap, repeat_enable;  // R, G curl warp, B per-cell top (CloudShape), shape_3d 1
uniform sampler3D detail_3d : filter_linear_mipmap, repeat_enable;  // 3D erosion noise (CloudShape), shape_3d 1
uniform float shape_3d = 0.0;
uniform float cloud_base = 1400.0;
uniform float cloud_thick = 900.0;  // m: the drawn slab (CloudField.slab_m: 900, or 2500 for cumulus on the 3D path)
uniform float coverage = 0.4;
uniform vec2 wind_offset = vec2(0.0);
uniform vec2 shear = vec2(0.0);  // m (east, north): how far downwind cloud 900 m up sits over its base (CloudShape.shear)

// Texel sizes in metres (256 px tiling over 9000 m, 2D detail at 6x, 3D detail 64 voxels over DETAIL_M): the noise is
// sampled at the mip that matches the march step, so detail finer than the step is averaged away instead of aliasing
// into salt-and-pepper speckle along the cloud edges (a point sample per step on 5 m texels).
const float LO_TEXEL = 35.0;
const float HI_TEXEL = 5.9;
const float TILE_M = 9000.0;
const float DETAIL_M = 1500.0;  // CloudShape.DETAIL_M
const float DETAIL_TEXEL = 23.4;  // DETAIL_M / CloudShape.DETAIL_N
const float CURL_M = 220.0;  // CloudShape.CURL_M
const float EROSION = 0.32;  // CloudShape.EROSION
const float EROSION_3D = 0.8;  // CloudShape.EROSION_3D
const float SHARP_3D = 4.0;  // CloudShape.SHARP_3D
// C2: the 3D shape is measured in metres from the base, so the 900 m slab keeps C1's shape and a 2.5 km slab
// (cumulus on High+, CloudField.slab_m) adds a few tall cells instead of stretching them all
const float SLAB_REF_M = 900.0;  // CloudShape.SLAB_REF_M: the shear lean and curl growth are per this height
const float TOP_MIN_M = 405.0;  // CloudShape.TOP_MIN_M: lowest per-cell top
const float TOP_POW_M = 1600.0;  // CloudShape.TOP_POW_M
const float BASE_RAMP_M = 90.0;  // CloudShape.BASE_RAMP_M
const float LIFE_S = 2400.0;  // CloudCycle.LIFE_S
uniform float life_t = 0.0;  // s: the storm clock (environment/storm_clock_s), CloudCycle.life_now().x
uniform float life_amp = 0.0;  // share a decaying cell's top sinks (CloudCycle.life_amp; 0 = no cycle)
const float CORE_W = 0.6;  // CloudShape.CORE_W
const float CORE_LO = 0.6;  // CloudShape.CORE_LO
const float CORE_HI = 0.9;  // CloudShape.CORE_HI

// Per-cell top (m above the base) for top field value b in a slab of slab_m, raw coverage core (CloudShape.top_m).
float cell_top(float b, float cov, float slab_m, float core) {
	float extra = max(slab_m - SLAB_REF_M, 0.0) / TOP_POW_M;
	float cw = CORE_W * min(extra, 1.0);
	float bt = clamp(b * (1.0 - cw) + cw * smoothstep(CORE_LO, CORE_HI, core), 0.0, 1.0);
	return slab_m - (slab_m - TOP_MIN_M) * (1.0 - pow(bt, 1.0 + extra)) * (1.0 - smoothstep(0.8, 1.0, cov));
}

// density() and, in cell_h, how far up its own cell p is (0 base .. 1 that cell's top; the slab share on the 2D
// path and in flat decks, whose top is the slab top): the march shades by it (C2 height shading), so every cell has a
// dark base and a bright top whatever the slab.
float density_h(vec3 p, float step_m, out float cell_h) {
	float hm = p.z - cloud_base;
	float h = hm / cloud_thick;
	cell_h = clamp(h, 0.0, 1.0);
	if (h < 0.0 || h > 1.0) return 0.0;
	vec2 en = p.xy - shear * (hm / SLAB_REF_M) + wind_offset;
	vec2 q = en / TILE_M;
	float lod = max(log2(step_m / LO_TEXEL), 0.0);
	if (shape_3d < 0.5) {
		float cov = textureLod(noise_lo, q, lod).r - (1.0 - coverage) * 0.82;
		float dome = cov * 2.6 - h * h * 1.1 - (1.0 - smoothstep(0.0, 0.1, h)) * 0.4;
		if (dome < -0.3) return 0.0;
		float detail = textureLod(noise_hi, q * 6.0 + vec2(h * 0.35, -h * 0.27), max(log2(step_m / HI_TEXEL) - 2.5, 0.0)).r;
		return clamp((dome - (1.0 - detail) * EROSION) * 2.2, 0.0, 1.0);
	}
	vec4 s = textureLod(shape_tex, q, lod);
	vec2 w = (s.rg * 2.0 - 1.0) * (CURL_M * (0.5 + 0.5 * min(hm / SLAB_REF_M, 1.0)));  // m: more swirl higher up
	float core = textureLod(noise_lo, q + w / TILE_M, lod).r;
	float cov = core - (1.0 - coverage) * 0.82;
	// C4: each cell's top rises and sinks with its life (phase s.a, CloudCycle.life) on the storm clock
	float life = 0.5 + 0.5 * sin(6.28318530718 * (life_t / LIFE_S + s.a));
	float hn = hm / (cell_top(s.b, coverage, cloud_thick, core) * (1.0 - life_amp * (1.0 - life)));
	cell_h = clamp(hn, 0.0, 1.0);
	float dome = cov * 2.6 - hn * hn * 1.1 - (1.0 - smoothstep(0.0, BASE_RAMP_M, hm)) * 0.4;
	if (dome < -0.3) return 0.0;
	vec3 u = vec3(en + w, p.z) / DETAIL_M;
	// sharper than the step on purpose (3 mips finer, at most mip 2 = ~90 m): the long steps of a 24..64-step march
	// would otherwise average the billows away; the 3D path runs only where the temporal history (G7) smooths the noise
	float detail = textureLod(detail_3d, u, clamp(log2(step_m / DETAIL_TEXEL) - 3.0, 0.0, 2.0)).r;
	return clamp((dome + (EROSION_3D - EROSION) * 0.5 - (1.0 - detail) * EROSION_3D) * SHARP_3D, 0.0, 1.0);
}

float density(vec3 p, float step_m) {
	float cell_h;
	return density_h(p, step_m, cell_h);
}

// C5 far field: the layer as seen from far away, from the coverage noise alone (no detail, no curl, no per-cell top),
// at a mip at least FAR_LOD and as coarse as the step: domes of the 900 m shape (most cells; drawn towers and tall
// cells near the camera are the march's), the 2D path's mean erosion. The march fades into it between
// FAR_SHARE and 1 x max_dist, and the shader integrates it beyond max_dist, so the horizon keeps the clouds' pattern
// instead of a flat veil. Cheap: one texture fetch.
const float FAR_LOD = 3.0;  // ~280 m texels at the least
float far_density(vec3 p, float step_m) {
	float hm = p.z - cloud_base;
	float h = hm / cloud_thick;
	if (h < 0.0 || h > 1.0) return 0.0;
	vec2 q = (p.xy - shear * (hm / SLAB_REF_M) + wind_offset) / TILE_M;
	float cov = textureLod(noise_lo, q, max(log2(step_m / LO_TEXEL), FAR_LOD)).r - (1.0 - coverage) * 0.82;
	float hs = hm / SLAB_REF_M;
	float dome = cov * 2.6 - hs * hs * 1.1 - (1.0 - smoothstep(0.0, BASE_RAMP_M, hm)) * 0.4;
	return clamp((dome - 0.5 * EROSION) * 2.2, 0.0, 1.0);
}
