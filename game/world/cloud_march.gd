class_name CloudMarch
extends RefCounted
## GDScript twin of the cloud raymarch's step schedule (world/cloud_march.gdshaderinc, docs/CLOUD-PLAN.md C2), for
## tests: the same probes, bisection, fine steps and budget along one ray, on any density profile. Rendering cannot
## be checked on the dummy renderer; this checks the schedule (budget kept, the end of the ray reached, fine steps
## inside cloud, no full samples in clear air). The numbers are the shader's (tests/test_cloud_march.gd compares them).

const FINE_K := 0.015  # fine step, share of the distance (a pixel's footprint grows with distance)
const FINE_MIN := 12.0  # m, the shortest fine step
const FINE_DIV := 4.0  # a fine step is at least the fixed step / 4, so the budget holds a 1-2 km cloud
const EMPTY_RUN := 3  # clear fine samples before going back to probes
const SKIP_MARGIN := 0.15  # a probe keeps cloud this far below the density cut-off (maybe_cloud)
const FAR_SHARE := 0.55  # share of max_dist where cloud blends into the far veil: fixed steps from there
const RESERVE_DIV := 6  # the last steps / 6 (at least 2) full samples are spread over what is left of the ray
const EXTINCTION := 0.006  # 1/m per unit density, as the shader's alpha


## March t0..t1 with `steps` (the preset's budget). maybe.call(t) -> bool is the cheap probe, dens.call(t, dt) -> float
## the full sample. Returns {full: full samples, probes: cheap probes, samples: [Vector2(t, dt)], trans: transmittance,
## t_end: t1, or where the adaptive budget ran out (the shader's mean-density veil covers the rest)}.
static func run(maybe: Callable, dens: Callable, t0: float, t1: float, steps: int, jit: float, max_dist: float, adaptive: bool) -> Dictionary:
	var out := {"full": 0, "probes": 0, "samples": [], "trans": 1.0, "t_end": t1}
	if t1 <= t0 or steps <= 0:
		return out
	var dt_c := (t1 - t0) / steps
	var t := t0 + dt_c * jit
	if not adaptive:
		for i in steps:
			_sample(out, dens, t, dt_c)
			if out.trans < 0.03:
				break
			t += dt_c
		return out
	var far_t := FAR_SHARE * max_dist
	var empty := 0
	var fine := false
	var floor_t := t0
	for i in 3 * steps + 8:
		if t >= t1 or out.full >= steps or out.trans < 0.03:
			break
		if not fine and t < far_t:
			out.probes += 1
			if not maybe.call(t):
				t += dt_c
				continue
			var a := maxf(t - dt_c, floor_t)
			var b := t
			for k in 3:
				var m := 0.5 * (a + b)
				out.probes += 1
				if maybe.call(m):
					b = m
				else:
					a = m
			t = a
			fine = true
			empty = 0
			continue
		var dt := clampf(maxf(t * FINE_K, dt_c / FINE_DIV), FINE_MIN, dt_c) if fine else dt_c
		if steps - out.full <= maxi(steps / RESERVE_DIV, 2):
			dt = maxf(dt, minf((t1 - t) / maxi(steps - out.full, 1), dt_c))  # the reserve widens, never past dt_c
		var d := _sample(out, dens, t, dt)
		if fine:
			empty = 0 if d > 0.01 else empty + 1
			if empty >= EMPTY_RUN:
				fine = false
		t += dt
		floor_t = t
	if out.full >= steps and out.trans >= 0.03:
		out.t_end = minf(t, t1)  # the budget ran out: the shader's veil carries on from here
	return out


static func _sample(out: Dictionary, dens: Callable, t: float, dt: float) -> float:
	var d: float = dens.call(t, dt)
	out.full += 1
	(out.samples as Array).append(Vector2(t, dt))
	if d > 0.01:
		out.trans *= exp(-d * dt * EXTINCTION)
	return d
