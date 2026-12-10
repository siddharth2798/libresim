class_name AeroExtra
extends RefCounted
## Terms the JSBSim-derived tables leave out, from aircraft/<id>/aero_extra.json (hand-written; tools/06 does not touch it).
## An aircraft without the file, or without a section, flies on its tables alone, bit for bit.
##
## "post_stall": the tables stop a little past the stall (the C172's lift at 0.36 rad) and clamp beyond, so a spin used to
##   fly on frozen stall values. Past each match point the wing-body lift and drag follow Viterna & Corrigan (1982), the usual
##   extrapolation to 90 deg from the stall point and the aspect ratio:
##     CDmax = 1.11 + 0.018 AR;  CL = CDmax/2 sin 2a + A2 cos^2 a / sin a;  CD = CDmax sin^2 a + B2 cos a
##   with A2, B2 chosen so CL, CD equal the table's at the match point (no step). The change is added to the clamped table
##   total, so ground effect, flaps and the control terms stay. Beyond 90 deg (a tail slide, or parked tail into wind) the
##   flow is reversed: at the mirror angle m = 180 deg - |a| the flat-plate lift CDmax/2 sin 2m of the other sign x 0.7
##   (no A2 term: its cos^2 / sin grows without bound as m -> 0) and CD = CDmax sin^2 m + cd_reverse cos m, so lift and
##   drag are continuous at +-90 and +-180 deg. The strip terms below fade out between 73 and 90 deg.
##   Asymmetric stall (two-panel strip, a small piece of blade-element thinking): a roll rate p raises the local alpha of the
##   down-going half-wing and lowers the other's, alpha -/+ p y / V at the half-span station y = span_station b / 2. Each
##   half takes its lift from cl_curve [[alpha, CL attached, CL stalled], ...] (the tables' wing-body lift and its stall
##   hysteresis column, Aero.stall_hyst; Viterna beyond). The table's Clp already holds the attached-flow damping, so only
##   the departure from it is added: CL against a linear extension past kink_alpha at ref_slope (the attached lift slope). Below kink_alpha on
##   both halves that is exactly 0 (the normal envelope is unchanged); past it the down-going wing loses lift, damping turns
##   into autorotation, and the spin can develop and keep going. Check: the linear part, -2 CLa (y / b)^2 = -0.088 x 5.3,
##   is the C172's Clp -0.48 for span_station 0.42.
##   d_clr, d_cnr [[alpha rad, delta], ...] (per r b / 2V): the table's roll due to yaw rate assumes the faster outer wing
##   still lifts; past the stall it is stalled too, so d_clr takes that term away. At high alpha the fuselage's side area
##   adds yaw damping (d_cnr): what lets opposite rudder stop a spin.
##   d_cm [[alpha rad, delta], ...]: added to the pitching moment coefficient: the tables' Cm is linear in alpha, which
##   past the stall gives nose-down moments no real aircraft has at 60-90 deg, and unbounded ones (+-5.6) at 180 deg. The
##   rows span -180..180 deg so the sum is bounded, small at 180 deg and continuous through it. d_cm_flap (optional, same
##   form) is added x flap deg / flap_ref_deg: the flapped wing's stalled wake and downwash on the tail (the c208).
##   Both are 0 until past the stall (d_cm from its first row, the strip from kink_alpha), so cruise, climb and the approach
##   are unchanged; the stall itself changes a little (the C172's d_cm starts at 15 deg).
## "slipstream": the propeller's spiral slipstream hits one side of the fin (a clockwise propeller seen from behind: the
##   left side, nose left), so a single at full power and low speed needs right rudder. Momentum theory on the disc:
##     mdot = rho A (u + vi);  swirl speed vt = eff Q / (mdot r_eff), r_eff = 0.7 R;  angle e = atan(vt / (u + 2 vi))
##     yaw N = -sense 0.5 rho (u + 2 vi)^2 S_fin a_fin e immersion l_fin
##   (eff: the share of the shaft torque left as swirl at the tail; immersion: the share of the fin inside the slipstream).

const FT := 0.3048

var post_stall := {}
var slipstream := {}
var _hi := {}  # Viterna constants at the positive match point: {a, cl, cd, a2, b2, cdmax}
var _lo := {}  # ... at the negative one


## The aircraft's extra terms, or null when it has no aero_extra.json.
static func for_def(def: AircraftDef) -> AeroExtra:
	if def == null or not def.has_file("aero_extra"):
		return null
	return AeroExtra.new(def.json("aero_extra"), def.config().get("metrics", {}))


func _init(d: Dictionary, metrics: Dictionary) -> void:
	post_stall = d.get("post_stall", {})
	slipstream = d.get("slipstream", {})
	var area := float(metrics.get("wing_area_m2", 0.0))
	var ar := pow(float(metrics.get("wingspan_m", 0.0)), 2.0) / area if area > 0.0 else 7.0
	if post_stall.has("match_hi"):
		_hi = viterna(post_stall.match_hi, ar)
	if post_stall.has("match_lo"):
		_lo = viterna(post_stall.match_lo, ar)


