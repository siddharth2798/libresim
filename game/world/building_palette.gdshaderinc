// Building palettes (docs/BUILDINGS-PLAN.md B4), included by building.gdshader after rb() and hash().
// Linear albedo. Chosen by building class (low 4 bits of the BLD4 wall height), look region (bits 4-5) and,
// for places of worship, the religion (bits 1-3 of the pid, building_class.pid_of).
// Twins: class order = tools/ref/building_classes.json "classes"; regions = tools/ref/building_styles.json "palettes";
// religions = tools/building_tags.py RELIGIONS.
const float CLS_UNCLASSIFIED = 0.0;
const float CLS_HOUSE = 1.0;
const float CLS_INFORMAL = 2.0;
const float CLS_APARTMENT = 3.0;
const float CLS_INDUSTRIAL = 6.0;
const float CLS_WAREHOUSE = 7.0;
const float CLS_WORSHIP = 9.0;
const float CLS_FARM = 10.0;
const float CLS_SHED = 11.0;
const float REGION_KONKAN = 1.0;
const float REGION_KERALA = 2.0;

vec3 wall_palette(float r) {  // Indian city facades: whitewash, cream, ochre, concrete, pastels, weathered brown
	if (r < 0.14) return vec3(0.60, 0.57, 0.50);
	if (r < 0.28) return vec3(0.58, 0.46, 0.27);
	if (r < 0.40) return vec3(0.54, 0.34, 0.10);
	if (r < 0.52) return vec3(0.32, 0.32, 0.30);
	if (r < 0.60) return vec3(0.44, 0.43, 0.41);
	if (r < 0.69) return vec3(0.24, 0.40, 0.56);
	if (r < 0.78) return vec3(0.28, 0.48, 0.28);
	if (r < 0.86) return vec3(0.58, 0.28, 0.30);
	if (r < 0.93) return vec3(0.26, 0.17, 0.11);
	return vec3(0.52, 0.22, 0.13);
}

vec3 informal_palette(float r) {  // chawls and slum clusters: repainted blue, green, pink, bare brick, cement, lime
	if (r < 0.22) return vec3(0.20, 0.36, 0.58);
	if (r < 0.38) return vec3(0.26, 0.46, 0.34);
	if (r < 0.48) return vec3(0.62, 0.36, 0.42);
	if (r < 0.70) return vec3(0.42, 0.20, 0.12);
	if (r < 0.85) return vec3(0.40, 0.40, 0.38);
	return vec3(0.56, 0.58, 0.55);
}

vec3 industrial_palette(float r) {  // grey and blue sheet cladding, off-white, pale green, concrete
	if (r < 0.32) return vec3(0.42, 0.44, 0.45);
	if (r < 0.56) return vec3(0.18, 0.30, 0.48);
	if (r < 0.74) return vec3(0.58, 0.58, 0.55);
	if (r < 0.86) return vec3(0.40, 0.48, 0.42);
	return vec3(0.36, 0.35, 0.33);
}

vec3 konkan_palette(float r) {  // laterite stone, whitewash, ochre, village pastels
	if (r < 0.30) return vec3(0.42, 0.17, 0.09);
	if (r < 0.55) return vec3(0.62, 0.60, 0.55);
	if (r < 0.70) return vec3(0.56, 0.40, 0.18);
	if (r < 0.80) return vec3(0.36, 0.48, 0.60);
	if (r < 0.90) return vec3(0.40, 0.54, 0.40);
	return vec3(0.62, 0.40, 0.42);
}

vec3 kerala_palette(float r) {  // cream, white, pale yellow, light green, sky blue, peach
	if (r < 0.30) return vec3(0.64, 0.58, 0.44);
	if (r < 0.55) return vec3(0.66, 0.65, 0.61);
	if (r < 0.68) return vec3(0.66, 0.56, 0.24);
	if (r < 0.80) return vec3(0.44, 0.58, 0.40);
	if (r < 0.90) return vec3(0.40, 0.54, 0.66);
	return vec3(0.66, 0.46, 0.34);
}

