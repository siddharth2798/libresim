#ifndef TERRAIN_SEASON_INC
#define TERRAIN_SEASON_INC
// A gentle seasonal ground colour for terrain.gdshader (world/terrain_season.gd has the same constants and the curve).
// season_shift: -1 monsoon green .. 0 the imagery's look (mid-February) .. +1 end of the dry season (straw). The ground
// colour moves a few percent towards its own tinted copy at the SAME luminance (hue only), on vegetated WorldCover land only (tree
// ground, shrub, grass, crop; or the land-class tree share where there is no WorldCover), never on water, built-up, bare
// ground or pavement. It reuses the class corners and weights the fragment already has: no extra texture reads.
global uniform float season_shift;  // TerrainSeason via WeatherFx; project default 0 = unchanged
const float SEASON_MIX_STRAW = 0.12;
const float SEASON_MIX_GREEN = 0.14;
const vec3 SEASON_STRAW = vec3(1.22, 1.0, 0.62);
const vec3 SEASON_GREEN = vec3(0.80, 1.12, 0.66);
const vec3 SEASON_LUMA = vec3(0.299, 0.587, 0.114);
// share of each WorldCover class (0..11) that shows the season: tree ground, shrub, grass, crop
const float SEASON_VEG[12] = float[12](0.0, 0.5, 0.9, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);

// lc_r: the land class sample (255 = water, 1..200 tree density); k: the class fade (distance, water, pavement)
vec3 terrain_season(vec3 col, ivec4 cc, vec4 cw, float lc_r, float k, bool have_wc) {
	float s = season_shift;
	if (s == 0.0 || k <= 0.0) {
		return col;
	}
	ivec4 c = min(cc, ivec4(11));
	float veg = have_wc ? dot(cw, vec4(SEASON_VEG[c.x], SEASON_VEG[c.y], SEASON_VEG[c.z], SEASON_VEG[c.w]))
		: clamp(lc_r * 1.275, 0.0, 1.0) * (1.0 - step(0.88, lc_r));
	float w = abs(s) * (s > 0.0 ? SEASON_MIX_STRAW : SEASON_MIX_GREEN) * veg * k;
	vec3 t = col * (s > 0.0 ? SEASON_STRAW : SEASON_GREEN);  // a tint, so lush ground stays lush and gets a little greener
	return mix(col, t * (dot(col, SEASON_LUMA) / max(dot(t, SEASON_LUMA), 1e-4)), w);  // back to the colour's own luminance
}
#endif
