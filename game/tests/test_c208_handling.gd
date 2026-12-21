extends RefCounted
## Cessna 208B Grand Caravan EX handling: roll (FAR 23.157, the same both ways, little adverse yaw), the trim change
## with flap and with power, and the engine's acceleration (FAR 33.73). Sources and estimates: docs/C208-DATA.md
## ("Handling"), tools/33_c208_fdm_data.py and tools/c208_handling.py. Gross 8,807 lb (3,995 kg), CG 37 % MAC.

const KT := 0.514444
const FT := 0.3048
const LB := 0.45359237
const DT := C208Rig.DT
const SPAN_M := 15.88
const W_LB := 8807.0


## Holds a steady 30 deg bank against `dir` (-1 left, the roll then goes right) for 15 s, pitch holding the entry CAS
## (power fixed), then full wheel toward `dir`: the time from 30 deg one side to 30 deg the other, the largest steady
## roll rate as pb/2V, and the largest adverse sideslip in the first 3 s (deg, + = nose away from the roll).
## coordinated: the rudder follows the sideslip; otherwise it stays where the bank hold left it.
static func roll(kias: float, flaps: int, full_power: bool, dir: float, coordinated: bool) -> Dictionary:
	var r := C208Rig.new(C208Rig.MTOW_KG, 0.37, true)  # flap detents 0 / 10 / 20 / 30 (the POH's, where it was flown)
	var f := r.f
	r.airborne(6000.0 * FT, kias, flaps)
	if full_power:
		f.engine.throttle = 1.0
	r.h.mode = "none"
	var phi0 := deg_to_rad(-30.0) * dir
	var st := {"ib": 0.0, "is": 0.0, "ip": 0.0, "cas": f.cas, "t": 0.0, "tc": -1.0, "p": 0.0, "adverse": 0.0}
	r.h.run(15.0, func():
		var e := f.euler()
		st.ib = clampf(st.ib + 1.5 * (phi0 - e.x) * DT, -0.6, 0.6)
		f.fcs.roll = clampf(2.0 * (phi0 - e.x) + st.ib - 0.5 * f.w_b.x, -1.0, 1.0)
		f.fcs.yaw = clampf(2.0 * f.beta - 0.3 * f.w_b.z, -1.0, 1.0)
		st.is = clampf(st.is + (f.cas - st.cas) * DT, -100.0, 100.0)
		var err := clampf(0.03 * (f.cas - st.cas) + 0.006 * st.is, -0.3, 0.35) - e.y
		st.ip = clampf(st.ip + err * DT, -2.0, 2.0)
		f.fcs.pitch = clampf(3.0 * err + 1.5 * st.ip - 0.6 * f.w_b.y, -1.0, 1.0)
		return false)
	var pitch0 := f.fcs.pitch
	var yaw0 := f.fcs.yaw
	r.h.run(12.0, func():
		st.t += DT
		f.fcs.roll = dir
		f.fcs.pitch = pitch0
		f.fcs.yaw = clampf(2.0 * f.beta - 0.3 * f.w_b.z, -1.0, 1.0) if coordinated else yaw0
		if st.tc < 0.0:
			st.p = maxf(st.p, f.w_b.x * dir)
			if f.euler().x * dir > deg_to_rad(30.0):
				st.tc = st.t
		if st.t < 3.0:
			st.adverse = maxf(st.adverse, f.beta * dir)
		return st.tc > 0.0 and st.t > 3.0)
	return {"t": st.tc, "pb2v": st.p * SPAN_M / (2.0 * f.vt), "adverse_deg": rad_to_deg(st.adverse)}


## FAR 23.157 (airplanes over 6,000 lb), from a steady 30 deg bank to 30 deg the other way, both directions: take-off
## flaps (20 deg), max take-off power, 1.2 VS1 (63 KCAS x 1.2 = 76): (W + 500) / 1300 = 7.2 s; approach, full flaps,
## at VREF (78): (W + 2800) / 2200 = 5.3 s (the sim's approach holds level-flight power, more than the rule's 3 deg
## approach). The rudder keeps the roll coordinated.
func test_c208_roll_far23_157() -> String:
	var cases := [["take-off", 76.0, 2, true, (W_LB + 500.0) / 1300.0], ["approach", 78.0, 3, false, (W_LB + 2800.0) / 2200.0]]
	for c in cases:
		for dir in [1.0, -1.0]:
			var res := roll(c[1], c[2], c[3], dir, true)
			print("    %s, %.0f KIAS, %s: 30 to 30 deg in %.2f s (FAR 23.157: %.1f s), pb/2V %.3f" % [
				c[0], c[1], "right" if dir > 0.0 else "left", res.t, c[4], res.pb2v])
			if res.t < 0.0 or res.t > c[4]:
				return "%s roll took %.2f s, FAR 23.157 asks %.1f s" % [c[0], res.t, c[4]]
	return ""


