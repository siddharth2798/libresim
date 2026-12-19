class_name LessonPilots
extends RefCounted
## Scripted pilots for tests/landing_probe.gd: they fly the training lessons through the
## property tree like the keyboard would (controls/*, +1 pitch = pull = nose up) on top of the
## attitude loops of tests/e2e/e2e_pilot.gd (`pl`: pitch_tgt, roll_tgt, hdg_tgt, active).
## `p` is the probe (ts = TrainingSession, pl = the attitude pilot, args, t, st = pilot state).
## Pilot kinds (--pilot=): good, plus faults that should end a lesson gracefully. An A320 flight goes to lesson_pilots_a320.gd.

const A320Crew := preload("res://tests/lesson_pilots_a320.gd")
const FirstLessons := preload("res://tests/lesson_pilots_first.gd")
const TurbopropCrew := preload("res://tests/lesson_pilots_c208.gd")
const OffsetLeg := preload("res://tests/offset_leg.gd")


static func tick(p: Node, dt: float) -> void:
	if p.ts.run.is_empty():
		return
	if str(Session.setup.get("aircraft", "")) == "a320":  # an A320 challenge (probe-only draft): its own crew, tests/lesson_pilots_a320.gd
		A320Crew.tick(p, dt)
		return
	if AircraftDef.current().engine_type() == "turboprop":  # the Caravan's lessons and challenges: tests/lesson_pilots_c208.gd
		TurbopropCrew.tick(p, dt)
		return
	if p.ts.challenge or Session.training == "landing":  # every challenge is a landing: the same approach, no challenge ids
		landing(p, dt)
		return
	match Session.training:
		"takeoff": takeoff(p, dt)
		"cruise": cruise(p, dt)
		"dials", "level", "turns": FirstLessons.tick(p, dt)  # a beginner who presses keys


## The mixture a pilot leans to for best power at a high field (the POH: lean above about 3,000 ft density altitude).
## Full rich is phi 1.25 at sea level and richer as the pressure falls (fdm/engine_piston.gd); best power is phi 1.18.
## Near sea level it stays full rich. Physics only: the same for every lesson and challenge.
static func best_power_mixture() -> float:
	var atm := AtmosphereISA.new()
	atm.qnh_pa = Props.get_f("environment/qnh_pa", AtmosphereISA.P0)
	atm.update(Props.get_f("fdm/alt_m"))
	var rich_phi := 1.25 * sqrt(AtmosphereISA.P0 / maxf(atm.pressure, 1.0))
	return clampf(1.18 / rich_phi, 0.6, 1.0) if rich_phi > 1.32 else 1.0


## Density ratio at the runway in the flight's air (temp_c is the sea-level temperature, as fdm_node uses it).
const THIN_SIGMA := 0.875


static func field_sigma(p: Node) -> float:
	var atm := AtmosphereISA.new()
	atm.qnh_pa = Props.get_f("environment/qnh_pa", AtmosphereISA.P0)
	atm.delta_t = float(Session.setup.get("temp_c", 15.0)) - 15.0
	atm.update(float(p.ts._rw.elev))
	return atm.density / 1.225


