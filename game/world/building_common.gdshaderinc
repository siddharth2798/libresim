// Hashes and noise shared by building.gdshader and building_shapes.gdshader, so a verandah or upper room gets the very
// colours of its house (building_id in building_palette.gdshaderinc).
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash1(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float rb(float id, float k) { return hash1(id * 127.1 + k * 17.31); }  // per-building random number k
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
