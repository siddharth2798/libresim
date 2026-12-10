class_name Gfc700Vertical
extends RefCounted
## Vertical guidance of the GFC 700 (pure logic, no Props): the pitch attitude the flight director commands, rad (+ nose up).
##   PIT   pitch hold (pitch_ref, -15..+20 deg, NOSE UP / DN 0.5 deg)
##   VS    vertical speed (vs_ref, -3,000..+1,500 ft/min, 100 ft/min steps)
##   FLC   speed by pitch (ias_ref, 70..175 KIAS, 1 kt): the pilot sets the power; it never climbs away from a selected altitude below
##         (or descends away from one above)
##   ALT   altitude hold (alt_ref); ALTS selected altitude capture: an exponential approach from the vertical speed at capture
##   GS    the ILS glide path: the path's sink rate plus a correction for the height off the path
##   GA    go around: a fixed 7.5 deg nose up; LVL: vertical speed zero
## Path modes (VS, ALT, ALTS, GS, LVL) fly a vertical speed through one loop: pitch = base + Kp x path-angle error, base integrates
## the error (so trim and power changes are flown out). The command is slewed at 3 deg/s and limited to -15..+20 deg.

const PITCH_MIN := deg_to_rad(-15.0)
const PITCH_MAX := deg_to_rad(20.0)
const PITCH_RATE := deg_to_rad(3.0)
const GA_PITCH := deg_to_rad(7.5)
const VS_MIN := -3000.0 * Units.FPM
const VS_MAX := 1500.0 * Units.FPM
const IAS_MIN := 70.0 * Units.KT
const IAS_MAX := 175.0 * Units.KT
const K_ALT := 0.12  # 1/s: ALT hold, vertical speed per metre off
const K_CAP := 0.1  # 1/s: ALTS capture
const ALT_VS_MAX := 1000.0 * Units.FPM
const K_GS := 0.15  # 1/s: glide path, sink per metre above
const KP_PATH := 1.2  # rad of pitch per rad of path-angle error
const KI_PATH := 0.35  # 1/s
const KP_SPD := 0.012  # rad of pitch per m/s too fast
const KI_SPD := 0.004  # rad/s per m/s
const KD_SPD := 0.03  # rad per m/s/s of acceleration

var pitch_ref := 0.0
var vs_ref := 0.0  # m/s
var ias_ref := 0.0  # m/s (CAS)
var alt_ref := 0.0  # m
var vs_cap := 0.0  # vertical speed when ALTS captured
var pitch_cmd := 0.0
var _base := 0.0
var _cas_prev := -1.0
var _cas_dot := 0.0


## A new mode (or the AP / FD came on): the loops start from the present attitude, so the change is bumpless.
func sync(i: Gfc700Inputs) -> void:
	_base = i.pitch
	pitch_cmd = i.pitch


func set_pitch_ref(v: float) -> void:
	pitch_ref = clampf(v, PITCH_MIN, PITCH_MAX)


func set_vs_ref(v: float) -> void:
	vs_ref = clampf(v, VS_MIN, VS_MAX)


func set_ias_ref(v: float) -> void:
	ias_ref = clampf(v, IAS_MIN, IAS_MAX)


func update(i: Gfc700Inputs, mode: String) -> float:
	var target := pitch_cmd
	_speed_rate(i)
	match mode:
		"PIT":
			target = pitch_ref
			_base = i.pitch
		"GA":
			target = GA_PITCH
			_base = i.pitch
		"FLC":
			target = _flc(i)
		"VS", "ALT", "ALTS", "GS", "LVL":
			target = _path(i, vs_command(i, mode))
	target = clampf(target, PITCH_MIN, PITCH_MAX)
	pitch_cmd += clampf(target - pitch_cmd, -PITCH_RATE * i.dt, PITCH_RATE * i.dt)
	return pitch_cmd


## The vertical speed a path mode flies now (m/s).
func vs_command(i: Gfc700Inputs, mode: String) -> float:
	match mode:
		"VS":
			return vs_ref
		"ALT":
			return clampf(K_ALT * (alt_ref - i.alt), -ALT_VS_MAX, ALT_VS_MAX)
		"ALTS":
			var lim := maxf(absf(vs_cap), 1.0)
			return clampf(K_CAP * (i.alt_sel - i.alt), -lim, lim)
		"GS":
			if i.nav.is_empty() or not i.nav.has("gs_err"):
				return i.vs
			var nominal: float = -i.gs_mps * tan(float(i.nav.gs_rad))
			return clampf(nominal - K_GS * float(i.nav.gs_err), nominal * 2.0 - 1.0, 1.0)
	return 0.0


## Pitch for a vertical speed: base + Kp x error, base integrates the error.
func _path(i: Gfc700Inputs, vs_cmd: float) -> float:
	var v := maxf(i.tas, 25.0)
	var err := (vs_cmd - i.vs) / v
	_base = clampf(_base + KI_PATH * err * i.dt, PITCH_MIN, PITCH_MAX)
	return _base + KP_PATH * err


## Speed by pitch: too fast = nose up. Never away from the selected altitude.
func _flc(i: Gfc700Inputs) -> float:
	var e := i.cas - ias_ref
	_base += (KI_SPD * e) * i.dt
	var lo := PITCH_MIN
	var hi := PITCH_MAX
	if i.alt_sel > i.alt + 15.0:
		lo = i.alpha  # level flight path at least (no descent while climbing to the selection)
	elif i.alt_sel < i.alt - 15.0:
		hi = i.alpha
	_base = clampf(_base, lo - 0.05, hi + 0.05)
	return clampf(_base + KP_SPD * e + KD_SPD * _cas_dot, lo, hi)


func _speed_rate(i: Gfc700Inputs) -> void:
	if _cas_prev >= 0.0 and i.dt > 0.0:
		_cas_dot = lerpf(_cas_dot, (i.cas - _cas_prev) / i.dt, clampf(i.dt / 0.8, 0.0, 1.0))
	_cas_prev = i.cas


func save_state() -> Dictionary:
	return {"pitch_ref": pitch_ref, "vs_ref": vs_ref, "ias_ref": ias_ref, "alt_ref": alt_ref, "vs_cap": vs_cap}


func load_state(d: Dictionary) -> void:
	pitch_ref = float(d.get("pitch_ref", 0.0))
	vs_ref = float(d.get("vs_ref", 0.0))
	ias_ref = float(d.get("ias_ref", 0.0))
	alt_ref = float(d.get("alt_ref", 0.0))
	vs_cap = float(d.get("vs_cap", 0.0))