## Landing: pitch holds the speed, throttle holds the glide path (what the lesson teaches).
## good | fast | short | late_flaps | noflaps | nobrake | dive; --vbias=kt --gpbias=deg --react=s
static func landing(p: Node, dt: float) -> void:
	var s: Dictionary = p.ts._snapshot()
	var st: Dictionary = p.st
	var pl: Node = p.pl
	var pilot := str(p.args.get("pilot", "good"))
	var rwy_hdg: float = float(p.ts._rw.hdg)
	Props.set_v("controls/mixture", best_power_mixture())
	pl.active = true
	if s.wow > 0.5 or st.get("td_t", -1.0) >= 0.0:
		if st.get("td_t", -1.0) < 0.0:
			st.td_t = p.t
		var since: float = p.t - st.td_t
		Props.set_v("controls/throttle", 0.0)
		# let the nose down gently, to the runway's own slope (Leh 07 climbs about 3 %: level would push the nose wheel in)
		var slope := rad_to_deg(atan2(Props.get_f("fdm/vs_mps"), maxf(Props.get_f("fdm/groundspeed_mps"), 5.0))) if s.wow > 0.5 else 0.0
		var up := maxf(slope, 0.0)
		pl.pitch_tgt = clampf(4.0 - since * 1.5, up * 2.0, 4.0 + up)  # uphill: the nose wheel stays light (the POH's back pressure)
		pl.roll_tgt = 0.0
		pl.hdg_tgt = rwy_hdg
		var short_field := bool(LandingAids.targets(p).stop)  # graded on the stop: flaps up, brakes once the wheels are firm
		if short_field and pilot != "nobrake" and s.wow > 0.5 and s.along > 0.0:  # on the runway, not a touch short of it
			Props.set_v("controls/flaps", 0)
		var b := 1.0 if (since > (1.0 if short_field else 2.5) and pilot != "nobrake") else 0.0
		Props.set_v("controls/brake_left", b)
		Props.set_v("controls/brake_right", b)
		return
	pl.roll_tgt = pl.bank_for_track(rwy_hdg - clampf(s.cross * 0.15, -25.0, 25.0), 15.0)
	var leg := OffsetLeg.track(Session.setup.get("air_offset", {}), rwy_hdg, s.along, s.cross, Props.get_f("fdm/groundspeed_mps"))
	if not is_nan(leg):  # an offset start (the valley into Leh): the leg to the join point, then the turn onto the line
		pl.roll_tgt = pl.bank_for_track(leg, 20.0)
	# crosswind: crab down final, then from 60 ft wing low: rudder lines the nose up with the runway, bank into the wind
	# stops the sideways drift (drift + = to the right -> bank left) and walks back to the centreline
	pl.air_rudder = s.agl < 80.0 and s.along > -300.0  # over the runway environment, not over trees short of it
	if pl.air_rudder:
		var lim := clampf(4.0 + float(s.agl) * 0.3, 4.0, 15.0)  # less bank the lower it is (a high wing: tips clear ~15°)
		pl.hdg_tgt = rwy_hdg
		pl.roll_tgt = clampf(-8.0 * float(s.drift) - 0.4 * float(s.cross), -lim, lim)
	else:
		pl.hdg_tgt = -1.0
	var react := float(p.args.get("react", 4.0))
	var ias: float = s.ias
	var flaps: int = int(Props.get_v("controls/flaps", 0))
	var v_tgt := 80.0 if p.t < react else 70.0
	if p.t > react and pilot != "noflaps" and ias < (82.0 if pilot != "late_flaps" else 66.0) and flaps < 2:
		if st.get("flaps_t", -1.0) < 0.0:
			st.flaps_t = p.t
		if p.t - st.flaps_t > 1.0:
			Props.set_v("controls/flaps", 2)
	var tg := LandingAids.targets(p)  # flaps and speeds the lesson itself asks for (no lesson ids here)
	if flaps == 2 and int(tg.flaps) > 2 and ias < 70.0 and pilot != "noflaps":
		Props.set_v("controls/flaps", int(tg.flaps))
	if flaps >= 2:
		v_tgt = float(tg.v_app)
	if s.along > -400.0 or flaps >= 3:
		v_tgt = float(tg.v_short)
	if flaps >= 2:  # half the gust factor on top, as pilots fly it: a lull then does not pitch the nose down onto the trees
		var gust := maxf(float(Session.setup.get("gust_kt", 0.0)) - float(Session.setup.get("wind_kt", 0.0)), 0.0)
		v_tgt = minf(v_tgt + 0.5 * gust, float(tg.vfe) - gust - 2.0)  # a full gust on top must stay below the flap limit
	if pilot == "fast":
		v_tgt = 95.0
	if p.t > react:
		v_tgt += float(p.args.get("vbias", 0.0))
	if pilot == "dive" and p.t > react:
		pl.pitch_tgt = -14.0
		Props.set_v("controls/throttle", 0.6)
		return
	# pitch holds the speed (too fast -> pull up), slowly: the speed loop is the slow one
	var err := ias - v_tgt
	st.ip = clampf(st.get("ip", 0.0) + 0.05 * err * dt, -5.0, 5.0)
	pl.pitch_tgt = clampf(-2.0 + 0.25 * err + st.ip, -9.0, 8.0)
	# throttle holds the glide path from the height error and the sink-rate error
	var dist := maxf(-float(s.along), 1.0)
	# a 3° path down to the aim point (where the lesson wants the wheels, less the float), on past the threshold too
	var h_path := maxf(float(tg.aim) - float(s.along), 0.0) * tan(deg_to_rad(3.0))
	h_path = maxf(h_path, LandingAids.ground_ahead_height(p, float(s.along)))  # over a hill short of the runway
	var h_err: float = (s.pos.z - float(p.ts._rw.elev)) - h_path
	if dist < 300.0:  # short final, by eye: the height over the ground counts too (a runway elevation in the data can be
		# off), and the higher of the two readings wins, so a wrong elevation never adds power over the threshold
		h_err = maxf(h_err, Units.ft_to_m(float(s.agl)) - h_path)
	var wheels_m := Units.ft_to_m(float(s.agl) - LandingAids.gear_ft(p))
	if s.along > 0.0:  # over the runway the path is over its surface (a sloping runway falls away or rises under it)
		h_err = wheels_m - h_path
	if s.along < -30.0:  # a floor over the ground short of the runway (rising ground, trees): a 1.5° line 4 m up
		var clear := wheels_m - (4.0 + dist * tan(deg_to_rad(1.5)))
		h_err = minf(h_err, clear)
	if pilot == "short":
		h_err -= 60.0
	h_err += float(p.args.get("hbias", 0.0)) + dist * tan(deg_to_rad(float(p.args.get("gpbias", 0.0))))
	var vs_want := -Props.get_f("fdm/groundspeed_mps") * tan(deg_to_rad(3.0))
	var vs_err := Props.get_f("fdm/vs_mps") - vs_want
	if dist < 1500.0:  # in close over ground higher than the runway (trees and roofs on it), keep half of that above the path
		var fade := clampf((dist - 150.0) / 600.0, 0.0, 1.0)  # back on the path by 150 m out: the aim point stays put
		h_err -= clampf(Units.ft_to_m(float(s.get("hat", 0.0)) - float(s.agl)), 0.0, 20.0) * 0.5 * fade
	# thin air needs more power than the sea-level 0.28 holds: an integral on the height error (--ti=<gain>, default on for the mountain strip)
	# (and, in the sink and gusts of the strip, a stronger answer to the height and sink-rate errors: --hk, --vk)
	var strip := field_sigma(p) < THIN_SIGMA  # thin air at the field (Aamby Valley 0.86, Leh 0.74; Pune's hot afternoon 0.89)
	var ti_gain := float(p.args.get("ti", 0.0008 if strip else 0.0))
	var k_h := float(p.args.get("hk", 0.006 if strip else (0.008 if dist < 1000.0 else 0.004)))  # the path loop stiffens in close, where the gusts' nose-down hurts most
	var vk := float(p.args.get("vk", 0.15 if strip else 0.06))
	st.ti = clampf(st.get("ti", 0.0) - ti_gain * h_err * dt * (3.0 if h_err > 0.0 else 1.0), -0.1, 0.45)
	if s.along > -250.0:  # near the runway the flare takes over: no stored power
		st.ti *= exp(-dt)
	var low := maxf(-h_err - 3.0, 0.0)  # metres below the path: below it, terrain is close, so add power faster than above
	var thr := clampf(0.28 + st.ti - (k_h * h_err + vk * vs_err) + 0.02 * low, 0.0, 1.0)
	if p.t < react:
		thr = Props.get_f("controls/throttle")
	elif (flaps < 2 and pilot != "noflaps") or (ias > v_tgt + 8.0 and h_err > -2.0):
		thr = minf(thr, 0.1)  # slowing down: power back (not for a gust while below the path: that sinks it into the trees)
	Props.set_v("controls/throttle", thr)
	if s.agl < 25.0 and s.along > -30.0 and pilot != "fast":  # the flare is over the runway, never over ground short of it
		LandingAids.flare(p, s, dt)
	else:
		LandingAids.end_flare(p)


