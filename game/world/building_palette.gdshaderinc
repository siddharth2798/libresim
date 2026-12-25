// Building palettes (docs/BUILDINGS-PLAN.md B4), included by building.gdshader after rb() and hash().
// Linear albedo. The regional colours come as uniforms from building_looks.json (world/building_looks.gd, one material
// per look); industry and places of worship keep one national palette here. Chosen by building class (low 4 bits of the
// wall height) and, for places of worship, the religion (bits 1-3 of the pid, building_class.pid_of).
// Twins: class order = tools/ref/building_classes.json "classes"; ROW_* and LOOK_COLOURS = world/building_looks.gd;
// religions = tools/building/tags.py RELIGIONS.
const float CLS_UNCLASSIFIED = 0.0;
const float CLS_HOUSE = 1.0;
const float CLS_INFORMAL = 2.0;
const float CLS_APARTMENT = 3.0;
const float CLS_INDUSTRIAL = 6.0;
const float CLS_WAREHOUSE = 7.0;
const float CLS_WORSHIP = 9.0;
const float CLS_FARM = 10.0;
const float CLS_SHED = 11.0;
const int LOOK_COLOURS = 5;
const int ROW_WALLS = 0;
const int ROW_INFORMAL_WALLS = 1;
const int ROW_FLAT = 2;
const int ROW_INFORMAL_FLAT = 3;
const int ROW_TILE = 4;
const int ROW_SHEET = 5;

uniform vec4 look_pal[30];  // rows x LOOK_COLOURS: rgb, a = cumulative share
uniform vec4 look_cap = vec4(0.0);  // parapet line colour, a = 1 when the look has one
uniform float look_window = 1.0;  // window width factor
uniform float look_stilts = 0.0;  // 1: some apartment blocks stand on columns

// a colour of a look's row for the per-building random number r (no branches on the region)
vec3 look_colour(int row, float r) {
	int o = row * LOOK_COLOURS;
	vec3 c = look_pal[o + 4].rgb;
	for (int k = 3; k >= 0; k--) {
		c = mix(c, look_pal[o + k].rgb, step(r, look_pal[o + k].a));
	}
	return c;
}

// wall height (m) and the per-building seed from the wall-height field and the pid
float wall_height(float raw) { return raw > 0.5 ? (raw - mod(raw, 64.0)) * 0.01 + 0.32 : 0.0; }  // 0 = old BLD1 tile
float building_id(float pid, float height) { return hash1(pid * 1.618 + height * 0.0731); }

vec3 industrial_palette(float r) {  // grey and blue sheet cladding, off-white, pale green, concrete
	if (r < 0.32) return vec3(0.42, 0.44, 0.45);
	if (r < 0.56) return vec3(0.18, 0.30, 0.48);
	if (r < 0.74) return vec3(0.58, 0.58, 0.55);
	if (r < 0.86) return vec3(0.40, 0.48, 0.42);
	return vec3(0.36, 0.35, 0.33);
}

vec3 worship_palette(float rel, float r) {  // 2 hindu, 3 muslim, 4 christian, 5 sikh, 6 buddhist, 7 jain
	vec3 white = vec3(0.70, 0.68, 0.62);
	if (rel == 2.0) return r < 0.45 ? vec3(0.80, 0.38, 0.06) : r < 0.85 ? white : vec3(0.70, 0.60, 0.30);
	if (rel == 3.0) return r < 0.6 ? white : vec3(0.16, 0.46, 0.22);
	if (rel == 5.0) return r < 0.7 ? white : vec3(0.72, 0.52, 0.14);
	if (rel >= 4.0) return r < 0.6 ? white : vec3(0.66, 0.60, 0.46);
	return r < 0.5 ? white : look_colour(ROW_WALLS, r);
}

// Facade colour of a building: class first, then the region's look.
vec3 wall_colour(float cls, float rel, float id) {
	float r = rb(id, 1.0);
	if (cls == CLS_WORSHIP) return worship_palette(rel, r);
	if (cls == CLS_INDUSTRIAL || cls == CLS_WAREHOUSE) return industrial_palette(r);
	return look_colour(cls == CLS_INFORMAL ? ROW_INFORMAL_WALLS : ROW_WALLS, r);
}

vec3 sign_palette(float r) {
	if (r < 0.2) return vec3(0.65, 0.10, 0.08);
	if (r < 0.4) return vec3(0.10, 0.25, 0.60);
	if (r < 0.6) return vec3(0.75, 0.62, 0.10);
	if (r < 0.8) return vec3(0.12, 0.45, 0.20);
	return vec3(0.70, 0.70, 0.66);
}

// Flat roof by class: industry in sheet metal, everything else in the region's look with a trace of the imagery.
vec3 flat_roof_colour(float cls, float r, vec3 img) {
	vec3 base = pow(img, vec3(0.8)) * 1.35;
	if (cls == CLS_INDUSTRIAL || cls == CLS_WAREHOUSE) {
		if (r < 0.35) return mix(base, vec3(0.52, 0.54, 0.55), 0.7);
		if (r < 0.60) return mix(base, vec3(0.20, 0.32, 0.50), 0.7);
		if (r < 0.75) return mix(base, vec3(0.72, 0.72, 0.70), 0.7);
		return base;
	}
	return mix(look_colour(cls == CLS_INFORMAL ? ROW_INFORMAL_FLAT : ROW_FLAT, r), base, 0.12);
}
