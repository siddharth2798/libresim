class_name TrafficField
extends RefCounted
## The circuit traffic of one airport: the runway in use, its circuit, the aircraft, and the rules between them and the
## player (pure logic, no nodes; world/traffic/circuit_traffic.gd feeds and draws it). The player always comes first:
##  - nobody enters or lands on the runway while the player is on it, has it (line-up or take-off clearance), or is within
##    90 s of landing; one on final goes around on the dead side, one on downwind extends, one lining up goes back to the hold;
##  - on the ground they stop for the player and move over for a player coming the other way;
##  - in the air they pass at least 100 m above or below;
##  - while an emergency is declared (/atc/emergency) all of them leave the circuit and the ground ones hold.
## Among themselves: one on the runway at a time, 1500 m apart in the circuit, one taxiing at a time.

const GAP := 1500.0          # m along the circuit
const FINAL_S := 90.0        # s: a player this close to landing owns the runway
const AVOID_S := 32.0        # s before they would meet: height is changed at 5 m/s
const STOP_S := 240.0        # s before one lands to stop here: nobody leaves a stand any more
const DEPART_S := 65.0      # s to the threshold of the next arrival that still lets one depart

var path: CircuitPath
var ident := ""
var half_w := 20.0           # half the runway width
var out_up := CircuitPath.HEIGHT * 1.5  # height for joining and leaving: clear of the ground out there (TrafficSite)
var height := Callable()     # (x, y) -> m above the field level; not set = flat
var agents: Array[TrafficAgent] = []
var closed := false          # weather, a changed runway, the option: everybody leaves, nobody departs
# the player, in the runway frame
var on := false              # known
var p_x := 0.0
var p_y := 0.0
var p_up := 0.0
var p_th := 0.0
var p_gs := 0.0
var p_wow := true
var p_half := 6.0            # half the wing span
var p_claim := false         # line-up or take-off clearance (a landing player is judged by position: player_on_final)
var emergency := false


func step(h: float) -> void:
	for a in agents:
		if (closed or emergency) and a.airborne():
			a.leaving = true
		a.step(h, self)


func ground(x: float, y: float) -> float:
	return float(height.call(x, y)) if height.is_valid() else 0.0


# ---- the player ----

func player_on_runway() -> bool:
	return on and absf(p_y) < half_w + 15.0 and p_x > -100.0 and p_x < path.length + 100.0 and (p_wow or p_up < 30.0)


## The player is on the approach and `within` seconds from the threshold.
func player_on_final(within: float) -> bool:
	return on and not p_wow and p_x < 0.0 and absf(p_y) < 500.0 and p_up < 600.0 and absf(wrapf(p_th, -PI, PI)) < 0.7 \
		and -p_x / maxf(p_gs, 25.0) < within


## The player flies the circuit ahead of `a` (on base or final, or further along downwind): `a` is behind in the sequence.
func player_ahead(a: TrafficAgent) -> bool:
	return on and not p_wow and p_up < 450.0 and p_x > -6000.0 and p_x < 500.0 and p_y > -300.0 and p_y < 1900.0 \
		and (p_y < 1000.0 or p_x < a.x)


## The player flies low near the field and may land soon: nobody blocks the runway for a minute by backtracking.
func player_near() -> bool:
	return on and not p_wow and p_up < 600.0 and Vector2(p_x, p_y).length() < 8000.0


func player_owns() -> bool:
	return emergency or p_claim or player_on_runway() or player_on_final(FINAL_S)


# ---- the runway ----

func on_runway(except: TrafficAgent = null) -> bool:
	for a in agents:
		if a != except and (a.on_runway() or a.phase == "circuit" and a.up < 25.0 and a.x > -150.0 and a.x < path.length):
			return true
	return false


func may_enter(a: TrafficAgent) -> bool:
	var back := maxf(TrafficAgent.length(a.enter) - 150.0, 0.0) / TrafficAgent.TAXI  # s more on the runway when it backtracks
	if closed or player_owns() or back > 0.0 and player_near() or on_runway(a):
		return false
	for b in agents:
		if b != a and (b.eta(path) < DEPART_S + back or b.phase == "circuit" and b.s < 1500.0):
			return false
	return true


