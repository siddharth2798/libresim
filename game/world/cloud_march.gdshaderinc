// The cloud raymarch along one view ray (volumetric_clouds.gdshader, included just before fragment(): it uses that
// shader's density(), far_density(), sun_od() and sun_energy()). docs/CLOUD-PLAN.md C2, adaptive stepping.
// Fixed (adaptive 0, the march before C2): `steps` equal steps from t0 to t1, each a full density sample.
// Adaptive (adaptive 1): cheap coverage-only probes at the fixed step through clear air; where one may hold cloud,
// three more probes find the edge (bisection) and the march switches to fine steps, about FINE_K of the distance
// (a pixel's footprint grows with it), back to probes after EMPTY_RUN clear fine samples. Full samples never exceed
// `steps` (the preset's budget). From half the budget on, a step is never shorter than what the rest of the budget
// needs to reach t1, so every ray is marched to its end and no step grows past about twice the fixed one (the first
// half covers at least an eighth of the ray at the FINE_DIV floor). Two rejected endings: a reserve that jumped to
// kilometre-long steps smeared one point sample into a band, and handing an unfinished ray to the mean-density veil
// drew a hard seam between neighbouring pixels that did and did not run out.
// Beyond 0.55 x max_dist (where cloud blends into the far veil) it marches fixed steps. The fine step also chooses
// the noise mip, so cloud close by shows its detail instead of the long step's blur.
// Its GDScript twin is CloudMarch (world/cloud_march.gd; tests/test_cloud_march.gd compares the numbers).

uniform float adaptive = 0.0;  // 1: adaptive stepping (graphics preset "cloud_adaptive")
uniform vec4 bolt = vec4(0.0);  // lightning inside the cloud (C6): ENU position, flash 0..1 (CloudBolt, WeatherFx)
const float BOLT_R = 2500.0;  // CloudBolt.R_M: the glow's falloff inside the cloud
const float BOLT_GAIN = 6.0;  // brightness of cloud right at the strike, at full flash

// Light the strike puts on cloud at p (the deck's and the towers' samples add it).
vec3 bolt_light(vec3 p) {
	if (bolt.w <= 0.0) return vec3(0.0);
	return vec3(0.8, 0.85, 1.0) * (BOLT_GAIN * bolt.w * exp(-length(p - bolt.xyz) / BOLT_R));
}

const float FINE_K = 0.015;  // CloudMarch.FINE_K: fine step, share of the distance
const float FINE_MIN = 12.0;  // CloudMarch.FINE_MIN: m, the shortest fine step
const float FINE_DIV = 4.0;  // CloudMarch.FINE_DIV: a fine step is at least the fixed step / 4 (the budget holds a 1-2 km cloud)
const int EMPTY_RUN = 3;  // CloudMarch.EMPTY_RUN: clear fine samples before going back to probes
const float SKIP_MARGIN = 0.15;  // CloudMarch.SKIP_MARGIN: a probe keeps cloud this far below the density cut-off
const float FAR_SHARE = 0.55;  // CloudMarch.FAR_SHARE: share of max_dist where the far veil starts

// Cheap and conservative: could there be cloud at p? Only the coverage domes, at the probe step's mip, with every
// cell at the full slab height and a margin for the blur, the curl warp and the 3D erosion bias.
// (Taller slabs: every cell's top is at most the slab top, so h * h with h the share of the slab stays an upper bound.)
bool maybe_cloud(vec3 p, float step_m) {
	float hm = p.z - cloud_base;
	float h = hm / cloud_thick;
	if (h < 0.0 || h > 1.0) return false;
	vec2 q = (p.xy - shear * (hm / SLAB_REF_M) + wind_offset) / TILE_M;
	float cov = textureLod(noise_lo, q, max(log2(step_m / LO_TEXEL), 0.0)).r - (1.0 - coverage) * 0.82;
	float ramp = max(smoothstep(0.0, BASE_RAMP_M, hm), smoothstep(0.0, 0.1, h));  // the smaller base penalty of both paths
	return cov * 2.6 - h * h * 1.1 - (1.0 - ramp) * 0.4 > -0.3 - SKIP_MARGIN;
}

