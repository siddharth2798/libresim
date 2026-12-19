extends RefCounted
## Probe helper of probe_a320_ils_steps.gd: the crew's rules of thumb as pure functions of the tick (`s`, built by the probe).

const RECOVER_TO_NM := 5.0  # the recovery's V/S meets the beam by here (stable by 1,000 ft, about 3 nm)
const FT_PER_NM := 318.0  # a 3 degree path


## Speedbrake by the height above the 3 degree path (full over 1,500 ft high, half over 500 ft) and to lose speed (more than
## 15 kt fast, full over 25 kt); in with flaps FULL and below 1,000 ft, as the A320 wants. `sb` = the lever now: each threshold
## has a margin on the way back (200 ft, 5 kt), so the lever does not go half, full and in several times a second.
static func speedbrake(s: Dictionary, sb: float, flaps: int) -> float:
	if flaps >= 5 or float(s.ra) < 1000.0:
		return 0.0
	var high: float = float(s.alt_ft) - float(s.path_ft)
	var fast: float = float(s.ias) - float(s.spd_tgt_kt)
	var m_full := 200.0 if sb >= 1.0 else 0.0
	var m_half := 200.0 if sb >= 0.5 else 0.0
	var want := 1.0 if high > 1500.0 - m_full else (0.5 if high > 500.0 - m_half else 0.0)
	if float(s.ra) > 1500.0 and fast > 15.0 - m_half / 40.0:
		want = maxf(want, 1.0 if fast > 25.0 - m_full / 40.0 else 0.5)
	return want


## The V/S that meets the 3 degree beam by RECOVER_TO_NM: the path's own sink at this ground speed plus the height above it over
## the time left; -1,000 to -3,000 ft/min, in 100s.
static func recover_vs(s: Dictionary) -> float:
	var nm_min: float = maxf(float(s.gs), 100.0) / 60.0
	var mins := maxf((float(s.dest_nm) - RECOVER_TO_NM) / nm_min, 0.5)
	var vs := -(FT_PER_NM * nm_min + maxf(float(s.alt_ft) - float(s.path_ft), 0.0) / mins)
	return roundf(clampf(vs, -3000.0, -1000.0) / 100.0) * 100.0


## The stabilised-approach gates at 1,000 ft: {text: passed}. Any false: go around.
static func stable_gates(s: Dictionary, gear: int, flaps: int, speedbrake_lever: float) -> Dictionary:
	return {
		"gear down and CONF 3 or FULL at 1,000 ft (gear %d, flaps %d)" % [gear, flaps]: gear == 1 and flaps >= 4,
		"on LOC and G/S at 1,000 ft, got %s" % s.fma: s.vert_fma == "G/S" and s.lat_fma == "LOC",
		"at the approach speed: %.0f kt for %.0f" % [s.ias, s.spd_tgt_kt]: absf(s.ias - s.spd_tgt_kt) < 10.0 and s.spd_tgt_kt < 150.0,
		"on the path: %.0f ft off the glide path, %.0f m off the centreline" % [s.dev_ft, s.cross]: absf(s.dev_ft) < 75.0 and absf(s.cross) < 30.0,
		"sink rate %.0f ft/min, speedbrake in" % s.vs: s.vs > -1100.0 and speedbrake_lever == 0.0}


## The field (the threshold height), ft MSL.
static func field_ft(s: Dictionary) -> float:
	return float(s.field_ft)


## The intercept (and go-around) altitude: the path's height at about 9.5 nm, rounded down to 500 ft, so the glide slope is met
## near 9 to 10 nm at every field (3,000 ft at Mumbai and Kochi, 5,000 ft at Pune, 1,940 ft up). Before: 3,000 ft everywhere,
## 1,000 ft above Pune, where the beam came 3.5 nm out and the crew went around.
static func intercept_ft(s: Dictionary) -> float:
	return floorf((field_ft(s) + 50.0 + 9.5 * FT_PER_NM) / 500.0) * 500.0  # 50 ft: the path crosses the threshold at 50 ft


## A high field (Pune, 1,940 ft) starts with the FCU at 10,000 ft MSL, below the aircraft, so the FMA says V/S and the ALT knob set
## to the present altitude does not capture: a game issue (the air start leaves the FCU altitude at its default), not the crew's.
static func high_field_vs(s: Dictionary) -> bool:
	return s.vert_fma == "V/S" and field_ft(s) > 1000.0
