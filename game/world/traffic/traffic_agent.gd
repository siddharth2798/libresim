class_name TrafficAgent
extends RefCounted
## One light aircraft of the circuit traffic: a point that follows lines with sensible speeds, heights, bank and pitch (no
## flight model). Everything is in the runway's frame (CircuitPath): x, y in metres, up = wheels above the field level.
## When it may use the runway, turn base or land is asked from the TrafficField. Phases:
##   parked -> taxi_out -> hold -> lineup -> takeoff -> circuit -> (touch and go: takeoff | rollout -> taxi_in -> parked)
##   back_off: from lineup back to the hold, when the player has been on the runway for BLOCKED_S
##   join: arrives from 6 km out, above the circuit, onto downwind
##   leave: flies straight out of the area (its time is up, the weather, an emergency at the field, a changed runway)

const TAXI := 7.0       # m/s
const LIFT_OFF := 29.0  # 56 kt
const ACCEL := 1.2
const CLIMB := 3.6      # m/s, 700 ft/min
const SIDE := -120.0    # a go-around flies to the right of the runway (the dead side)
const CLEAR_Y := 40.0  # m from the centreline: the runway is vacated
const MAX_EXT := 4500.0 # m of extended downwind before it gives up and leaves
const BLOCKED_S := 8.0  # s with the player on the runway before one lining up goes back to the hold

var id := 0
var phase := "parked"
var x := 0.0
var y := 0.0
var up := 0.0
var th := 0.0           # heading, rad to the left of the runway direction
var bank := 0.0         # rad, + = left wing down
var pitch := 0.0
var v := 0.0
var s := 0.0            # along the circuit, or along the taxi line
var ext := 0.0
var side := 0.0         # offset to the left of the line
var laps := 1           # circuits before it stops or leaves
var timer := 0.0
var going_around := false
var leaving := false
var out: PackedVector2Array  # stand -> holding point
var back: PackedVector2Array # runway exit -> stand
var enter: PackedVector2Array  # holding point -> lined up
var away: PackedVector2Array   # back_off: where it was -> holding point
var stand_th := 0.0
# the state one tick ago, for drawing between ticks
var px := 0.0
var py := 0.0
var pup := 0.0
var pth := 0.0


func airborne() -> bool:
	return phase in ["circuit", "join", "leave"]


func path_leg(f: TrafficField) -> String:
	if phase == "circuit":
		return f.path.leg(s)
	return "rollout" if phase in ["taxi_in", "back_off"] and on_runway() else phase


## On the runway (or about to be): nobody else may land or take off.
func on_runway() -> bool:
	return phase in ["lineup", "takeoff", "rollout"] or phase in ["taxi_in", "back_off"] and absf(y) < CLEAR_Y


## Its way to the stand turns round on the runway and goes back along it (TrafficPlan._same_way).
func backtracks() -> bool:
	return back.size() > 5 and absf(back[5].y) < 10.0 and back[5].x < back[0].x - 50.0


## Seconds to the threshold, 1e9 when it is not going to land.
func eta(p: CircuitPath) -> float:
	return (p.total(ext) - s) / 36.0 if phase == "circuit" and not going_around else 1e9


## This is now the pose of the last tick.
func keep() -> void:
	px = x
	py = y
	pup = up
	pth = th


func step(h: float, f: TrafficField) -> void:
	keep()
	match phase:
		"parked":
			timer -= h
			th = _turn(th, stand_th, h * 0.3)
			if timer <= 0.0 and not leaving and out.size() > 1 and f.ground_free(self):
				_go("taxi_out")
		"taxi_out":
			if _taxi(out, h, f):
				_go("hold")
		"hold":
			v = 0.0
			timer = 0.0
			if f.may_enter(self):
				_go("lineup")
		"back_off":
			if _taxi(away, h, f):
				_go("hold")
		"lineup":
			timer = timer + h if f.player_on_runway() else 0.0
			if timer > BLOCKED_S:  # neither would ever move, and the runway would stay occupied
				away = _way_back(enter, s)
				_go("back_off")
			elif _taxi(enter, h, f):
				th = _turn(th, 0.0, h * 0.5)
				if absf(th) < 0.02 and f.may_roll(self):
					phase = "takeoff"
					v = 0.0
					timer = 0.0
					side = 0.0
		"takeoff":
			timer -= h  # a touch and go rolls and slows for a few seconds first
			v = move_toward(v, LIFT_OFF - 3.0, 2.0 * h) if timer > 0.0 else v + ACCEL * h
			x += v * h
			y = move_toward(y, 0.0, h)
			th = 0.0
			up = f.ground(x, y)
			if v >= LIFT_OFF and timer <= 0.0:
				phase = "circuit"
				s = x
				ext = 0.0
		"circuit":
			_fly(h, f)
		"rollout":
			var exit := back[0].x
			v = maxf(v - 1.5 * h, minf(8.0, 3.0 + maxf(exit - x, 0.0) * 0.1))
			x += v * h
			up = f.ground(x, y)
			if x >= exit:
				_go("taxi_in")
		"taxi_in":
			if _taxi(back, h, f):
				phase = "parked"
				timer = 90.0 + float(id * 37 % 120)
		"leave":
			v = move_toward(v, 46.0, h)
			x += cos(th) * v * h
			y += sin(th) * v * h
			up = move_toward(up, f.avoid(self, f.out_up), 5.0 * h)
		"join":
			_join(h, f)
	var climb := (up - pup) / maxf(v * h, 0.01) if airborne() else 0.0
	pitch = lerpf(pitch, clampf(climb, -0.08, 0.12) + (0.03 if airborne() else 0.0), minf(h * 2.0, 1.0))
	if not phase in ["circuit", "join"]:
		bank = lerpf(bank, 0.0, minf(h * 2.0, 1.0))


