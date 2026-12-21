// ICAO Annex 14 runway paint for runway_v2.gdshader, laid out by RunwayMarkings.uniforms(): threshold stripes,
// designator (RunwayGlyphs atlas), centreline dashes, edge stripes, aiming point and touchdown-zone bars; displaced
// thresholds (arrows, transverse stripe) and yellow pre-threshold chevrons from the eAIP offsets (thr_off).
// s = metres from the nearer paved end, x = metres right of the centreline for an aircraft landing over it (so the far
// end's designator is turned half round and both read from the approach); centreline and edges use the runway's own
// (across, along). Every feature is box-filtered over the pixel footprint (hx across, hs along), so a stripe narrower
// than a pixel fades to its average share instead of shimmering. Needs rw_box (runway_surface) and width_m.

uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform int thr_k = 6;            // threshold stripes per side
uniform float thr_pitch = 3.25;   // stripe + gap (m)
uniform vec4 des_a = vec4(2.0, 7.0, -1.0, 0.0);  // ends[0] designator: tens, units, letter (atlas index, -1 none)
uniform vec4 des_b = vec4(0.0, 9.0, -1.0, 0.0);  // ends[1]
uniform float cl_hw = 0.45;       // centreline half-width (m)
uniform float cl_start = 90.0;    // first centreline dash (m along from ends[0])
uniform int cl_count = 0;
uniform float edge_hw = 0.45;     // edge stripe half-width (m)
uniform vec4 aim = vec4(400.0, 60.0, 10.0, 11.25);  // aiming point: distance, length, bar width, inner half-spacing
uniform vec4 aim_b = vec4(-1.0);  // the same for ends[1] (its own landing distance); x < 0 = like aim
uniform int tdz_bits = 0;         // bit k-1: touchdown-zone pair at k x 150 m (ends[0]; also ends[1] unless tdz_bits_b is set)
uniform int tdz_bits_b = -1;      // the same for ends[1] when it differs (an ILS at one end only); -1 = like tdz_bits
uniform vec4 thr_off = vec4(0.0); // m from the paved ends: landing thresholds of ends[0] / ends[1] (x, y), runway extremities (z, w)

const float RW_STRIPE = 1.8;
const vec3 RW_YELLOW = vec3(0.8, 0.6, 0.1);  // pre-threshold chevrons (A14 7.3.3)
const float RW_GLYPH_W = 3.0, RW_GLYPH_H = 9.0, RW_GLYPH_GAP = 1.6;  // digit box and the space between two digits
const float RW_DES0 = 48.0, RW_LETTER_GAP = 6.0;
const float RW_ATLAS_N = 13.0, RW_CELL_W = 4.0, RW_CELL_H = 10.0, RW_MARGIN = 0.5;  // RunwayGlyphs

float rw_thr(int end_i) {  // landing threshold of end end_i, m from its paved end
	return end_i == 0 ? thr_off.x : thr_off.y;
}

float rw_rex(int end_i) {  // runway extremity of end end_i, m from its paved end
	return end_i == 0 ? thr_off.z : thr_off.w;
}

vec4 rw_aim(int end_i) {
	return (end_i == 1 && aim_b.x >= 0.0) ? aim_b : aim;
}

// integral over [0, u] of n pulses `on` metres long every `period` metres starting at 0
float rw_pulse_int(float u, float on, float period, float n) {
	u = clamp(u, 0.0, n * period);
	return floor(u / period) * on + min(mod(u, period), on);
}

// box-filtered pulse train at u (footprint +- h)
float rw_pulses(float u, float on, float period, float n, float h) {
	return (rw_pulse_int(u + h, on, period, n) - rw_pulse_int(u - h, on, period, n)) / (2.0 * h);
}

// coverage of glyph idx at glyph metres (gx right, gy away from the threshold); dgx / dgy: their screen derivatives
float rw_glyph(float idx, vec2 g, vec2 dgx, vec2 dgy) {
	if (idx < -0.5 || g.x < -RW_MARGIN || g.x > RW_GLYPH_W + RW_MARGIN || g.y < -RW_MARGIN || g.y > RW_GLYPH_H + RW_MARGIN) {
		return 0.0;
	}
	vec2 sc = vec2(1.0 / (RW_ATLAS_N * RW_CELL_W), -1.0 / RW_CELL_H);
	vec2 uv = vec2((idx * RW_CELL_W + g.x + RW_MARGIN) / (RW_ATLAS_N * RW_CELL_W), (RW_CELL_H - RW_MARGIN - g.y) / RW_CELL_H);
	return textureGrad(glyphs, uv, dgx * sc, dgy * sc).r;
}

// designator for the end with glyphs d: letter (if any) nearest the threshold, the number 6 m beyond it
float rw_designator(vec4 d, float s, float x, vec2 dgx, vec2 dgy) {
	float n0 = RW_DES0;
	float m = 0.0;
	if (d.z > -0.5) {
		m = rw_glyph(d.z, vec2(x + RW_GLYPH_W * 0.5, s - RW_DES0), dgx, dgy);
		n0 += RW_GLYPH_H + RW_LETTER_GAP;
	}
	float gy = s - n0;
	m = max(m, rw_glyph(d.x, vec2(x + RW_GLYPH_GAP * 0.5 + RW_GLYPH_W, gy), dgx, dgy));
	m = max(m, rw_glyph(d.y, vec2(x - RW_GLYPH_GAP * 0.5, gy), dgx, dgy));
	return m;
}