## The same roll rate both ways: the sim's ClDa sees only the left aileron, whose travel is 25 deg up and 16 down (TCDS),
## so a constant ClDa rolled left 1.56 x faster (cruise 0.84 s against 1.21 s, pb/2V 0.17 against 0.11). Cruise
## 140 KIAS, coordinated: within 15 % of each other, and a steady pb/2V of 0.09 to 0.14 (the C172's 0.11; below about
## 0.10 the pilot no longer held the full-flap wings-level stall within 10 deg, tests/test_c208_stalls.gd, FAR 23.201).
func test_c208_roll_same_both_ways() -> String:
	var right := roll(140.0, 0, false, 1.0, true)
	var left := roll(140.0, 0, false, -1.0, true)
	print("    cruise 140 KIAS: right %.2f s (pb/2V %.3f), left %.2f s (pb/2V %.3f)" % [right.t, right.pb2v, left.t, left.pb2v])
	if right.t < 0.0 or left.t < 0.0:
		return "a roll did not reach 30 deg"
	if maxf(right.t, left.t) / minf(right.t, left.t) > 1.15:
		return "right %.2f s and left %.2f s differ by more than 15 %%" % [right.t, left.t]
	for res in [right, left]:
		if res.pb2v < 0.09 or res.pb2v > 0.14:
			return "pb/2V %.3f outside 0.09..0.14" % res.pb2v
	return ""


## Slot-lip spoilers on the up-going aileron's wing yaw the nose into the roll, so the Caravan has "almost no adverse
## yaw with roll input" (AvWeb, Used Aircraft Guide: Cessna Caravan). Full right wheel with the feet still: the sideslip
## away from the roll per unit of steady roll rate (deg per pb/2V; the roll's own yaw, Cnp, grows with it) stays under
## 50 in cruise and 140 on the approach. The C172's aileron yaw gave about 80 and 170.
func test_c208_roll_little_adverse_yaw() -> String:
	for c in [["cruise", 140.0, 0, 50.0], ["approach", 78.0, 3, 140.0]]:
		var res := roll(c[1], c[2], false, 1.0, false)
		var per: float = res.adverse_deg / maxf(res.pb2v, 0.01)
		print("    %s, %.0f KIAS, rudder fixed: adverse sideslip %.1f deg at pb/2V %.3f: %.0f per pb/2V (limit %.0f)" % [
			c[0], c[1], res.adverse_deg, res.pb2v, per, c[3]])
		if per > c[3]:
			return "%s: adverse sideslip %.0f deg per pb/2V, over %.0f" % [c[0], per, c[3]]
	return ""


## Elevator (deg, + trailing edge down) trimmed level at `kcas` with `flaps`.
static func trim_elevator(kcas: float, flaps: int) -> float:
	var r := C208Rig.new(C208Rig.MTOW_KG, 0.37, true)
	r.airborne(5000.0 * FT, kcas, flaps)
	return rad_to_deg(r.f.fcs.elevator)


