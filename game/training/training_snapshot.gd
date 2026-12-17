class_name TrainingSnapshot
extends RefCounted
## The flight as lesson / challenge metrics (training_logic.gd conditions, grades), built at 30 Hz by training_session.gd.
## Runway-relative metrics use the start runway of the setup (Session.setup airport / runway):
##   along (m past the threshold), cross (m right of the centreline), dist (m before the threshold), rem (m of runway left),
##   gp / gp_dev (angle above the threshold crossing point, its deviation from 3°),
##   crab (heading minus runway heading, wrapped ±180, + nose right), drift (sideways ground speed, m/s, + to the right),
##   mark (along - mark_m of the lesson; 0 without one), hat (ft above the threshold elevation: minimums, stable-by gates).
## td_sink: sink rate at the latest first wheel contact (fpm, + down), from the damage model at the FDM rate
##   (damage/last_touchdown): the 30 Hz "vs" sampled after contact already reads the gear absorbing the descent.
## ap: 1 while AP1 or AP2 is engaged (ap/ap1, ap/ap2; 0 on an aircraft without an autopilot).
## quiz: 1 once the step's dial check is done (lesson_guide.gd).
## Radio: loc / gs_dots (NAV1 localizer / glideslope deviation in dots, 2 dots = full scale as on the PFD, unclamped;
##   + = needle right / up, fly that way; 0 without a signal), ils_ok (1 while NAV1 receives a localizer and its
##   glideslope). Track them with "when": [["ils_ok", "==", 1]] so that a lost signal is not counted as centred.

const DOTS_PER_SCALE := 2.0  # avionics/nav1/cdi_raw, gs_raw: 1 = full scale = 2 dots (ui/displays/pfd_ils.gd)

var rw := {}  # {thr: Vector2, hdg: deg true, elev: m, length: m, width: m (find_runway only)}; {} when the runway is unknown
var mark_m := 0.0
var quiz := 0.0
var _u := Vector2.ZERO  # runway direction (east, north)
var _r := Vector2.ZERO  # to the right of the runway direction


## Use runway `runway` of `airport` from the runway data (`runways`: runways.json "runways"), or set rw to {}.
func find_runway(runways: Array, airport: String, runway: String) -> void:
	rw = {}
	for r in runways:
		if r.airport != airport:
			continue
		for i in 2:
			var e: Dictionary = r.ends[i]
			if e.ident == runway or (runway == "" and i == 0):
				set_runway(Vector2(e.x, e.y), float(e.heading_true), float(e.h), float(r.length))
				rw.width = float(r.get("width", 0.0))  # for ChallengeFit (an aircraft's minimum runway width)
				return


func set_runway(thr: Vector2, hdg_deg: float, elev: float, length: float) -> void:
	rw = {"thr": thr, "hdg": hdg_deg, "elev": elev, "length": length}
	var h := deg_to_rad(hdg_deg)
	_u = Vector2(sin(h), cos(h))
	_r = Vector2(cos(h), -sin(h))


## Runway-relative part from a position (ENU m), heading (deg true), track (deg true) and ground speed (m/s).
func runway_metrics(pos: Vector3, hdg_deg: float, track_deg: float, gs_mps: float) -> Dictionary:
	var out := {"along": 0.0, "cross": 0.0, "gp": 0.0, "gp_dev": 0.0, "dist": 0.0, "rem": 0.0, "crab": 0.0, "drift": 0.0, "mark": 0.0,
		"hat": Units.m_to_ft(pos.z)}
	if rw.is_empty():
		return out
	out.hat = Units.m_to_ft(pos.z - float(rw.elev))
	var rel: Vector2 = Vector2(pos.x, pos.y) - (rw.thr as Vector2)
	out.along = rel.dot(_u)
	out.cross = rel.dot(_r)
	if out.along < -50.0:
		out.gp = rad_to_deg(atan2(pos.z - float(rw.elev) - TrainingMarkers.TCH, -out.along))
		out.gp_dev = out.gp - TrainingMarkers.PATH_DEG
	out.dist = maxf(-out.along, 0.0)
	out.rem = float(rw.length) - out.along
	out.crab = wrapf(hdg_deg - float(rw.hdg), -180.0, 180.0)
	out.drift = gs_mps * sin(deg_to_rad(track_deg - float(rw.hdg)))
	out.mark = out.along - mark_m
	return out


