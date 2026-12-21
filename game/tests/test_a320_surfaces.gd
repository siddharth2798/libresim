extends RefCounted
## Ground-spoiler latch and slat/flap lead on the A320's AirlinerControls.

const A := preload("res://tests/test_fdm_a320.gd")
const B := preload("res://tests/test_fbw_a320.gd")


func test_ground_spoilers_latch_through_a_bounce() -> String:
	var c := _controls()
	c.airborne = false
	c.ground_speed = 30.0  # 58 kt: a take-off rejected below 72 kt keeps them in (deployed above 15 m/s before)
	c.thrust_idle = true
	c._direct()
	if c.ground_spoilers or c.spoiler_cmd[0] > 0.1:
		return "below 72 kt must not deploy: %.1f" % c.spoiler_cmd[0]
	c.ground_speed = 40.0
	c._direct()
	if not c.ground_spoilers or c.spoiler_cmd[0] < 49.0 or c.spoiler_cmd[9] < 49.0:
		return "deploy: %s" % [c.spoiler_cmd]
	c.airborne = true
	c.ground_speed = 5.0
	c._direct()
	if not c.ground_spoilers or c.spoiler_cmd[0] < 49.0:
		return "bounce retracted the spoilers"
	c.thrust_idle = false
	c.speedbrake_cmd = 0.0
	c._direct()
	if c.ground_spoilers or c.spoiler_cmd[0] > 0.1:
		return "thrust must release the latch"
	return ""


## FCOM: the ground spoilers extend at touchdown only with the lever at ARM, or with reverse selected on every engine.
func test_ground_spoilers_need_arming_or_reverse() -> String:
	var c := _controls()
	c.airborne = false
	c.ground_speed = 40.0
	c.thrust_idle = true
	c.spoilers_armed = false
	c.reverse_selected = false
	c._direct()
	if c.ground_spoilers or c.spoiler_cmd[0] > 0.1:
		return "unarmed, no reverse: the ground spoilers must stay in (%.1f)" % c.spoiler_cmd[0]
	c.reverse_selected = true
	c._direct()
	if not c.ground_spoilers or c.spoiler_cmd[0] < 49.0:
		return "reverse selected must deploy them without ARM (%.1f)" % c.spoiler_cmd[0]
	var d := _controls()
	d.airborne = false
	d.ground_speed = 40.0
	d.thrust_idle = true
	d.spoilers_armed = true
	d._direct()
	return "" if d.ground_spoilers and d.spoiler_cmd[0] >= 49.0 else "armed: the ground spoilers did not deploy"


## Audit A320-4…15: the published numbers behind the bank limit with protections (45 deg, Airbus briefing), the IDG on line
## (about 54 % N2, NTSB AAR-10/03) and the ground-spoiler speed (72 kt). Before: 40 deg, 50 %, 30 kt.
func test_a320_published_limits() -> String:
	var p := FbwParams.from_def(AircraftDef.load_def("a320"))
	if absf(float(p.d.roll.limit_prot_deg) - 45.0) > 0.01:
		return "protected bank %.0f deg, want 45" % float(p.d.roll.limit_prot_deg)
	if absf(float(AirlinerElectrical.DEFAULTS.gen_n2_min) - 54.0) > 0.5:
		return "IDG on line at %.0f %% N2, want about 54" % float(AirlinerElectrical.DEFAULTS.gen_n2_min)
	if absf(Units.mps_to_kt(AirlinerControls.GROUND_SPOILER_MPS) - 72.0) > 0.5:
		return "ground spoilers from %.0f kt, want 72" % Units.mps_to_kt(AirlinerControls.GROUND_SPOILER_MPS)
	return ""


func test_slats_lead_and_flaps_lead() -> String:
	var c := _controls()
	c.flap_cmd = 1
	c.update(2.0)
	if c.flap_deg > 0.01 or c.slat_deg < 2.6:
		return "detent 1 moves only slats: flap %.2f slat %.2f" % [c.flap_deg, c.slat_deg]
	c.flap_cmd = 5
	c.flap_deg = 0.0
	c.slat_deg = 0.0
	c.update(1.0)
	if c.flap_deg > 0.05 or c.slat_deg < 1.3:
		return "full extension starts with slats: flap %.2f slat %.2f" % [c.flap_deg, c.slat_deg]
	var saw := false
	for _i in 40:
		var before: float = c.flap_deg
		c.update(1.0)
		if c.flap_deg > 0.05 and c.slat_deg < 25.0:
			return "flaps moved before slats were within 2 deg: flap %.2f slat %.2f" % [c.flap_deg, c.slat_deg]
		if c.slat_deg >= 25.0 and c.flap_deg > before + 0.5:
			saw = true
			break
	if not saw:
		return "flaps never followed the slats: flap %.2f slat %.2f" % [c.flap_deg, c.slat_deg]
	c.snap_flaps()
	c.flap_cmd = 0
	c.update(1.0)
	if c.slat_deg < 26.9 or c.flap_deg > 34.0:
		return "retraction starts with flaps: flap %.2f slat %.2f" % [c.flap_deg, c.slat_deg]
	return ""


