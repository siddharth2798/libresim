// The cloud raymarch along one view ray (volumetric_clouds.gdshader, included just before fragment(): it uses that
// shader's density(), mean_at(), sun_od() and sun_energy()). docs/CLOUD-PLAN.md C2, adaptive stepping.
// Fixed (adaptive 0, the march before C2): `steps` equal steps from t0 to t1, each a full density sample.
// Adaptive (adaptive 1): cheap coverage-only probes at the fixed step through clear air; where one may hold cloud,
// three more probes find the edge (bisection) and the march switches to fine steps, about FINE_K of the distance
// (a pixel's footprint grows with it), back to probes after EMPTY_RUN clear fine samples. Full samples never exceed
// `steps` (the preset's budget); the last steps / RESERVE_DIV of them are a reserve that widens towards the fixed step
// (never beyond it: one point sample spread over kilometres drew a smeared band). When the budget runs out before t1,
// march() returns where it stopped and the shader carries on from there with the layer's mean-density veil, as it
// does beyond max_dist.
// Beyond 0.55 x max_dist (where cloud blends into the far veil) it marches fixed steps. The fine step also chooses
// the noise mip, so cloud close by shows its detail instead of the long step's blur.
// Its GDScript twin is CloudMarch (world/cloud_march.gd; tests/test_cloud_march.gd compares the numbers).

uniform float adaptive = 0.0;  // 1: adaptive stepping (graphics preset "cloud_adaptive")

const float FINE_K = 0.015;  // CloudMarch.FINE_K: fine step, share of the distance
const float FINE_MIN = 12.0;  // CloudMarch.FINE_MIN: m, the shortest fine step
const float FINE_DIV = 4.0;  // CloudMarch.FINE_DIV: a fine step is at least the fixed step / 4 (the budget holds a 1-2 km cloud)
const int EMPTY_RUN = 3;  // CloudMarch.EMPTY_RUN: clear fine samples before going back to probes
const float SKIP_MARGIN = 0.15;  // CloudMarch.SKIP_MARGIN: a probe keeps cloud this far below the density cut-off
const float FAR_SHARE = 0.55;  // CloudMarch.FAR_SHARE: share of max_dist where the far veil starts
const int RESERVE_DIV = 6;  // CloudMarch.RESERVE_DIV: the last steps / 6 (at least 2) full samples spread over the rest

// Cheap and conservative: could there be cloud at p? Only the coverage domes, at the probe step's mip, with every
// cell at the full slab height and a margin for the blur, the curl warp and the 3D erosion bias.
bool maybe_cloud(vec3 p, float step_m) {
	float h = (p.z - cloud_base) / cloud_thick;
	if (h < 0.0 || h > 1.0) return false;
	vec2 q = (p.xy - shear * h + wind_offset) / TILE_M;
	float cov = textureLod(noise_lo, q, max(log2(step_m / LO_TEXEL), 0.0)).r - (1.0 - coverage) * 0.82;
	return cov * 2.6 - h * h * 1.1 - (1.0 - smoothstep(0.0, 0.1, h)) * 0.4 > -0.3 - SKIP_MARGIN;
}

vec3 ray_at(vec3 ro, vec3 rd, float kc, float t) {
	vec3 p = ro + rd * t;
	p.z += kc * t * t;
	return p;
}

// One full sample at distance t standing for a segment dt; adds to light and acc = (transmittance, tw, ww).
float march_sample(vec3 p, float t, float dt, vec3 sun_enu, vec4 pk, int oct, float away, inout vec3 light, inout vec3 acc) {
	// far cloud blends into the layer's mean density, the veil that goes on beyond max_dist (no cut edge)
	float d = mix(density(p, dt), mean_at((p.z - cloud_base) / cloud_thick), smoothstep(FAR_SHARE * max_dist, max_dist, t));
	if (clear_r > 0.0) d *= smoothstep(0.5 * clear_r, clear_r, t);
	if (d > 0.01) {
		float h = (p.z - cloud_base) / cloud_thick;
		float od = sun_od(p, sun_enu, dt);
		float hl = 0.4 + 0.6 * h;
		float lit = exp(-od) * hl;  // the old sun share: the ambient keeps it, so only the sun term changes
		vec3 c = ambient * (1.0 - lit) + sun_color * (sun_energy(od, pk, oct, away) * hl);
		c *= 1.0 - base_dark * (1.0 - h) * (1.0 - h);
		float a = 1.0 - exp(-d * dt * 0.006);
		light += acc.x * a * c;
		acc.y += acc.x * a * t;
		acc.z += acc.x * a;
		acc.x *= 1.0 - a;
	}
	return d;
}

// Returns where sampling stopped: t1 when the ray was marched to its end (or turned opaque), less when the adaptive
// budget ran out first (the caller continues from there with the mean-density veil).
float march(vec3 ro, vec3 rd, float kc, float t0, float t1, float jit, vec3 sun_enu, vec4 pk, int oct, float away,
		inout vec3 light, inout vec3 acc) {
	if (t1 <= t0) return t1;
	float dt_c = (t1 - t0) / float(steps);
	float t = t0 + dt_c * jit;
	if (adaptive < 0.5) {
		for (int i = 0; i < steps; i++) {
			march_sample(ray_at(ro, rd, kc, t), t, dt_c, sun_enu, pk, oct, away, light, acc);
			if (acc.x < 0.03) break;
			t += dt_c;
		}
		return t1;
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
		if (steps - full <= max(steps / RESERVE_DIV, 2)) dt = max(dt, min((t1 - t) / float(max(steps - full, 1)), dt_c));
		float d = march_sample(ray_at(ro, rd, kc, t), t, dt, sun_enu, pk, oct, away, light, acc);
		full++;
		if (fine) {
			empty = d > 0.01 ? 0 : empty + 1;
			if (empty >= EMPTY_RUN) fine = false;
		}
		t += dt;
		floor_t = t;
	}
	return full >= steps && acc.x >= 0.03 ? min(t, t1) : t1;
}