## Viterna-Corrigan constants for a match point {alpha_rad, cl, cd} and aspect ratio `ar`.
static func viterna(m: Dictionary, ar: float) -> Dictionary:
	var a := float(m.alpha_rad)
	var cdmax := 1.11 + 0.018 * ar
	var s := sin(a)
	var c := cos(a)
	return {"a": a, "cl": float(m.cl), "cd": float(m.cd), "cdmax": cdmax,
		"a2": (float(m.cl) - cdmax * s * c) * s / (c * c), "b2": (float(m.cd) - cdmax * s * s) / c}


## [CL, CD] of the Viterna fit `v` at alpha (rad, the match side, |alpha| <= 90 deg).
static func viterna_at(v: Dictionary, alpha: float) -> Vector2:
	var s := sin(alpha)
	if absf(s) < 1e-4:
		s = 1e-4 * signf(alpha if alpha != 0.0 else 1.0)
	var c := cos(alpha)
	return Vector2(0.5 * v.cdmax * sin(2.0 * alpha) + v.a2 * c * c / s, v.cdmax * s * s + v.b2 * c)


## [delta CL, delta CD] to add to the clamped tables at alpha (0 inside the tables' range).
func coeff_delta(alpha: float) -> Vector2:
	var v: Dictionary = _hi if alpha > 0.0 else _lo
	if v.is_empty() or (alpha > 0.0 and alpha <= v.a) or (alpha <= 0.0 and alpha >= v.a):
		return Vector2.ZERO
	if absf(alpha) <= PI * 0.5:
		var cc := viterna_at(v, alpha)
		return Vector2(cc.x - float(v.cl), cc.y - float(v.cd))
	var m := PI - absf(alpha)  # reversed flow: the mirror angle, flat-plate lift of the other sign (see the header)
	var cl := -0.7 * signf(alpha) * 0.5 * float(v.cdmax) * sin(2.0 * m)
	var cd := float(v.cdmax) * sin(m) * sin(m) + float(post_stall.get("cd_reverse", 0.08)) * cos(m)
	return Vector2(cl - float(v.cl), cd - float(v.cd))


## Applies post-stall to Aero's imperial sums {LIFT, DRAG, ROLL, PITCH, ...} (lbf, lbf ft) in place.
## ctx: Aero's JSBSim context (qbar, areas, rates); kclge: ground-effect lift factor the table used.
func apply_post_stall(sums: Dictionary, alpha: float, ctx: Dictionary) -> void:
	if post_stall.is_empty():
		return
	var q_s: float = ctx["aero/qbar-psf"] * ctx["metrics/Sw-sqft"]
	var d := coeff_delta(alpha)
	if d != Vector2.ZERO:
		sums.LIFT += q_s * d.x * float(ctx.get("aero/function/kCLge", 1.0))
		# forward flow: never less drag than the clamped table; reversed: the table's clamp means nothing there
		sums.DRAG = maxf(sums.DRAG + q_s * d.y, sums.DRAG) if absf(alpha) <= PI * 0.5 else sums.DRAG + q_s * d.y
	var fade := clampf((PI * 0.5 - absf(alpha)) / 0.3, 0.0, 1.0)  # the two-panel strip is a forward-flow model
	if fade > 0.0:
		var strip := strip_moments(alpha, float(ctx["aero/bi2vel"]) * float(ctx["velocities/p-aero-rad_sec"]),
			float(ctx.get("aero/stall-hyst-norm", 0.0)))
		sums.ROLL += strip.x * fade * q_s * ctx["metrics/bw-ft"]
		sums.YAW += strip.y * fade * q_s * ctx["metrics/bw-ft"]
	var r_hat: float = float(ctx["aero/bi2vel"]) * float(ctx["velocities/r-aero-rad_sec"])
	sums.ROLL += table(post_stall.get("d_clr", []), alpha) * r_hat * q_s * ctx["metrics/bw-ft"]
	sums.YAW += table(post_stall.get("d_cnr", []), alpha) * r_hat * q_s * ctx["metrics/bw-ft"]
	var dcm := table(post_stall.get("d_cm", []), alpha)
	if post_stall.has("d_cm_flap"):  # more nose-down past the stall with flaps out, x flap deg / flap_ref_deg
		dcm += table(post_stall.d_cm_flap, alpha) * float(ctx.get("fcs/flap-pos-deg", 0.0)) / float(post_stall.get("flap_ref_deg", 30.0))
	if dcm != 0.0:
		sums.PITCH += q_s * ctx["metrics/cbarw-ft"] * dcm


## (roll, yaw) moment coefficients (per q S b; + right wing down, + nose right) of the asymmetric stall at alpha,
## p_hat = p b / 2V, hysteresis 0..1. Roll: the lift departure below. Yaw: the stalled down-going half-wing's extra drag
## pulls it back (Viterna drag above kink_alpha against the drag at kink_alpha), the main yaw driver of a developed spin.
func strip_moments(alpha: float, p_hat: float, hyst: float) -> Vector2:
	if post_stall.get("cl_curve", []).is_empty() or p_hat == 0.0:
		return Vector2.ZERO
	var eta := float(post_stall.get("span_station", 0.42))
	var kink := float(post_stall.get("kink_alpha", 0.26))
	var d := eta * p_hat
	var yaw := 0.25 * eta * (stall_drag(alpha + d, kink) - stall_drag(alpha - d, kink))  # right minus left: + nose right
	return Vector2(strip_roll(alpha, p_hat, hyst), yaw)