vec3 ray_at(vec3 ro, vec3 rd, float kc, float t) {
	vec3 p = ro + rd * t;
	p.z += kc * t * t;
	return p;
}

// One full sample at distance t standing for a segment dt; adds to light and acc = (transmittance, tw, ww).
float march_sample(vec3 p, float t, float dt, vec3 sun_enu, vec4 pk, int oct, float away, inout vec3 light, inout vec3 acc) {
	// far cloud blends into the far field that goes on beyond max_dist (C5, far_density: no cut edge)
	float cell_h;
	float far_w = smoothstep(FAR_SHARE * max_dist, max_dist, t);
	float h_slab = (p.z - cloud_base) / cloud_thick;
	float d = mix(density_h(p, dt, cell_h), far_density(p, dt), far_w);  // C5: into the far field, not a mean
	if (clear_r > 0.0) d *= smoothstep(0.5 * clear_r, clear_r, t);
	if (d > 0.01) {
		// height shading by the cell's own height (C2): dark base, bright top in every cell; the far veil, a mean over
		// the slab, by the slab share
		float h = mix(cell_h, clamp(h_slab, 0.0, 1.0), far_w);
		float od = sun_od(p, sun_enu, dt);
		float hl = 0.4 + 0.6 * h;
		float lit = exp(-od) * hl;  // the old sun share: the ambient keeps it, so only the sun term changes
		vec3 c = ambient * (1.0 - lit) + sun_color * (sun_energy(od, pk, oct, away) * hl);
		c *= 1.0 - base_dark * (1.0 - h) * (1.0 - h);
		c += bolt_light(p);  // lightning lights its own cloud from inside (C6)
		float a = 1.0 - exp(-d * dt * 0.006);
		light += acc.x * a * c;
		acc.y += acc.x * a * t;
		acc.z += acc.x * a;
		acc.x *= 1.0 - a;
	}
	return d;
}

void march(vec3 ro, vec3 rd, float kc, float t0, float t1, float jit, vec3 sun_enu, vec4 pk, int oct, float away,
		inout vec3 light, inout vec3 acc) {
	if (t1 <= t0) return;
	float dt_c = (t1 - t0) / float(steps);
	float t = t0 + dt_c * jit;
	if (adaptive < 0.5) {
		for (int i = 0; i < steps; i++) {
			march_sample(ray_at(ro, rd, kc, t), t, dt_c, sun_enu, pk, oct, away, light, acc);
			if (acc.x < 0.03) break;
			t += dt_c;
		}
		return;
	}
	float far_t = FAR_SHARE * max_dist;
	int full = 0;
	int empty = 0;
	bool fine = false;
	float floor_t = t0;  // the march never goes back behind what it has sampled
	for (int i = 0; i < 3 * steps + 8; i++) {
		if (t >= t1 || full >= steps || acc.x < 0.03) break;
		if (!fine && t < far_t) {
			if (!maybe_cloud(ray_at(ro, rd, kc, t), dt_c)) {
				t += dt_c;
				continue;
			}
			float a = max(t - dt_c, floor_t), b = t;  // cloud may start between the last clear probe and this one
			for (int k = 0; k < 3; k++) {
				float m = 0.5 * (a + b);
				if (maybe_cloud(ray_at(ro, rd, kc, m), dt_c)) b = m; else a = m;
			}
			t = a;
			fine = true;
			empty = 0;
			continue;
		}
		float dt = fine ? clamp(max(t * FINE_K, dt_c / FINE_DIV), FINE_MIN, dt_c) : dt_c;
		if (full * 2 >= steps) dt = max(dt, (t1 - t) / float(max(steps - full, 1)));  // the second half reaches t1
		float d = march_sample(ray_at(ro, rd, kc, t), t, dt, sun_enu, pk, oct, away, light, acc);
		full++;
		if (fine) {
			empty = d > 0.01 ? 0 : empty + 1;
			if (empty >= EMPTY_RUN) fine = false;
		}
		t += dt;
		floor_t = t;
	}
}