## Takeoff: full power, rudder on the centreline, rotate at 55 kt, climb at 74 kt.
## good | norotate (stays on the ground to the end) | settle (lifts off, then pushes the nose down)
static func takeoff(p: Node, dt: float) -> void:
	var s: Dictionary = p.ts._snapshot()
	var st: Dictionary = p.st
	var pl: Node = p.pl
	var pilot := str(p.args.get("pilot", "good"))
	var rwy_hdg: float = float(p.ts._rw.hdg)
	Props.set_v("controls/mixture", 1.0)
	Props.set_v("controls/parking_brake", false)
	pl.active = true
	pl.hdg_tgt = rwy_hdg
	Props.set_v("controls/throttle", clampf((p.t - 1.0) / 3.0, 0.0, 1.0))
	var on_ground: bool = s.wow > 0.5
	pl.roll_tgt = 0.0 if on_ground else pl.bank_for_track(rwy_hdg - clampf(s.cross * 0.1, -8.0, 8.0), 8.0)
	if st.get("rot_t", -1.0) < 0.0 and s.ias >= 55.0 and pilot != "norotate":
		st.rot_t = p.t
	if st.get("rot_t", -1.0) >= 0.0:
		pl.pitch_tgt = minf((p.t - st.rot_t) * 3.0, 8.0)
		if s.agl > 60.0:
			pl.pitch_tgt = clampf(8.0 + 0.4 * (s.ias - 74.0), 2.0, 14.0)
	else:
		pl.pitch_tgt = 0.0
	if pilot == "settle" and s.wow < 0.5 and s.agl > 3.0:
		st.air_t = st.get("air_t", 0.0) + dt
		if st.air_t > 2.0:
			pl.pitch_tgt = -5.0
			Props.set_v("controls/throttle", 0.2)