## Extra drag coefficient of a half-wing at local alpha past kink (Viterna past the match point, 0 at and below kink).
func stall_drag(a: float, kink: float) -> float:
	if a <= kink or _hi.is_empty():
		return 0.0
	var aa := minf(a, PI * 0.5)
	var cd_at := float(_hi.cd) + coeff_delta(maxf(aa, float(_hi.a) + 1e-4)).y  # Viterna CD, flat below the match point
	var cd_kink := float(_hi.cd)
	return maxf(cd_at - cd_kink, 0.0) + float(post_stall.get("stall_drag_rise", 1.5)) * (minf(aa, float(_hi.a)) - kink)


## Rolling moment coefficient (per q S b, + right) of the asymmetric stall at alpha, p_hat = p b / 2V, hysteresis 0..1.
func strip_roll(alpha: float, p_hat: float, hyst: float) -> float:
	var curve: Array = post_stall.get("cl_curve", [])
	if curve.is_empty() or p_hat == 0.0:
		return 0.0
	var eta := float(post_stall.get("span_station", 0.42))
	var kink := float(post_stall.get("kink_alpha", 0.26))
	var d := eta * p_hat  # local alpha change at the half-span station (p y / V)
	var a_r := alpha + d  # right wing goes down for p > 0
	var a_l := alpha - d
	if a_r <= kink and a_l <= kink:
		return 0.0
	var slope := float(post_stall.get("ref_slope", 5.3))  # the attached-flow lift slope the table's Clp stands for
	var excess_r := wing_cl(a_r, hyst) - _linear(a_r, kink, slope, hyst)
	var excess_l := wing_cl(a_l, hyst) - _linear(a_l, kink, slope, hyst)
	# half the wing each side, lift at eta b / 2: moment / (q S b) = 0.5 (CL_l - CL_r) eta / 2
	return 0.25 * eta * (excess_l - excess_r)


func _linear(a: float, kink: float, slope: float, hyst: float) -> float:
	return wing_cl(a, hyst) if a <= kink else wing_cl(kink, hyst) + slope * (a - kink)


## Wing-body CL at alpha: cl_curve (attached / stalled column by hysteresis) inside it, Viterna past the match points.
func wing_cl(a: float, hyst: float) -> float:
	var curve: Array = post_stall.get("cl_curve", [])
	var lo := float(curve[0][0])
	var hi := float(curve[-1][0])
	if a > hi and not _hi.is_empty():
		return float(_hi.cl) + coeff_delta(a).x
	if a < lo and not _lo.is_empty():
		return float(_lo.cl) + coeff_delta(a).x
	var x := clampf(a, lo, hi)
	for i in range(1, curve.size()):
		if x <= float(curve[i][0]):
			var t := (x - float(curve[i - 1][0])) / maxf(float(curve[i][0]) - float(curve[i - 1][0]), 1e-9)
			var c0 := lerpf(float(curve[i - 1][1]), float(curve[i - 1][2]), hyst)
			var c1 := lerpf(float(curve[i][1]), float(curve[i][2]), hyst)
			return lerpf(c0, c1, t)
	return lerpf(float(curve[-1][1]), float(curve[-1][2]), hyst)


## Piecewise linear [[x, y], ...], clamped; 0 below the first row's x (and for an empty table).
static func table(rows: Array, x: float) -> float:
	if rows.is_empty() or x <= float(rows[0][0]):
		return 0.0
	for i in range(1, rows.size()):
		if x <= float(rows[i][0]):
			var x0 := float(rows[i - 1][0])
			var t := (x - x0) / maxf(float(rows[i][0]) - x0, 1e-9)
			return lerpf(float(rows[i - 1][1]), float(rows[i][1]), t)
	return float(rows[-1][1])


## Yaw moment (N m, + nose right) of the spiral slipstream on the fin for one propeller.
## torque: shaft torque (N m); sense: +1 clockwise from behind; vi: induced velocity (m/s); u: airspeed along the axis.
func slipstream_yaw(torque: float, sense: float, vi: float, u: float, rho: float, diameter: float) -> float:
	if slipstream.is_empty() or diameter <= 0.0 or torque <= 0.0 or vi <= 0.0:
		return 0.0
	var uu := maxf(u, 0.0)
	var r := 0.5 * diameter
	var mdot := rho * PI * r * r * (uu + vi)
	var vt := float(slipstream.get("swirl_efficiency", 0.4)) * torque / maxf(mdot * 0.7 * r, 1e-6)
	var wake := uu + 2.0 * vi
	var angle := atan2(vt, maxf(wake, 1e-3))
	var force := 0.5 * rho * wake * wake * float(slipstream.fin_area_m2) * float(slipstream.get("fin_lift_slope", 3.0)) \
		* angle * float(slipstream.get("immersion", 0.25))
	return -sense * force * float(slipstream.fin_arm_m)