## "Virtually no pitch change" with flap (AvWeb, Used Aircraft Guide: Cessna Caravan). Trimmed level at 100 KCAS, the
## elevator moves under 1 deg for 10 deg of flap and under 2.5 deg for 20 (the C172-like flap moment took 1.7 and 4.1
## deg nose-down); trimmed at 110 KCAS, flaps 10 hands off changes the pitch under 4.5 deg either way in 16 s (it
## pitched up 8.1 deg and ballooned 214 ft).
func test_c208_flap_trim_change() -> String:
	var e0 := trim_elevator(100.0, 0)
	for c in [[1, 1.0], [2, 2.5]]:
		var d := trim_elevator(100.0, c[0]) - e0
		print("    100 KCAS: trimmed elevator flaps %d - flaps 0 = %+.2f deg (limit %.1f)" % [c[0] * 10, d, c[1]])
		if absf(d) > c[1]:
			return "flaps %d moved the trimmed elevator %.2f deg" % [c[0] * 10, d]
	var r := C208Rig.new(C208Rig.MTOW_KG, 0.37, true)
	var f := r.f
	r.airborne(5000.0 * FT, 110.0, 0)
	r.h.mode = "none"
	var st := {"th0": f.euler().y, "dev": 0.0}
	f.fcs.flap_cmd = 1
	r.h.run(16.0, func():
		st.dev = maxf(st.dev, absf(f.euler().y - st.th0))
		return false)
	print("    110 KCAS, flaps 10 hands off: pitch changed up to %.1f deg in 16 s" % rad_to_deg(st.dev))
	if rad_to_deg(st.dev) > 4.5:
		return "flaps 10 hands off changed the pitch %.1f deg" % rad_to_deg(st.dev)
	return ""


## Average stick (fcs.pitch, + back) holding `kcas` by pitch at a fixed throttle, over the last 10 s of 40.
static func stick_for_speed(kcas: float, flaps: int, throttle: float) -> float:
	var r := C208Rig.new(C208Rig.MTOW_KG, 0.37, true)
	r.airborne(5000.0 * FT, kcas, flaps)
	r.f.engine.throttle = throttle
	r.h.mode = "speed"
	r.h.target_cas = kcas * KT
	var acc := [0.0, 0.0, 0.0]
	r.h.run(40.0, func():
		acc[0] += DT
		if acc[0] > 30.0:
			acc[1] += r.f.fcs.pitch
			acc[2] += 1.0
		return false)
	return acc[1] / acc[2]


## Power changes the pitch trim little: the engine is canted down "to minimize the effects of power changes" (AvWeb).
## At the same CAS, the stick from idle to full power moves under 0.03 of its travel clean and 0.10 with flaps 20.
## The C172 tables scaled only the elevator with the slipstream, and the Caravan's trimmed elevator sits trailing edge
## down, so power pitched the nose down (before: +0.048 clean at 110 KCAS, +0.135 with flaps 20 at 90 KCAS). Full flap
## is not checked: the POH's forward-CG full-flap stall rows bound the full-flap terms (docs/C208-DATA.md "Handling").
func test_c208_power_trim_change_small() -> String:
	for c in [[110.0, 0, 0.03], [90.0, 2, 0.10]]:
		var idle := stick_for_speed(c[0], c[1], 0.0)
		var full := stick_for_speed(c[0], c[1], 1.0)
		print("    %.0f KCAS flaps %d: stick %+.3f at idle, %+.3f at full power (change %+.3f)" % [c[0], c[1] * 10, idle, full, full - idle])
		if absf(full - idle) > c[2]:
			return "%.0f KCAS flaps %d: full power moved the stick %+.3f from idle (want within %.2f)" % [c[0], c[1] * 10, full - idle, c[2]]
	return ""


## The PT6A-140 from flight idle (condition lever HIGH IDLE, as the POH's before-landing checklist sets it, 85 KCAS,
## full flap) to 95 % of take-off torque 2,397 ft-lb: FAR 33.73(b) asks 5 s or less; a PT6 takes 3 to 5 s (Texas
## Turbines). The sim: about 4.8 s (from LOW IDLE, a ground setting, 5.1 s). A guard, unchanged by the handling work.
func test_c208_spool_up_time() -> String:
	var r := C208Rig.new()
	r.airborne(3000.0 * FT, 85.0, 2)  # FULL
	r.h.mode = "speed"
	r.h.target_cas = 85.0 * KT
	r.engine().condition = 2.0
	r.f.engine.throttle = 0.0
	r.h.run(20.0)
	r.f.engine.throttle = 1.0
	var st := [0.0, -1.0]
	r.h.run(10.0, func():
		st[0] += DT
		if r.torque_ftlb() > 0.95 * 2397.0:
			st[1] = st[0]
			return true
		return false)
	print("    flight idle to 95 %% torque in %.2f s (FAR 33.73(b): 5 s; PT6 3..5 s)" % st[1])
	if st[1] < 2.5 or st[1] > 5.0:
		return "95 %% torque in %.2f s (want 2.5..5)" % st[1]
	return ""
