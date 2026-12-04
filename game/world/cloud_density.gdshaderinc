// Cloud density at an ENU point: the cumulus layer's shape, shared by the raymarch (volumetric_clouds.gdshader) and
// the parity probe (tests/cloud_parity.gdshader). Its CPU twin is CloudField.density (world/cloud_field.gd); the C1
// numbers below are CloudShape's (world/cloud_shape.gd; tests/test_cloud_shape.gd compares them).
// shape_3d 0 (Low, Medium, the Compatibility fallback): the coverage map turned into domes, eroded by a 2D detail
// noise, as before C1. shape_3d 1 (High and up, docs/CLOUD-PLAN.md C1): the lookups swirl along a curl warp, each
// cell has its own top inside the slab, and a 3D noise erodes billowy edges that change with height. Both lean
// downwind with the wind shear (shear: metres at the layer top; free, so on every path).

uniform sampler2D noise_lo : filter_linear_mipmap, repeat_enable;  // coverage (seamless)
uniform sampler2D noise_hi : filter_linear_mipmap, repeat_enable;  // 2D detail (seamless), shape_3d 0
uniform sampler2D shape_tex : filter_linear_mipmap, repeat_enable;  // R, G curl warp, B per-cell top (CloudShape), shape_3d 1
uniform sampler3D detail_3d : filter_linear_mipmap, repeat_enable;  // 3D erosion noise (CloudShape), shape_3d 1
uniform float shape_3d = 0.0;
uniform float cloud_base = 1400.0;
uniform float cloud_thick = 900.0;
uniform float coverage = 0.4;
uniform vec2 wind_offset = vec2(0.0);
uniform vec2 shear = vec2(0.0);  // m (east, north): how far downwind the layer top sits over its base (CloudShape.shear)

// Texel sizes in metres (256 px tiling over 9000 m, 2D detail at 6x, 3D detail 64 voxels over DETAIL_M): the noise is
// sampled at the mip that matches the march step, so detail finer than the step is averaged away instead of aliasing
// into salt-and-pepper speckle along the cloud edges (a point sample per step on 5 m texels).
const float LO_TEXEL = 35.0;
const float HI_TEXEL = 5.9;
const float TILE_M = 9000.0;
const float DETAIL_M = 1500.0;  // CloudShape.DETAIL_M
const float DETAIL_TEXEL = 23.4;  // DETAIL_M / CloudShape.DETAIL_N
const float CURL_M = 220.0;  // CloudShape.CURL_M
const float TOP_MIN = 0.45;  // CloudShape.TOP_MIN
const float EROSION = 0.32;  // CloudShape.EROSION
const float EROSION_3D = 0.8;  // CloudShape.EROSION_3D
const float SHARP_3D = 4.0;  // CloudShape.SHARP_3D

float density(vec3 p, float step_m) {
	float h = (p.z - cloud_base) / cloud_thick;
	if (h < 0.0 || h > 1.0) return 0.0;
	vec2 en = p.xy - shear * h + wind_offset;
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
	vec2 w = (s.rg * 2.0 - 1.0) * (CURL_M * (0.5 + 0.5 * h));  // m: more swirl towards the top
	float cov = textureLod(noise_lo, q + w / TILE_M, lod).r - (1.0 - coverage) * 0.82;
	float top = 1.0 - (1.0 - TOP_MIN) * (1.0 - s.b) * (1.0 - smoothstep(0.8, 1.0, coverage));
	float hn = h / top;
	float dome = cov * 2.6 - hn * hn * 1.1 - (1.0 - smoothstep(0.0, 0.1, h)) * 0.4;
	if (dome < -0.3) return 0.0;
	vec3 u = vec3(en + w, p.z) / DETAIL_M;
	// sharper than the step on purpose (3 mips finer, at most mip 2 = ~90 m): the long steps of a 24..64-step march
	// would otherwise average the billows away; the 3D path runs only where the temporal history (G7) smooths the noise
	float detail = textureLod(detail_3d, u, clamp(log2(step_m / DETAIL_TEXEL) - 3.0, 0.0, 2.0)).r;
	return clamp((dome + (EROSION_3D - EROSION) * 0.5 - (1.0 - detail) * EROSION_3D) * SHARP_3D, 0.0, 1.0);
}
