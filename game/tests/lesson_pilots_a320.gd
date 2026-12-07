extends RefCounted
## The scripted A320 crew of the challenge probe (tests/landing_probe.gd, dispatched by lesson_pilots.gd when the flight is an A320):
## it flies a challenge by hand through the Props the cockpit controls write (sidestick, rudder, thrust levers, flap lever,
## autobrake, reversers) the way a crew does. TEST-ONLY: it adds no script to the game (landing_probe.gd drives it).
## Procedure (FCTM / SOP, as far as the sim models it): landing configuration (CONF 3 on the path, FULL below 1,900 ft RA), Vapp =
## Vls + a third of the headwind component (5 to 15 kt; the same rule as tests/probe_a320_landing.gd, which says it is the FMGC's),
## the approach on the 3 degree path (on an ILS: the needles, flown raw, to the decision height of 200 ft, then the picture),
## crab on final with the track on the centreline, flare at 30 ft, de-crab with rudder at the flare, sidestick into the wind
## to hold the track, thrust to idle at 20 ft (RETARD), then spoilers (automatic), idle reverse, autobrake MED, rudder on the axis.
## No autopilot and no autothrust: the levers and the stick are the crew's. The pure parts below are unit-tested
## (tests/test_lesson_pilots_a320.gd); the crew itself is tests/a320_challenge_crew.gd.

const Crew := preload("res://tests/a320_challenge_crew.gd")
const State := preload("res://tests/probe_a320_state.gd")

const WIND_ADD_MIN_KT := 5.0  # Vapp = Vls + a third of the headwind component, at least 5 kt, at most 15 kt
const WIND_ADD_MAX_KT := 15.0
const LEVER_CONF3 := 4  # controls/flaps: 0 clean, 1 CONF 1, 2 CONF 1+F, 3 CONF 2, 4 CONF 3, 5 FULL
const LEVER_FULL := 5
const FULL_BELOW_RA_FT := 1900.0  # CONF FULL below this radio height, once the speed allows (FLAPS FULL before the 1,000 ft gate)
const FULL_BELOW_KT := 156.0  # speed at which FULL is selected (VFE FULL is 177 kt; the speed then falls to Vapp on the path)
const FLARE_RA_FT := 30.0
const RETARD_RA_FT := 20.0


## Headwind component (kt, + = headwind) of a wind from `wind_dir_deg` at `wind_kt` on a runway of heading `rwy_hdg_deg`.
static func headwind_kt(wind_dir_deg: float, wind_kt: float, rwy_hdg_deg: float) -> float:
	return wind_kt * cos(deg_to_rad(wind_dir_deg - rwy_hdg_deg))


## Crosswind component (kt, + = from the right).
static func crosswind_kt(wind_dir_deg: float, wind_kt: float, rwy_hdg_deg: float) -> float:
	return wind_kt * sin(deg_to_rad(wind_dir_deg - rwy_hdg_deg))


## The wind additive of Vapp: a third of the headwind component, at least 5 kt, at most 15 kt (a tailwind gives the 5 kt).
static func wind_additive_kt(headwind: float) -> float:
	return clampf(headwind / 3.0, WIND_ADD_MIN_KT, WIND_ADD_MAX_KT)


static func vapp_kt(vls_kt: float, wind_dir_deg: float, wind_kt: float, rwy_hdg_deg: float) -> float:
	return vls_kt + wind_additive_kt(headwind_kt(wind_dir_deg, wind_kt, rwy_hdg_deg))


## The flap lever the crew selects next, one detent at a time and only inside the flap speed: CONF 3 once on the path (and at or below
## 185 kt, VFE CONF 3), FULL below `full_ra_ft` radio height and `FULL_BELOW_KT` (late_flaps: the crew waits, `full_ra_ft` is lower).
static func next_lever(lever: int, ra_ft: float, ias_kt: float, on_path: bool, full_ra_ft := FULL_BELOW_RA_FT) -> int:
	if lever < LEVER_CONF3:
		return LEVER_CONF3 if on_path and ias_kt <= 185.0 else lever
	if lever == LEVER_CONF3 and ra_ft < full_ra_ft and ias_kt < FULL_BELOW_KT:
		return LEVER_FULL
	return lever


## Probe options (--pilot=): good, fast (Vapp + 20 kt), late_flaps (FULL at 400 ft), short (flies the path 1.2 degrees low),
## nobrake (no autobrake, no pedals), flare_late (starts the flare at 10 ft). --vbias=kt adds to Vapp. --autobrake=0..3 (default 2 MED),
## --reverse=0|1|2 (none, idle, max above 90 kt; default 1), --aim=m (where the 3 degree path meets the runway, default 300 m: a short
## field aims nearer the threshold).
static func options(args: Dictionary) -> Dictionary:
	var kind := str(args.get("pilot", "good"))
	var gains := {}  # --p_<gain>=v: a gain of the crew's loops (probe_a320_pilot.gd P)
	for k in args:
		if str(k).begins_with("p_"):
			gains[str(k).substr(2)] = float(args[k])
	return {"gains": gains, "kind": kind, "vbias": (20.0 if kind == "fast" else 0.0) + float(args.get("vbias", 0.0)),
		"full_ra_ft": 400.0 if kind == "late_flaps" else FULL_BELOW_RA_FT, "path_low_ft": 200.0 if kind == "short" else 0.0,
		"autobrake": 0 if kind == "nobrake" else int(args.get("autobrake", 2)), "flare_ra_ft": 10.0 if kind == "flare_late" else FLARE_RA_FT,
		"reverse": int(args.get("reverse", 1)), "aim_m": float(args.get("aim", 300.0))}


## One physics tick from the probe `p` (landing_probe.gd: f, ts, pl, args, t, st). The crew lives in p.st.crew.
static func tick(p: Node, dt: float) -> void:
	var st: Dictionary = p.st
	p.pl.active = false  # the attitude loops of e2e_pilot.gd are the C172's: the crew writes the controls itself
	if not st.has("crew"):
		var state := State.new()
		if not state.setup(p.f, str(Session.setup.airport), str(Session.setup.runway)):
			return
		var o := options(p.args)
		var c := Crew.new()
		c.setup(state, o, Session.setup)
		st.crew = c
		st.state = state
		c.start(state.read(p.t))
	var c = st.crew
	var s: Dictionary = st.state.read(p.t)
	if s.vls > 80.0:
		c.vapp = vapp_kt(s.vls, float(Session.setup.get("wind_dir_deg", 0.0)), float(Session.setup.get("wind_kt", 0.0)), c.rwy_hdg) + c.vbias
	c.decide(s, dt)
	while int(st.get("logn", 0)) < c.log.size():  # the crew's events (flaps, capture, flare, touchdown) in the probe's output
		print(c.log[int(st.get("logn", 0))].replace("LAND", "CREW"))
		st.logn = int(st.get("logn", 0)) + 1
