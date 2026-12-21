class_name FlightLogSampler
extends RefCounted
## What the flight log samples and when (docs/USAGE.md "Flight log"). Reads the property tree and the FDM node, writes nothing.
##
## Rate cap (due()): 10 Hz for 5 s after a touchdown and in the flare (below FLARE_FT, sinking); 5 Hz below 500 ft AGL and on
## the ground while moving; 2 Hz below 3,000 ft AGL; 1 Hz otherwise, and when parked (on the ground, under 1 kt).
## Change filter (wants_row()): a due sample becomes a row only when a column moved by more than its threshold (THRESH, compared as
## floats before anything is formatted) since the last row, or HEARTBEAT_S passed, so a gap in the csv always means "nothing changed".
## Static state (flaps, gear, autopilot modes, brakes lever...) is not in the rows: flight_log_events.gd writes it as config events.
## Rows are floats (COLS.size() each, NAN = blank); csv_text() formats them later on the worker thread (flight_log.gd).
## The read values stay in the members below so that the digest accumulators (flight_log_stats.gd) use them with no copy.

const COLS := ["t", "ias", "gs", "alt", "agl", "vs", "pitch", "bank", "hdg", "trk", "crab", "drift", "along", "cross", "gp", "g",
	"thr1", "thr2", "eng1", "eng2", "brk", "pin", "rin", "yin", "wind_kt", "wind_dir", "turb"]
const UNITS := ["s", "kt", "kt", "ft", "ft", "fpm", "deg", "deg", "deg", "deg", "deg", "kt", "m", "m", "deg", "g",
	"%", "%", "rpm|N1%", "rpm|N1%", "%", "%", "%", "%", "kt", "deg", "m/s"]
const DECIMALS := [1, 0, 0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2]
const THRESH := [0.0, 1.0, 2.0, 25.0, 5.0, 25.0, 0.5, 0.5, 1.0, 1.0, 0.5, 0.5, 40.0, 1.0, 0.1, 0.1,
	2.0, 2.0, 25.0, 25.0, 5.0, 5.0, 5.0, 5.0, 1.0, 10.0, 0.05]
const HEARTBEAT_S := 5.0
const MIN_PERIOD := 0.1  # the 10 Hz of the touchdown window
const FLARE_FT := 25.0
const LOW_AGL_FT := 500.0  # below this AGL's threshold is LOW_AGL_STEP
const LOW_AGL_STEP := 1.0
const EPS := 1e-4
const I_T := 0
const I_AGL := 4

var ias := 0.0  # kt (calibrated)
var gs := 0.0
var alt := 0.0  # ft MSL
var agl := 0.0  # ft
var vs := 0.0  # fpm, + up
var pitch := 0.0
var bank := 0.0
var hdg := 0.0
var trk := 0.0
var crab := 0.0  # heading minus the runway's heading (deg)
var drift := 0.0  # sideways ground speed against the runway (kt, + right)
var along := 0.0  # m past the threshold of the start runway
var cross := 0.0  # m right of its centreline
var gp_dev := 0.0  # deg off the 3 degree path
var has_rw := false
var has_gp := false
var g := 1.0
var gear := 1.0
var wow := false
var airborne := false
var cur := PackedFloat32Array()  # the row being built, COLS.size() floats
var _last := PackedFloat32Array()  # the last row written
var _last_t := -1.0e9
var _acc := 0.0
var _eng_step := 25.0  # a turbine's N1 changes in percent, a piston engine's rpm in tens
var _shot := TrainingSnapshot.new()


func _init() -> void:
	cur.resize(COLS.size())
	_last.resize(COLS.size())


## The start runway of the setup (runway_metrics needs it): the same lookup the lessons use.
func find_runway(runways: Array, airport: String, runway: String) -> void:
	_shot.find_runway(runways, airport, runway)


func runway() -> Dictionary:
	return _shot.rw


## The runway-relative numbers of a position (ENU m): TrainingSnapshot.runway_metrics, heading and track from the property tree unless given.
func rel(pos: Vector3, hdg_deg := NAN, trk_deg := NAN, gs_mps := NAN) -> Dictionary:
	var h := fposmod(rad_to_deg(Props.get_f("fdm/heading_rad")), 360.0) if is_nan(hdg_deg) else hdg_deg
	var k := fposmod(rad_to_deg(Props.get_f("fdm/track_rad")), 360.0) if is_nan(trk_deg) else trk_deg
	return _shot.runway_metrics(pos, h, k, Props.get_f("fdm/groundspeed_mps") if is_nan(gs_mps) else gs_mps)