func may_roll(a: TrafficAgent) -> bool:
	return not player_on_runway() and not on_runway(a)


func may_land(a: TrafficAgent) -> bool:
	return not emergency and not player_on_runway() and not p_claim and not on_runway(a) \
		and not (player_on_final(FINAL_S) and p_x > a.x)


## Stay on downwind: the player or another aircraft is still ahead. Not for a player who sits on the runway (a flight can
## start there): the approach is flown and ends in a go-around.
func must_extend(a: TrafficAgent) -> bool:
	if player_on_final(FINAL_S) or player_ahead(a):
		return true
	for b in agents:
		if b != a and b.phase == "circuit" and b.s > a.s and (path.total(b.ext) - b.s) + GAP > path.total(a.ext) - a.s:
			return true
	return false


## Is there room in the circuit at `s`?
func gap_at(s: float, a: TrafficAgent = null) -> bool:
	return agents.all(func(b): return b == a or b.phase != "circuit" or absf(b.s - s) > GAP)


## Speed factor: a little slower behind another one in the circuit.
func pace(a: TrafficAgent) -> float:
	for b in agents:
		if b != a and b.phase == "circuit" and b.s > a.s and b.s - a.s < GAP:
			return 0.88
	return 1.0


# ---- keeping clear of the player ----

## The height to fly: `level`, or 130 m above or below the player while the two are close or about to meet.
func avoid(a: TrafficAgent, level: float) -> float:
	if not on or p_wow or absf(level - p_up) > 130.0:
		return level
	var dx := p_x - a.x
	var dy := p_y - a.y
	var d := sqrt(dx * dx + dy * dy)
	var closing := (dx * (a.v * cos(a.th) - p_gs * cos(p_th)) + dy * (a.v * sin(a.th) - p_gs * sin(p_th))) / maxf(d, 1.0)
	if d > 600.0 and d > closing * AVOID_S:
		return level
	return p_up + 130.0 if a.up >= p_up else p_up - 130.0


## On final with the player within 350 m: go around.
func too_close(a: TrafficAgent) -> bool:
	return on and not p_wow and absf(a.x - p_x) < 350.0 and absf(a.y - p_y) < 350.0 and absf(a.up - p_up) < 60.0


## Taxiing: x = the speed allowed (m/s), y = the offset to the right (negative) that clears a player coming the other way.
func give_way(a: TrafficAgent) -> Vector2:
	if emergency and a.phase == "taxi_out":
		return Vector2.ZERO
	if not on or not p_wow or a.phase == "back_off":  # that one must clear the runway, even right beside the player
		return Vector2(1e3, 0.0)
	var dx := p_x - a.x
	var dy := p_y - a.y
	var ahead := dx * cos(a.th) + dy * sin(a.th)
	var left := -dx * sin(a.th) + dy * cos(a.th)
	var clear := p_half + 9.0
	if ahead < -clear or ahead > 160.0 or absf(left) > 60.0:
		return Vector2(1e3, 0.0)
	var meeting := p_gs > 1.0 and cos(p_th - a.th) < -0.5
	if ahead > -5.0 and ahead < 25.0 + p_half and absf(left) < clear - 1.0:
		return Vector2(0.0, a.side)
	return Vector2(4.0 if meeting else 1e3, -clear if meeting else 0.0)


## One aircraft taxis at a time (they share the taxiways); one that will stop here counts.
func ground_free(a: TrafficAgent) -> bool:
	if emergency or closed and a.phase == "parked":
		return false
	for b in agents:
		if b != a and b.phase in ["taxi_out", "hold", "lineup", "back_off", "rollout", "taxi_in"]:
			return false
		if b != a and a.phase == "parked" and b.laps <= 1 and b.back.size() > 1 and b.eta(path) < STOP_S:
			return false
	return true


# ---- for the radio ----

## Is the runway occupied by traffic (/atc/rwy_busy)?
func busy() -> bool:
	return on_runway()