// Displaced threshold (A14 5.2.4.6, 5.2.4.8, fig 5-4), st = m past the threshold (< 0 before it), dsp = how far it is
// displaced: a 1.8 m transverse stripe across the runway at the threshold, an arrowhead in line with each threshold
// stripe just before it, and centreline arrows (10 m head, 20 m shaft, 20 m gaps) back over the displaced part.
float rw_displaced(float st, float x, float dsp, float half_w, float hx, float hs) {
	float ax = abs(x);
	float m = rw_box(st, 0.0, RW_STRIPE, hs) * rw_box(ax, 0.0, half_w - 1.5, hx);
	float gap = thr_pitch - RW_STRIPE;
	float j = clamp(floor((ax - gap) / thr_pitch), 0.0, float(thr_k) - 1.0);
	float lx = abs(ax - (gap + j * thr_pitch + RW_STRIPE * 0.5));
	float tip = (-1.5 - st) / 9.0;  // 0 at the tip (1.5 m before the stripe), 1 at the base 10.5 m before it
	if (tip > 0.0 && tip < 1.0) {
		m = max(m, 1.0 - smoothstep(-hx, hx, lx - tip * thr_pitch * 0.42));
	}
	float u = -st - 15.0;  // the arrows start 15 m before the threshold, clear of the arrowheads
	if (u > 0.0 && u < dsp - 20.0) {
		float q = mod(u, 50.0);
		float head = 1.0 - smoothstep(-hx, hx, ax - q * 0.15);
		m = max(m, q < 10.0 ? head : rw_box(q, 10.0, 30.0, hs) * rw_box(ax, 0.0, 0.45, hx));
	}
	return m;
}

// Yellow pre-threshold chevrons over pavement before a runway extremity more than 60 m in (A14 7.3.1-3, fig 7-3): 45 deg
// strokes about 0.9 m wide on a 30 m pitch, pointing toward the runway. 0..1; s, x as rw_paint.
float rw_chevrons(float s, float x, int end_i, float hx, float hs) {
	float rex = rw_rex(end_i);
	if (rex < 60.0 || s >= rex) {
		return 0.0;
	}
	float t = rex - s;
	float q = mod(t - abs(x) + 25.0, 30.0);
	return rw_box(q, 0.0, 1.3, hs + hx) * rw_box(abs(x), 0.0, width_m * 0.5 - 1.5, hx) * smoothstep(5.0, 10.0, t);
}

// Paint coverage 0..1. end_i: which paved end s and x are measured from (0 = ends[0]); threshold paint is laid out
// from that end's landing threshold (rw_thr), nothing white on the pavement before its runway extremity (rw_rex).
float rw_paint(float s, float x, float across, float along, int end_i, float hx, float hs, vec2 dgx, vec2 dgy) {
	float half_w = width_m * 0.5;
	float ax = abs(x);
	float st = s - rw_thr(end_i);
	float rex = rw_rex(end_i);
	vec4 am = rw_aim(end_i);
	// edge stripes, outer edge just inside the pavement edge, the whole runway
	float m = rw_box(abs(across), half_w - 0.15 - 2.0 * edge_hw, half_w - 0.15, hx) * rw_box(s, rex, 1e6, hs);
	// centreline: 30 m dashes, 20 m gaps between the designators
	m = max(m, rw_pulses(along - cl_start, 30.0, 50.0, float(cl_count), hs) * rw_box(across, -cl_hw, cl_hw, hx));
	if (st < 120.0 && st > 0.0) {
		// threshold stripes: thr_k per side, the innermost two a double gap apart, 6 m to 36 m in
		float gap = thr_pitch - RW_STRIPE;
		m = max(m, rw_box(st, 6.0, 36.0, hs) * rw_pulses(ax - gap, RW_STRIPE, thr_pitch, float(thr_k), hx));
		if (st > RW_DES0 - 2.0 && ax < 8.0) {
			m = max(m, rw_designator(end_i == 0 ? des_a : des_b, st, x, dgx, dgy));
		}
	}
	float dsp = rw_thr(end_i) - rex;
	if (dsp > 1.0 && st < RW_STRIPE + 1.0 && s > rex) {
		m = max(m, rw_displaced(st, x, dsp, half_w, hx, hs));
	}
	// aiming point
	m = max(m, rw_box(st, am.x, am.x + am.y, hs) * rw_box(ax, am.w, am.w + am.z, hx));
	// touchdown zone: pairs every 150 m, triple / double / single 22.5 x 1.8 m bars 1.5 m apart, inner sides in line
	// with the aiming point's
	float k = floor((st - 11.25) / 150.0 + 0.5);
	int tdz = (end_i == 1 && tdz_bits_b >= 0) ? tdz_bits_b : tdz_bits;
	if (k >= 1.0 && k <= 6.0 && ((tdz >> (int(k) - 1)) & 1) == 1) {
		float bars = k <= 2.0 ? 3.0 : (k <= 4.0 ? 2.0 : 1.0);
		m = max(m, rw_box(st, k * 150.0, k * 150.0 + 22.5, hs) * rw_pulses(ax - am.w, RW_STRIPE, 3.3, bars, hx));
	}
	return clamp(m, 0.0, 1.0);
}
