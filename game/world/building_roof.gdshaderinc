// Pitched roofs and domes of OSM buildings (roof type 1; docs/BUILDINGS-PLAN.md B2, tools/building/roofs.py).
// The material comes from the band byte on roof vertices: kind = band / 40 (0 clay tile, 1 metal sheet,
// 2 cement sheet, 3 dome / spire finish); old BLD1 / BLD2 hip roofs carry band 0 and stay tiled.
// Sheet ribs run down the slope (across the slope's horizontal direction), faded by the pixel footprint like
// the tile courses. Tile and house sheet colours are the region's look.
// Needs building_common and building_palette. No renderer-specific code.

const float ROOF_KIND_STEP = 40.0;  // twin of tools/building/roofs.py KIND_STEP

vec3 industrial_sheet(float r) {  // works and warehouses, the same everywhere: galvanised, rusted, blue, green, red
	if (r < 0.35) return vec3(0.52, 0.54, 0.55);
	if (r < 0.55) return vec3(0.40, 0.24, 0.14);
	if (r < 0.72) return vec3(0.18, 0.32, 0.50);
	if (r < 0.86) return vec3(0.22, 0.38, 0.27);
	return vec3(0.50, 0.17, 0.13);
}

vec3 dome_palette(float r) {  // whitewash, saffron, green, gilded
	if (r < 0.45) return vec3(0.80, 0.78, 0.72);
	if (r < 0.70) return vec3(0.82, 0.48, 0.14);
	if (r < 0.88) return vec3(0.20, 0.44, 0.26);
	return vec3(0.72, 0.58, 0.24);
}

// ribs: 0.5 +- 0.5 corrugation across the slope with pitch p (m), flat once a rib is under ~2 pixels
float roof_ribs(vec3 w, vec3 n, float p) {
	vec2 d = n.xz;
	float l = length(d);
	vec2 across = l > 0.05 ? vec2(-d.y, d.x) / l : vec2(1.0, 0.0);
	float u = dot(w.xz, across) / p;
	float fu = fwidth(u);
	float rib = 0.5 + 0.5 * sin(u * 6.2831853);
	return mix(rib, 0.5, smoothstep(0.25, 0.5, fu));
}

vec3 pitched_roof(float band, float cls, float id, vec3 img, vec3 w, vec3 n) {
	float kind = floor(band / ROOF_KIND_STEP + 0.5);
	vec3 col;
	if (kind < 0.5) {  // clay tile courses
		col = mix(look_colour(ROW_TILE, rb(id, 12.0)), img * 1.2, 0.12);
		float course = w.y / 0.17;
		float fc = fwidth(course);
		float lines = smoothstep(0.0, 0.25, fract(course));
		col *= mix(0.88, 0.8 + 0.2 * lines, 1.0 - smoothstep(0.3, 0.7, fc));
		col *= 0.88 + 0.24 * vnoise(w.xz * 0.9 + w.y * 1.3);
	} else if (kind < 1.5) {  // corrugated metal: fine ribs, rust and patch streaks
		bool works = cls == CLS_INDUSTRIAL || cls == CLS_WAREHOUSE;
		col = works ? industrial_sheet(rb(id, 15.0)) : look_colour(ROW_SHEET, rb(id, 15.0));
		col *= 0.86 + 0.14 * roof_ribs(w, n, 0.15);
		float rust = smoothstep(0.55, 0.9, vnoise(w.xz * 0.7 + id * 31.0));
		col = mix(col, vec3(0.36, 0.20, 0.12), rust * 0.5);
	} else if (kind < 2.5) {  // cement (asbestos) sheet: wide ribs, grey, dark weathering
		col = vec3(0.60, 0.60, 0.56) * (0.9 + 0.15 * rb(id, 16.0));
		col *= 0.88 + 0.12 * roof_ribs(w, n, 0.30);
		col *= 1.0 - 0.35 * smoothstep(0.45, 0.85, vnoise(w.xz * 0.5 + id * 17.0));
	} else {  // dome / spire finish
		col = dome_palette(rb(id, 17.0)) * (0.92 + 0.12 * vnoise(w.xz * 1.5));
	}
	return col;
}