## A320-1: each surface moves at its own hydraulic rate (flaps GREEN + YELLOW, slats GREEN + BLUE; half speed on one
## system). With GREEN and YELLOW lost the flaps stay put and the slats still extend, at half speed, without waiting for them.
func test_flaps_and_slats_on_their_own_hydraulics() -> String:
	var c := _controls()
	c.flap_cmd = 1
	c.update(2.0)
	var full_rate: float = c.slat_deg
	c = _controls()
	c.slat_rate_factor = 0.5
	c.flap_cmd = 1
	c.update(2.0)
	if absf(c.slat_deg - 0.5 * full_rate) > 0.05:
		return "slats on one system: %.2f deg in 2 s, want half of %.2f" % [c.slat_deg, full_rate]
	c = _controls()
	c.flap_rate_factor = 0.0
	c.slat_rate_factor = 0.5
	c.flap_cmd = 5
	for _i in 120:
		c.update(1.0)
	if c.flap_deg > 0.01 or c.slat_deg < 26.9:
		return "GREEN + YELLOW lost, full flap selected: flap %.2f (want 0), slat %.2f (want full)" % [c.flap_deg, c.slat_deg]
	if not c.flap_motor_running and c.slat_deg < 26.9:
		return "the slats stopped with the flaps"
	return ""


func test_fbw_still_commands_ground_spoilers() -> String:
	B.new()._reset_props()
	var f := FDM.new(B.new()._def())
	f.set_on_ground(0.0, 0.0, 0.0)
	f.fcs.airborne = false
	f.fcs.ground_speed = 40.0
	f.fcs.thrust_idle = true
	f.fcs.law.update(0.02, f)
	var c: AirlinerControls = f.fcs
	if not c.ground_spoilers or c.spoiler_cmd[0] < 49.0:
		return "normal law left ground spoilers at %.1f" % c.spoiler_cmd[0]
	var d: Dictionary = JSON.parse_string(JSON.stringify(Situation.capture_fdm(f)))
	var g := FDM.new(B.new()._def())
	Situation.apply_fdm(g, d)
	return "" if g.fcs.ground_spoilers else "saved latch was lost"


## FCOM: CONF FULL, a thrust lever above MCT or alpha protection pull the speedbrake in; it stays in until the cause has
## gone and the lever is back at RET. Ground spoilers still deploy in CONF FULL.
func test_speedbrake_inhibition() -> String:
	var c := _controls()
	c.airborne = true
	c.thrust_idle = true
	c.speedbrake_cmd = 1.0
	c._direct()
	if c.spoiler_cmd[2] < 39.0:  # panel 3 at full lever: 40 deg
		return "lever full out, CONF 0: speedbrake panel at %.1f" % c.spoiler_cmd[2]
	for cause in ["flaps", "thrust", "alpha"]:
		c.flap_cmd = 5 if cause == "flaps" else 3
		c.thrust_lever.fill(1.0 if cause == "thrust" else 0.556)
		c.alpha_prot = cause == "alpha"
		c._direct()
		if c.spoiler_cmd[2] > 0.1 or not c.speedbrake_inhibited:
			return "%s: speedbrake not inhibited (panel %.1f)" % [cause, c.spoiler_cmd[2]]
		c.flap_cmd = 3
		c.thrust_lever.fill(0.556)
		c.alpha_prot = false
		c._direct()
		if c.spoiler_cmd[2] > 0.1:
			return "%s gone, lever still out: the panels came back out without a lever reset" % cause
		c.speedbrake_cmd = 0.0
		c._direct()
		c.speedbrake_cmd = 1.0
		c._direct()
		if c.speedbrake_inhibited or c.spoiler_cmd[2] < 39.0:
			return "%s: lever reset did not release the inhibition (panel %.1f)" % [cause, c.spoiler_cmd[2]]
	c.thrust_lever.fill(0.778)
	c._direct()
	if c.spoiler_cmd[2] < 39.0:
		return "levers at MCT must not inhibit"
	c.flap_cmd = 5
	c._direct()
	var f := A.new()._fdm()
	f.fcs.flap_cmd = 5
	f.fcs.speedbrake_cmd = 1.0
	f.fcs._direct()
	var d: Dictionary = JSON.parse_string(JSON.stringify(Situation.capture_fdm(f)))
	var g := FDM.new(B.new()._def())
	Situation.apply_fdm(g, d)
	if not g.fcs.speedbrake_inhibited:
		return "saved inhibition latch was lost"
	c.airborne = false
	c.ground_speed = 40.0
	c._direct()
	if not c.ground_spoilers or c.spoiler_cmd[2] < 49.0 or c.spoiler_cmd[0] < 49.0:
		return "CONF FULL must not inhibit the ground spoilers: %s" % [c.spoiler_cmd]
	return ""


## The speedbrake panels (2, 3, 4) at full lever: 20, 40, 40 deg by hand, no more than 12.5, 25, 25 with the autopilot engaged;
## half lever 10, 20, 20 either way. Before: 50 deg on all three, autopilot or not (the ground spoiler angle).
func test_speedbrake_angles_by_hand_and_under_the_autopilot() -> String:
	var c := _controls()
	c.airborne = true
	c.thrust_idle = true
	var got := {}
	for case in [["full", 1.0, false], ["full AP", 1.0, true], ["half AP", 0.5, true]]:
		c.speedbrake_cmd = case[1]
		c.ap_engaged = case[2]
		c._direct()
		got[case[0]] = [c.spoiler_cmd[1], c.spoiler_cmd[2], c.spoiler_cmd[3], c.spoiler_cmd[0], c.spoiler_cmd[4]]
	var want := {"full": [20.0, 40.0, 40.0, 0.0, 0.0], "full AP": [12.5, 25.0, 25.0, 0.0, 0.0], "half AP": [10.0, 20.0, 20.0, 0.0, 0.0]}
	for k in want:
		for j in 5:
			if absf(float(got[k][j]) - want[k][j]) > 0.01:
				return "%s: panels 2, 3, 4, 1, 5 at %s deg, want %s" % [k, got[k], want[k]]
	return ""


func _controls() -> AirlinerControls:
	return A.new()._fdm().fcs