## Seconds between samples for a state: {agl_ft, wow, gs_kt, td_age (s since a landing touchdown), flare}.
static func period(st: Dictionary) -> float:
	if float(st.td_age) <= 5.0 or bool(st.flare):
		return 0.1
	var moving: bool = float(st.gs_kt) > 1.0
	if bool(st.wow) and not moving:
		return 1.0
	if bool(st.wow) or float(st.agl_ft) < 500.0:
		return 0.2
	return 0.5 if float(st.agl_ft) < 3000.0 else 1.0


## True when no state could make a sample due within `dt` yet (the shortest period is 0.1 s): the logger then skips reading the state.
func too_soon(dt: float) -> bool:
	if _acc + dt + EPS < MIN_PERIOD:
		_acc += dt
		return true
	return false


## Feed `dt` of logger time; true when a sample is due now (the accumulator keeps the remainder: the rate is exact on average).
func due(st: Dictionary, dt: float) -> bool:
	_acc += dt
	var p := period(st)
	if _acc + EPS < p:
		return false
	_acc = minf(_acc - p, p)
	return true


func reset() -> void:
	_acc = 0.0
	_last_t = -1.0e9


## [hdg, trk, wind_dir] as the log writes them: magnetic at `enu` (F-05; the FDM's and the members' directions are grid).
static func log_dirs(hdg_grid: float, trk_grid: float, wind_from_grid: float, enu: Vector2) -> Array:
	return [MagField.mag_from_grid(hdg_grid, enu), MagField.mag_from_grid(trk_grid, enu), MagField.mag_from_grid(wind_from_grid, enu)]


## Read every sampled value (the property tree, the FDM node's contacts, the runway maths) into the members and `cur`.
func read(fdm_node: FdmNode, t: float) -> void:
	var p := Props
	var pos := fdm_node.position_enu()
	hdg = fposmod(rad_to_deg(p.get_f("fdm/heading_rad")), 360.0)
	trk = fposmod(rad_to_deg(p.get_f("fdm/track_rad")), 360.0)
	var gs_mps := p.get_f("fdm/groundspeed_mps")
	var m := _shot.runway_metrics(pos, hdg, trk, gs_mps)
	has_rw = not _shot.rw.is_empty()
	has_gp = has_rw and float(m.along) < -50.0
	along = m.along
	cross = m.cross
	gp_dev = m.gp_dev
	crab = m.crab
	drift = Units.mps_to_kt(m.drift)
	ias = Units.mps_to_kt(p.get_f("fdm/cas_mps"))
	gs = Units.mps_to_kt(gs_mps)
	alt = Units.m_to_ft(pos.z)
	agl = Units.m_to_ft(p.get_f("fdm/agl_m"))
	vs = Units.mps_to_fpm(p.get_f("fdm/vs_mps"))
	pitch = rad_to_deg(p.get_f("fdm/pitch_rad"))
	bank = rad_to_deg(p.get_f("fdm/roll_rad"))
	g = p.get_f("fdm/load_factor", 1.0)
	wow = p.get_b("fdm/wow")
	airborne = not wow and agl > 5.0
	var gp = fdm_node.fdm.fcs.get("gear_pos")  # an airliner's gear position; a fixed gear has none
	gear = float(gp) if gp != null else 1.0
	var w: Vector3 = p.get_v("environment/wind_ned", Vector3.ZERO)
	var two := int(p.get_f("engine/count", 1.0)) >= 2
	cur[0] = t
	cur[1] = ias
	cur[2] = gs
	cur[3] = alt
	cur[4] = agl
	cur[5] = vs
	cur[6] = pitch
	cur[7] = bank
	var dirs := log_dirs(hdg, trk, rad_to_deg(atan2(-w.y, -w.x)), Vector2(pos.x, pos.y))
	cur[8] = dirs[0]
	cur[9] = dirs[1]
	cur[10] = crab if has_rw else NAN
	cur[11] = drift if has_rw else NAN
	cur[12] = along if has_rw else NAN
	cur[13] = cross if has_rw else NAN
	cur[14] = gp_dev if has_gp else NAN
	cur[15] = g
	cur[16] = _thr(p, 1)
	cur[17] = _thr(p, 2) if two else NAN
	cur[18] = _eng(p, 1)
	cur[19] = _eng(p, 2) if two else NAN
	cur[20] = maxf(p.get_f("controls/brake_left"), p.get_f("controls/brake_right")) * 100.0
	cur[21] = p.get_f("controls/pitch") * 100.0
	cur[22] = p.get_f("controls/roll") * 100.0
	cur[23] = p.get_f("controls/yaw") * 100.0
	cur[24] = Units.mps_to_kt(Vector2(w.x, w.y).length())
	cur[25] = dirs[2]
	cur[26] = p.get_f("environment/turbulence_sigma")
	_eng_step = 1.0 if p.has("instruments/engines/1/n1_pct") else 25.0