func _go(to: String) -> void:
	phase = to
	s = 0.0  # `side` stays: the next line starts where it is


func _join(h: float, f: TrafficField) -> void:
	v = move_toward(v, 42.0, h)
	s += v * h
	var there := f.path.join(s)
	x = f.path.x
	y = f.path.y
	th = wrapf(f.path.th, -PI, PI)
	bank = lerpf(bank, -atan(v * v / (9.81 * CircuitPath.R)) if f.path.turning else 0.0, minf(h * 1.2, 1.0))
	up = move_toward(up, f.avoid(self, f.out_up), 5.0 * h)
	if there >= 0.0:
		phase = "circuit" if f.gap_at(there, self) and not leaving else "leave"  # no gap: straight on, above the circuit
		s = there


func _fly(h: float, f: TrafficField) -> void:
	var p := f.path
	var leg := p.leg(s)
	var want := 38.0
	if leg == "downwind" and s < p.s_base - 900.0:  # slowed down before the turn to base
		want = 46.0
	elif leg in ["base", "final"]:
		want = 36.0 if leg == "base" else 33.0
	v = move_toward(v, want * f.pace(self), h)
	if leaving and not p.turning and leg in ["upwind", "crosswind", "downwind"] and up > 100.0:
		phase = "leave"
		return
	if s < p.s_base and s + v * h >= p.s_base and not going_around:  # the turn to base: only when it fits in
		if f.must_extend(self):
			ext += s + v * h - p.s_base
			s = p.s_base
			leaving = leaving or ext > MAX_EXT
		else:
			s += v * h
	elif s == p.s_base and f.must_extend(self):
		ext += v * h
		leaving = ext > MAX_EXT
	else:
		s += v * h
	var tot := p.total(ext)
	if not going_around and leg == "final" and (tot - s < 500.0 and up > 3.0 and not f.may_land(self) or f.too_close(self)):
		going_around = true
	if s >= tot and going_around:  # over the runway: a new circuit from the threshold
		s -= tot
		ext = 0.0
	if going_around and leg == "crosswind":
		going_around = false
	side = move_toward(side, SIDE if going_around else 0.0, 6.0 * h)
	p.at(minf(s, tot + p.length) if s >= p.s_final else s, ext)
	x = p.x - side * sin(p.th)
	y = p.y + side * cos(p.th)
	th = wrapf(p.th, -PI, PI)
	bank = lerpf(bank, atan(v * v / (9.81 * CircuitPath.R)) if p.turning else 0.0, minf(h * 1.2, 1.0))
	var level := f.avoid(self, CircuitPath.HEIGHT)
	var pass_by := level != CircuitPath.HEIGHT
	var glide := p.approach_height(s, ext)
	if s >= p.s_down and not going_around and glide < CircuitPath.HEIGHT:
		level = minf(glide, level)
	up = move_toward(up, level, (CLIMB if not pass_by and level > up else 5.0) * h)
	if s >= p.s_final and x > 0.0 and up <= f.ground(x, y) + 0.3:
		_touchdown(tot, f)


func _touchdown(tot: float, f: TrafficField) -> void:
	x = s - tot
	up = f.ground(x, y)
	s = x
	laps -= 1
	if back.size() > 1 and (laps <= 0 or leaving) and x < back[0].x - 200.0 and f.ground_free(self) and not (backtracks() and f.player_near()):
		phase = "rollout"
		side = 0.0
		return
	leaving = leaving or laps <= 0  # nowhere to stop here: the last take-off leaves the circuit
	phase = "takeoff"
	timer = 4.0  # touch and go


## Follow the line at taxi speed; true at its end. Stops for the player, and moves over for one coming the other way.
func _taxi(line: PackedVector2Array, h: float, f: TrafficField) -> bool:
	var total := length(line)
	var give := f.give_way(self)  # x = speed limit, y = offset wanted (to the right, negative)
	v = move_toward(v, minf(minf(TAXI, 1.0 + (total - s) * 0.25), give.x), 2.0 * h)
	s = minf(s + v * h, total)
	side = move_toward(side, give.y, v * 0.5 * h)
	var here := along(line, s)
	var ahead := along(line, minf(s + 6.0, total))
	var behind := along(line, maxf(s - 3.0, 0.0))
	if ahead.distance_squared_to(behind) > 0.01 and v > 0.05:
		th = _turn(th, (ahead - behind).angle(), h * 0.7)
	x = here.x - side * sin(th)
	y = here.y + side * cos(th)
	up = f.ground(x, y)
	return s >= total - 0.05


## The first `d` metres of a line, from their end to its start.
static func _way_back(line: PackedVector2Array, d: float) -> PackedVector2Array:
	var here := along(line, d)
	var l := PackedVector2Array([line[0]])
	var done := 0.0
	for i in range(1, line.size()):
		done += line[i - 1].distance_to(line[i])
		if done >= d:
			break
		l.append(line[i])
	l.append(here)
	l.reverse()
	return l


static func length(line: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, line.size()):
		l += line[i - 1].distance_to(line[i])
	return l


static func along(line: PackedVector2Array, d: float) -> Vector2:
	for i in range(1, line.size()):
		var l := line[i - 1].distance_to(line[i])
		if d <= l:
			return line[i - 1].lerp(line[i], d / maxf(l, 0.001))
		d -= l
	return line[line.size() - 1]


static func _turn(a: float, b: float, most: float) -> float:
	return wrapf(a + clampf(wrapf(b - a, -PI, PI), -most, most), -PI, PI)
