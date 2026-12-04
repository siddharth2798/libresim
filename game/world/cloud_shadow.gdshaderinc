// Cloud shadow at a ground, water or fog point: where the sun's ray to it crosses the cloud layer's coverage noise.
// One copy for terrain.gdshader, terrain_water.gdshaderinc and vfog_air.gdshader (they declare cloud_noise,
// cloud_shadow, cloud_sun and cloud_uv_off; CloudLayer._publish_shadow writes them).
// cloud_shadow = (base m, coverage, strength, drawn slab m). The shadow plane is base + SHADOW_LOW_M, as before C2.
// Where the drawn slab is deeper than 900 m (tall cumulus on High+, docs/CLOUD-PLAN.md C2) a second plane at
// base + SHADOW_TALL_M adds the shadow of the strong cores only (the cells that grow tall, CloudShape.top_m), so a
// tower throws a longer shadow, offset further along the sun; one more texture fetch, only then.

const float SHADOW_LOW_M = 360.0;  // m above the base: the plane of every cell (unchanged since before C2)
const float SHADOW_TALL_M = 1400.0;  // m above the base: the plane of the tall cells (their mass sits about here)
const float SHADOW_REF_M = 900.0;  // CloudShape.SLAB_REF_M: no tall plane at or below this slab
const float SHADOW_TALL_SPAN_M = 1600.0;  // CloudShape.TOP_POW_M: the tall plane fades in over this much extra slab
const float SHADOW_CORE_LO = 0.6;  // CloudShape.CORE_LO
const float SHADOW_CORE_HI = 0.9;  // CloudShape.CORE_HI

// Raw coverage noise where the sun's ray from (en, alt) crosses the plane base + plane_m; -1 when it does not.
float shadow_lo(vec2 en, float alt, float plane_m, float sun_y_min) {
	float t = (cloud_shadow.x + plane_m - alt) / max(cloud_sun.y, sun_y_min);
	if (t <= 0.0 || t >= 80000.0) return -1.0;
	vec2 q = (en + vec2(cloud_sun.x, -cloud_sun.z) * t) / 9000.0 + cloud_uv_off;
	return textureLod(cloud_noise, q, 0.0).r;
}

// 0..1 shadow (before the strength) at (en, alt); edge: the width of the soft edge in dome units.
float cloud_shade(vec2 en, float alt, float edge, float sun_y_min) {
	float lo = shadow_lo(en, alt, SHADOW_LOW_M, sun_y_min);
	float s = lo < 0.0 ? 0.0 : smoothstep(0.0, edge, (lo - (1.0 - cloud_shadow.y) * 0.82) * 2.6 - 0.2);
	float tall = clamp((cloud_shadow.w - SHADOW_REF_M) / SHADOW_TALL_SPAN_M, 0.0, 1.0);
	if (tall > 0.0) {
		float hi = shadow_lo(en, alt, SHADOW_TALL_M, sun_y_min);
		if (hi >= 0.0) {
			float s_hi = smoothstep(0.0, edge, (hi - (1.0 - cloud_shadow.y) * 0.82) * 2.6 - 0.2);
			s = max(s, s_hi * smoothstep(SHADOW_CORE_LO, SHADOW_CORE_HI, hi) * tall);
		}
	}
	return s;
}