## Cruise: hold altitude, set power, trim hands-off, turn left 90, climb 500, descend 500, level off.
## good | low (descends into the ground)
static func cruise(p: Node, dt: float) -> void:
	var s: Dictionary = p.ts._snapshot()
	var st: Dictionary = p.st
	var pl: Node = p.pl
	var run: Dictionary = p.ts.run
	var step: int = run.step
	var s0: Dictionary = run.s0
	if not st.has("alt0"):
		st.alt0 = s.alt
		st.trim = Props.get_f("controls/pitch_trim")
		st.calm = 0.0
	Props.set_v("controls/mixture", 1.0)
	pl.active = true
	pl.roll_tgt = 0.0
	if str(p.args.get("pilot", "good")) == "low" and p.t > 10.0:
		pl.pitch_tgt = -8.0
		return
	var thr := Props.get_f("controls/throttle")
	var target_alt: float = float(st.get("hold_alt", st.alt0))
	match step:
		0:
			_hold(pl, s, target_alt)
		1:  # cruise power: 2,300 rpm
			Props.set_v("controls/throttle", clampf(thr + (2300.0 - s.rpm) * 0.0008 * dt * 5.0, 0.0, 1.0))
			_hold(pl, s, target_alt)
		2:  # trim until the yoke is not needed, then hands off
			_hold(pl, s, target_alt)
			var held: float = Props.get_f("controls/pitch")
			if st.calm < 3.0:
				st.trim = clampf(st.trim + 0.6 * held * dt, -1.0, 1.0)
				Props.set_v("controls/pitch_trim", st.trim)
				st.calm = st.calm + dt if absf(held) < 0.03 else 0.0
			else:  # hands off; tap the trim a little while it still climbs or sinks
				pl.active = false  # no yoke input (pitch_in = 0), only a light touch on the ailerons
				var rates: Vector3 = Props.get_v("fdm/body_rates", Vector3.ZERO)
				Props.set_v("controls/pitch", 0.0)
				Props.set_v("controls/roll", clampf(-0.045 * rad_to_deg(Props.get_f("fdm/roll_rad")) - 0.012 * rad_to_deg(rates.x), -1.0, 1.0))
				Props.set_v("controls/yaw", 0.0)
				st.trim = clampf(st.trim - 0.00006 * float(s.vs) * dt, -1.0, 1.0)
				Props.set_v("controls/pitch_trim", st.trim)
		3:  # standard-rate-ish left turn of 90 degrees
			var d := wrapf(float(s.hdg) - float(s0.hdg), -180.0, 180.0)
			pl.roll_tgt = -20.0 if d > -75.0 else (-8.0 if d > -84.0 else 0.0)
			_hold(pl, s, target_alt, 1.0 if d > -84.0 else 0.0)
		4:  # climb at Vy
			Props.set_v("controls/throttle", 1.0)
			pl.pitch_tgt = clampf(8.0 + 0.4 * (s.ias - 74.0), 2.0, 14.0)
			st.hold_alt = s.alt
		5:  # descend at about 500 fpm
			Props.set_v("controls/throttle", clampf(thr + (1900.0 - s.rpm) * 0.0008 * dt * 5.0, 0.0, 1.0))
			pl.pitch_tgt = clampf(-1.0 + 0.004 * (-500.0 - s.vs), -6.0, 5.0)
			st.hold_alt = s.alt
		_:  # level off
			Props.set_v("controls/throttle", clampf(thr + (2300.0 - s.rpm) * 0.0008 * dt * 5.0, 0.0, 1.0))
			if not st.has("lvl"):
				st.lvl = float(st.hold_alt) - 30.0
			_hold(pl, s, float(st.lvl))
	st.last_step = step


## Pitch target that holds `alt_ft`, with extra pitch `bank_comp` (deg) for a banked turn.
static func _hold(pl: Node, s: Dictionary, alt_ft: float, bank_comp := 0.0) -> void:
	var err := alt_ft - float(s.alt)
	pl.pitch_tgt = clampf(1.5 + bank_comp + 0.02 * err - 0.004 * float(s.vs), -6.0, 9.0)
