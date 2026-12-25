class_name Gfc700Inputs
extends RefCounted
## What the GFC 700 sees on one tick, in SI (m, s, rad, m/s). read() fills it from Props; tests may fill the fields directly.
## Sensors: AHRS fdm/{pitch_rad, roll_rad, heading_rad (true), track_rad, body_rates}, air data fdm/{cas_mps, tas_mps, vs_mps,
## alpha_rad}, atmosphere/pressure_pa with the PFD baro (instruments/altimeter/kollsman_inhg) for the indicated altitude, fdm/wow,
## fdm/groundspeed_mps, fdm/position_enu. Power systems/electrical/avionics_powered; failures/{ap, ahrs, trim}.
## Selections (pilot units, the G1000 owns them): controls/g1000/{hdg_bug_deg (magnetic), alt_sel_ft, cdi_src (0 GPS, 1 NAV1,
## 2 NAV2)}, controls/nav{1,2}/obs_deg (the CRS of a NAV source).
## Navigation: the CDI source gives `nav` = {kind: "GPS" | "VOR" | "LOC", course (true rad), xtk (m, + = right of the course),
## dist (m), gs_valid, gs_err (m above the glide path), gs_rad} or {} (no usable signal). The VOR and ILS geometry comes from the
## NavDatabase `db` (as avionics/nav_radios.gd uses it); the radios only say whether the signal is received.

const G := 9.80665
## "true" below means the FDM's world frame (grid north, core/mag_field.gd); magnetic = grid + mag_off.

var dt := 0.0
var cas := 0.0
var tas := 0.0
var vs := 0.0
var alt := 0.0  # indicated, m (the PFD's altitude)
var pitch := 0.0
var roll := 0.0
var heading := 0.0  # true
var track := 0.0  # true
var q := 0.0  # pitch rate, rad/s
var p := 0.0  # roll rate
var r := 0.0  # yaw rate
var alpha := 0.0
var gs_mps := 0.0
var pos := Vector3.ZERO
var wow := false
var powered := true
var ahrs_ok := true
var ap_failed := false
var trim_jammed := false
var stall := false  # the stall vane
var hdg_bug := 0.0  # true rad
var mag_off := 0.0  # deg, grid -> magnetic at pos (MagField)
var alt_sel := 0.0  # m
var cdi_src := 0
var nav := {}


func read(delta: float, db: NavDatabase) -> void:
	dt = delta
	cas = Props.get_f("fdm/cas_mps")
	tas = Props.get_f("fdm/tas_mps")
	vs = Props.get_f("fdm/vs_mps")
	pitch = Props.get_f("fdm/pitch_rad")
	roll = Props.get_f("fdm/roll_rad")
	heading = Props.get_f("fdm/heading_rad")
	track = Props.get_f("fdm/track_rad", heading)
	var rates: Vector3 = Props.get_v("fdm/body_rates", Vector3.ZERO)
	p = rates.x
	q = rates.y
	r = rates.z
	alpha = Props.get_f("fdm/alpha_rad")
	gs_mps = Props.get_f("fdm/groundspeed_mps")
	pos = Props.get_v("fdm/position_enu", Vector3.ZERO)
	wow = Props.get_b("fdm/wow")
	stall = Props.get_b("fdm/stall_warning") and not wow
	alt = indicated_alt_m()
	powered = Props.get_b("systems/electrical/avionics_powered", true)
	ahrs_ok = not Props.get_b("failures/ahrs")
	ap_failed = Props.get_b("failures/ap")
	trim_jammed = Props.get_b("failures/trim")
	mag_off = MagField.grid_to_mag_at(Vector2(pos.x, pos.y))
	hdg_bug = deg_to_rad(Props.get_f("controls/g1000/hdg_bug_deg", rad_to_deg(heading) + mag_off) - mag_off)
	alt_sel = Units.ft_to_m(Props.get_f("controls/g1000/alt_sel_ft", Units.m_to_ft(alt)))
	cdi_src = int(Props.get_v("controls/g1000/cdi_src", 0))
	nav = source(cdi_src, db)


## The altitude the PFD shows: pressure altitude corrected by the PFD baro setting.
static func indicated_alt_m() -> float:
	if not Props.has("atmosphere/pressure_pa"):
		return Props.get_f("fdm/alt_m")
	var k := Props.get_f("instruments/altimeter/kollsman_inhg", Units.pa_to_inhg(Props.get_f("weather/qnh_hpa", 1013.25) * Units.HPA))
	return AtmosphereISA.indicated_altitude(Props.get_f("atmosphere/pressure_pa"), k * Units.INHG)


## Guidance from CDI source `src` (0 GPS, 1 NAV1, 2 NAV2), {} when there is none.
func source(src: int, db: NavDatabase) -> Dictionary:
	var here := Vector2(pos.x, pos.y)
	if src == 0:
		if not Props.get_b("avionics/gps/valid") or str(Props.get_v("avionics/gps/ident", "")) == "":
			return {}
		var dist := Props.get_f("avionics/gps/dist_nm") * Units.NM
		var xtk := Props.get_f("avionics/gps/xtk_nm") * Units.NM
		var brg := deg_to_rad(Props.get_f("avionics/gps/brg_mag") - mag_off)
		var course := brg + asin(clampf(xtk / maxf(dist, 1.0), -1.0, 1.0))  # right of the leg: the leg lies left of the bearing
		return {"kind": "GPS", "course": course, "xtk": xtk, "dist": dist, "gs_valid": false}
	var b := "avionics/nav%d/" % src
	if db == null or not Props.get_b(b + "valid"):
		return {}
	var st := db.nav_station(Props.get_f("controls/nav%d/freq_mhz" % src), here)
	if st.is_empty():
		return {}
	var s: Dictionary = st.s
	if st.kind == "VOR":
		var c := deg_to_rad(Props.get_f("controls/nav%d/obs_deg" % src) - NavDatabase.vor_off(s))  # the radial line, grid
		var d := here - Vector2(s.x, s.y)  # TO or FROM, the course is the same line through the station, flown along c
		return {"kind": "VOR", "course": c, "xtk": d.dot(Vector2(cos(c), -sin(c))), "dist": d.length(), "gs_valid": false}
	var crs := deg_to_rad(float(s.course_true))
	var dl := here - Vector2(s.loc.x, s.loc.y)
	var out := {"kind": "LOC", "course": crs, "xtk": dl.dot(Vector2(cos(crs), -sin(crs))), "dist": dl.length(),
		"gs_valid": Props.get_b(b + "gs_valid"), "gs_rad": deg_to_rad(float(s.gs_deg))}
	var gd := here.distance_to(Vector2(s.gs.x, s.gs.y))
	out["gs_err"] = pos.z - (float(s.gs.h) + tan(out.gs_rad) * gd)
	out["gs_dist"] = gd
	return out


## Flight path angle from the vertical speed (rad).
func gamma() -> float:
	return asin(clampf(vs / maxf(tas, 20.0), -0.5, 0.5))