## The whole snapshot from Props and the aircraft position.
func take(pos: Vector3) -> Dictionary:
	var p := Props
	var hdg := fposmod(rad_to_deg(p.get_f("fdm/heading_rad")), 360.0)
	var gs := p.get_f("fdm/groundspeed_mps")
	var s := runway_metrics(pos, hdg, rad_to_deg(p.get_f("fdm/track_rad")), gs)
	s.merge({
		"ias": Units.mps_to_kt(p.get_f("fdm/cas_mps")), "gs": Units.mps_to_kt(gs),
		"agl": Units.m_to_ft(p.get_f("fdm/agl_m")), "alt": Units.m_to_ft(pos.z),
		"vs": Units.mps_to_fpm(p.get_f("fdm/vs_mps")), "hdg": hdg,
		"bank": rad_to_deg(p.get_f("fdm/roll_rad")), "pitch": rad_to_deg(p.get_f("fdm/pitch_rad")),
		"throttle": p.get_f("controls/throttle"), "rpm": p.get_f("engine/rpm"), "flaps": float(p.get_v("controls/flaps", 0)),
		"wow": 1.0 if p.get_b("fdm/wow") else 0.0, "brake": maxf(p.get_f("controls/brake_left"), p.get_f("controls/brake_right")),
		"quiz": quiz, "pitch_in": p.get_f("controls/pitch"), "pos": pos, "td_sink": touchdown_sink(),
		"ap": 1.0 if p.get_b("ap/ap1") or p.get_b("ap/ap2") else 0.0})  # an autopilot is engaged (an airliner challenge is hand-flown)
	s.merge(radio_metrics())
	s.merge(engine_metrics())
	return s


## Engine metrics beyond rpm and throttle (a turboprop's; 0 where an engine publishes none): running (engine/running),
## ng (% gas generator), itt (C), torque (ft-lb), reverse (power lever behind IDLE 0..1: 0.5 beta, 1 full reverse),
## beta (blade in beta / reverse 0..1), condition (0 CUTOFF, 1 LOW IDLE, 2 HIGH IDLE), prop (propeller lever 0 FEATHER .. 1 MAX),
## feathered, ignition (1 = ON), starter (1 while START is held), battery (1 = battery switch on). rpm is the propeller's on a
## turboprop.
static func engine_metrics() -> Dictionary:
	var p := Props
	return {"running": 1.0 if p.get_b("engine/running") else 0.0, "ng": p.get_f("engine/ng_pct"),
		"starter": 1.0 if p.get_b("controls/starter") else 0.0, "battery": 1.0 if p.get_b("controls/electrical/master_bat") else 0.0,
		"itt": Units.k_to_c(p.get_f("engine/itt_k", 273.15)), "torque": Units.nm_to_ftlb(p.get_f("engine/torque_nm")),
		"reverse": p.get_f("controls/reverse_1"), "beta": p.get_f("engines/1/beta"), "condition": p.get_f("controls/condition"),
		"prop": p.get_f("controls/prop_lever", 1.0), "feathered": 1.0 if p.get_b("engines/1/feathered") else 0.0,
		"ignition": 1.0 if p.get_b("controls/ignition") else 0.0}


## Sink rate (fpm, + down) at the latest first wheel contact, 0 before any (fdm/damage.gd last_touchdown).
static func touchdown_sink() -> float:
	var td = Props.get_v("damage/last_touchdown", {})
	return float(td.get("sink_fpm", 0.0)) if td is Dictionary else 0.0


## NAV1 ILS deviations in dots (avionics/nav_radios.gd publishes them at 30 Hz in full-scale units).
static func radio_metrics() -> Dictionary:
	var p := Props
	var loc := p.get_b("avionics/nav1/valid") and str(p.get_v("avionics/nav1/kind", "")) == "ILS"
	var gs := loc and p.get_b("avionics/nav1/gs_valid")
	return {"loc": p.get_f("avionics/nav1/cdi_raw") * DOTS_PER_SCALE if loc else 0.0,
		"gs_dots": p.get_f("avionics/nav1/gs_raw") * DOTS_PER_SCALE if gs else 0.0, "ils_ok": 1.0 if gs else 0.0}