vec3 worship_palette(float rel, float r) {  // 2 hindu, 3 muslim, 4 christian, 5 sikh, 6 buddhist, 7 jain
	vec3 white = vec3(0.70, 0.68, 0.62);
	if (rel == 2.0) return r < 0.45 ? vec3(0.80, 0.38, 0.06) : r < 0.85 ? white : vec3(0.70, 0.60, 0.30);
	if (rel == 3.0) return r < 0.6 ? white : vec3(0.16, 0.46, 0.22);
	if (rel == 5.0) return r < 0.7 ? white : vec3(0.72, 0.52, 0.14);
	if (rel >= 4.0) return r < 0.6 ? white : vec3(0.66, 0.60, 0.46);
	return r < 0.5 ? white : wall_palette(r);
}

// Facade colour of a building: class first, then the region's local look, else the city palette.
vec3 wall_colour(float cls, float region, float rel, float id) {
	float r = rb(id, 1.0);
	if (cls == CLS_WORSHIP) return worship_palette(rel, r);
	if (cls == CLS_INFORMAL) return informal_palette(r);
	if (cls == CLS_INDUSTRIAL || cls == CLS_WAREHOUSE) return industrial_palette(r);
	if (region == REGION_KERALA) return kerala_palette(r);
	bool village = cls == CLS_HOUSE || cls == CLS_FARM || cls == CLS_SHED || cls == CLS_UNCLASSIFIED;
	if (region == REGION_KONKAN && village) return konkan_palette(r);
	return wall_palette(r);
}

vec3 sign_palette(float r) {
	if (r < 0.2) return vec3(0.65, 0.10, 0.08);
	if (r < 0.4) return vec3(0.10, 0.25, 0.60);
	if (r < 0.6) return vec3(0.75, 0.62, 0.10);
	if (r < 0.8) return vec3(0.12, 0.45, 0.20);
	return vec3(0.70, 0.70, 0.66);
}

vec3 roof_palette(float r, vec3 img) {  // flat roofs: imagery, bare concrete, white coating, brick, tarpaulin
	vec3 base = pow(img, vec3(0.8)) * 1.35;
	if (r < 0.30) return base;
	if (r < 0.55) return mix(base, vec3(0.45, 0.43, 0.40), 0.75);
	if (r < 0.70) return mix(base, vec3(0.70, 0.69, 0.64), 0.75);
	if (r < 0.82) return mix(base, vec3(0.50, 0.25, 0.17), 0.75);
	if (r < 0.92) return mix(base, vec3(0.16, 0.34, 0.52), 0.65);
	return mix(base, vec3(0.34, 0.42, 0.32), 0.65);
}

// Flat roof by class: informal housing under blue tarpaulin and grey or rusty sheet, sheds of industry in sheet metal.
vec3 flat_roof_colour(float cls, float r, vec3 img) {
	vec3 base = pow(img, vec3(0.8)) * 1.35;
	if (cls == CLS_INFORMAL) {
		if (r < 0.30) return mix(base, vec3(0.10, 0.26, 0.55), 0.8);
		if (r < 0.65) return mix(base, vec3(0.42, 0.43, 0.44), 0.7);
		if (r < 0.80) return mix(base, vec3(0.36, 0.22, 0.14), 0.7);
		return base;
	}
	if (cls == CLS_INDUSTRIAL || cls == CLS_WAREHOUSE) {
		if (r < 0.35) return mix(base, vec3(0.52, 0.54, 0.55), 0.7);
		if (r < 0.60) return mix(base, vec3(0.20, 0.32, 0.50), 0.7);
		if (r < 0.75) return mix(base, vec3(0.72, 0.72, 0.70), 0.7);
		return base;
	}
	return roof_palette(r, img);
}