## True when `cur` is to become a row: first one, a heartbeat, or a column moved past its threshold. Remembers it as the last row.
func wants_row(t: float, beat_only := false) -> bool:
	var due_beat := t - _last_t >= HEARTBEAT_S
	if not due_beat and not beat_only:
		due_beat = moved(cur, _last, _eng_step)
	if not due_beat:
		return false
	for i in cur.size():
		_last[i] = cur[i]
	_last_t = t
	return true


## Has any column of `a` moved past its threshold since `b`? (NaN to a number or back counts.)
static func moved(a: PackedFloat32Array, b: PackedFloat32Array, eng_step := 25.0) -> bool:
	for i in range(1, a.size()):
		var x := a[i]
		var y := b[i]
		if is_nan(x) != is_nan(y):
			return true
		var th: float = THRESH[i]
		if i == I_AGL:
			th = LOW_AGL_STEP if x < LOW_AGL_FT else th
		elif i == 18 or i == 19:
			th = eng_step
		if absf(x - y) >= th and not is_nan(x):
			return true
	return false


static func _thr(p: Node, i: int) -> float:
	var k := "controls/throttle_%d" % i
	return (p.get_f(k) if p.has(k) else p.get_f("controls/throttle")) * 100.0


## Engine speed: N1 % on a turbine (the airliner instruments), rpm on a piston engine.
static func _eng(p: Node, i: int) -> float:
	var k := "instruments/engines/%d/n1_pct" % i
	return p.get_f(k) if p.has(k) else p.get_f("engines/%d/rpm" % i, p.get_f("engine/rpm"))


## A number with `dec` decimals, no trailing zeros ("12", "12.5", "-0.25"), "-" for NaN (no value).
@warning_ignore("integer_division")
static func num(v: float, dec: int) -> String:
	if is_nan(v):
		return "-"
	var m := 1 if dec == 0 else (10 if dec == 1 else 100)
	var i := roundi(v * m)
	if m == 1 or i % m == 0:
		return str(i / m)
	var a := absi(i)
	var frac := str(a % m + m).substr(1)  # zero padded to `dec` digits
	return ("-" if i < 0 else "") + str(a / m) + "." + (frac.trim_suffix("0") if dec == 2 else frac)


## The csv text of rows (COLS.size() floats each); runs on the write task. A cell is left blank when its text is the same as in
## the row before (`prev`, kept by the caller from one call to the next; empty = start): forward-fill reproduces every row.
static func csv_text(r: PackedFloat32Array, prev: PackedStringArray) -> String:
	var n := COLS.size()
	if prev.size() != n:
		prev.resize(n)
		prev.fill("?")  # nothing matches: the first row is written in full
	var cells := PackedStringArray()
	cells.resize(n)
	var lines := PackedStringArray()
	for k in range(0, r.size() - n + 1, n):
		for i in n:
			var s := num(r[k + i], DECIMALS[i])
			cells[i] = "" if i > 0 and s == prev[i] else s
			prev[i] = s
		lines.append(",".join(cells))
	return "\n".join(lines) + "\n"


static func csv_head() -> String:
	return ",".join(COLS) + "\n# units: " + ",".join(UNITS) + "\n# a blank cell is the value of the row above (forward-fill); - is no value (no runway, one engine)\n"
