#ifndef TERRAIN_SNOW_INC
#define TERRAIN_SNOW_INC
// Lying snow for terrain.gdshader (world/snow_line.gd has the curve and twins the constants). `snow_line` is the height
// (m above sea level) of the seasonal snow line; project default 100000 = no snow. Around the line a band SNOW_FADE_M
// either side turns patchy with km- and 100 m-scale noise; north-facing slopes keep their snow lower down, steep rock
// sheds it. Water and pavement never get it (land; the pavement and roads are painted over it later).
// Costs nothing below the band (one compare); above it two fbm calls. Same on every renderer.
global uniform float snow_line;
const float SNOW_FADE_M = 300.0;
const vec3 SNOW_ALBEDO = vec3(0.80, 0.82, 0.86);
const float SNOW_NORTH_M = 180.0;  // a north face holds snow this much lower

// wn: ground normal, render frame (x east, y up, z south); alt: m above sea level; en: world east/north (pattern frame)
vec3 terrain_snow(vec3 col, inout float rough, vec3 wn, float alt, vec2 en, float land) {
	if (land <= 0.0 || alt < snow_line - 2.0 * SNOW_FADE_M - SNOW_NORTH_M) {
		return col;
	}
	float n = (fbm(en * 0.0007) - 0.5) * 1.6 + (fbm(en * 0.006) - 0.5) * 0.6;  // drifts and wind-scoured ridges
	float north = clamp(-wn.z, 0.0, 1.0);
	float k = smoothstep(snow_line - SNOW_FADE_M, snow_line + SNOW_FADE_M, alt + n * SNOW_FADE_M + north * SNOW_NORTH_M);
	k *= smoothstep(0.42, 0.78, wn.y) * land;  // cliffs steeper than about 50 degrees stay dark rock
	// keep a little of the imagery's own light and shade so a snowfield is not a flat white sheet
	vec3 s = SNOW_ALBEDO * (0.86 + 0.14 * clamp(dot(col, vec3(0.333)) * 2.5, 0.0, 1.0));
	rough = mix(rough, 0.62, k);
	return mix(col, s, k);
}
#endif
