class_name Gfc700Lateral
extends RefCounted
## Lateral guidance of the GFC 700 (pure logic, no Props): the bank the flight director commands, rad (+ right).
##   ROL  roll hold: wings level below 6 deg of bank when engaged, the bank held from 6 to 22 deg, 22 deg beyond (bank_ref)
##   HDG  the heading bug, shortest turn
##   GPS / VOR / LOC  track the CDI source: desired track = course - K x cross-track (clamped intercept angle), so a cross wind
##        is flown out; BC the localizer back course (the same line flown the other way)
##   GA / LVL  wings level
## Commanded bank is limited to the standard-rate bank (3 deg/s turn) and at most 25 deg (LO BNK: half), slewed at 5 deg/s.
## capture(): true when the turn onto an armed course should start now (the lead from the turn radius and the intercept angle).
## Sources: docs/C208-AUTOPILOT.md (ROL table, 3 deg/s limit: Garmin 190-00748-00 Rev. C p. 15).

const BANK_MAX := deg_to_rad(24.0)  # commanded; the roll-in overshoots by about 1 deg, so the aircraft stays within 25
const ROL_MAX := deg_to_rad(22.0)
const ROL_LEVEL := deg_to_rad(6.0)
const STD_RATE := deg_to_rad(3.0)  # rad/s
const BANK_RATE := deg_to_rad(5.0)  # rad/s slew of the command
const K_HDG := 1.5  # bank per heading error
const K_TRK := 1.5  # bank per track error
## Intercept angle per metre of cross-track error and the largest intercept, per source.
const K_XTK := {"GPS": deg_to_rad(45.0) / 1852.0, "VOR": deg_to_rad(45.0) / 1852.0, "LOC": 0.0012, "BC": 0.0012}
const XTK_MAX := {"GPS": deg_to_rad(45.0), "VOR": deg_to_rad(45.0), "LOC": deg_to_rad(30.0), "BC": deg_to_rad(30.0)}
const CAPTURE_BANK := deg_to_rad(18.0)  # bank assumed for the capture lead
const NAV_MODES := ["GPS", "VOR", "VAPP", "LOC", "BC"]

var bank_cmd := 0.0
var bank_ref := 0.0  # ROL: the bank held


func reset(roll: float) -> void:
	bank_cmd = roll
	sync_rol(roll)


## ROL entered: level the wings below 6 deg, hold up to 22 deg, limit to 22 beyond.
func sync_rol(roll: float) -> void:
	bank_ref = 0.0 if absf(roll) < ROL_LEVEL else clampf(roll, -ROL_MAX, ROL_MAX)


## Largest bank commanded now: standard rate at this true airspeed, at most 25 deg (LO BNK: half).
static func limit(tas: float, lo_bank: bool) -> float:
	var std := atan(maxf(tas, 30.0) * STD_RATE / Gfc700Inputs.G)
	var lim := minf(std - deg_to_rad(1.0), BANK_MAX)
	return lim * 0.5 if lo_bank else lim


func update(i: Gfc700Inputs, mode: String, lo_bank: bool) -> float:
	var lim := limit(i.tas, lo_bank)
	var target := 0.0
	match mode:
		"ROL":
			target = clampf(bank_ref, -ROL_MAX, ROL_MAX)
			lim = maxf(lim, absf(target))
		"HDG":
			target = K_HDG * wrapf(i.hdg_bug - i.heading, -PI, PI)
		"GPS", "VOR", "VAPP", "LOC", "BC":
			target = K_TRK * wrapf(desired_track(i.nav, mode, i.track) - i.track, -PI, PI) if not i.nav.is_empty() else 0.0
	target = clampf(target, -lim, lim)
	bank_cmd += clampf(target - bank_cmd, -BANK_RATE * i.dt, BANK_RATE * i.dt)
	return bank_cmd


## Course of `nav` as flown in `mode` (BC: the reverse) and the cross-track error from it (+ right).
static func course_xtk(nav: Dictionary, mode: String) -> Vector2:
	if mode == "BC":
		return Vector2(wrapf(float(nav.course) + PI, -PI, PI), -float(nav.xtk))
	return Vector2(float(nav.course), float(nav.xtk))


static func desired_track(nav: Dictionary, mode: String, track: float) -> float:
	if nav.is_empty():
		return track
	var cx := course_xtk(nav, mode)
	if nav.kind == "GPS" and float(nav.dist) < 1500.0:  # about to sequence: fly at the waypoint
		return cx.x - asin(clampf(cx.y / maxf(float(nav.dist), 1.0), -1.0, 1.0))
	var k: float = K_XTK.get(mode, K_XTK.GPS)
	var m: float = XTK_MAX.get(mode, XTK_MAX.GPS)
	return cx.x - clampf(k * cx.y, -m, m)


## The armed course (mode GPS / VOR / LOC / BC) should be captured now.
static func capture(i: Gfc700Inputs, mode: String) -> bool:
	if i.nav.is_empty():
		return false
	var cx := course_xtk(i.nav, mode)
	var th := wrapf(i.track - cx.x, -PI, PI)
	if absf(th) > deg_to_rad(105.0):
		return false
	var y := cx.y
	var v := maxf(i.gs_mps, 30.0)
	var lead := v * v / (Gfc700Inputs.G * tan(CAPTURE_BANK)) * (1.0 - cos(th)) * 1.2 + 30.0
	var near := 90.0 if mode in ["LOC", "BC"] else 250.0
	return absf(y) < near or (y * th < 0.0 and absf(y) <= lead)
