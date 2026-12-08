class_name LogbookRecorder
extends Node
## The pilot's logbook entry of a flight (docs/USAGE.md "Logbook"): a node of the flight scene that watches the aircraft four times a
## second (a LogbookTracker over Props, nothing in the 120 Hz loop) and writes ONE line to the current pilot's logbook when the
## flight ends. It does not depend on the flight log. A flight ends when:
##   - the player leaves the flight (to the menu, the next lesson: _exit_tree), quits (GameQuit calls finish) or closes the window;
##   - F5 / Try again / Restart flight start a new attempt: the attempt that ends is logged (restart()), the new one begins.
## One section is logged once (`_done` / a fresh tracker after restart()); a session with nothing in it (LogbookTracker.is_tiny) is
## not logged. Nothing is written in a run that must not touch the player's files (Session.interactive(), core/save_guard.gd).

const TICK_HZ := 4.0  # docs/USAGE.md "Tick rates"
const NEAR_M := 10000.0  # a landing farther than this from every airport is "to" nowhere

var logbook: Logbook  # tests give their own; null = the current pilot's, written only in an interactive run
var fdm_node: FdmNode
var tracker := LogbookTracker.new()
var written := 0  # tests: lines this node wrote
var last_entry := {}
var _tick := TickRate.new(TICK_HZ)
var _done := false
var _logged := false  # this attempt has its line
var _begun := {}  # what the attempt was when it started: date, aircraft, from, mode, id
var _obs := {}


func _ready() -> void:
	add_to_group("logbook")
	if fdm_node == null and get_parent() != null:
		fdm_node = get_parent().get_node_or_null("Fdm") as FdmNode
	_begin()


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## One look, `h` seconds after the last (not while paused or in a replay).
func update(h: float) -> void:
	if _done or (fdm_node != null and (fdm_node.paused or fdm_node.replaying)):
		return
	_obs.wow = Props.get_b("fdm/wow")
	_obs.agl = Props.get_f("fdm/agl_m")
	_obs.gs = Props.get_f("fdm/groundspeed_mps")
	_obs.vs = Props.get_f("fdm/vs_mps")
	_obs.crashed = Props.get_b("damage/crashed")
	_obs.td = Props.get_v("damage/last_touchdown", {})
	_obs.pos = Props.get_v("fdm/position_enu", Vector3.ZERO)
	tracker.observe(h, _obs)


func _begin() -> void:
	var s: Dictionary = Session.setup
	_begun = {"date": Time.get_datetime_string_from_system(false, false).left(16), "aircraft": str(s.get("aircraft", AircraftDef.DEFAULT_ID)),
		"from": "" if str(s.get("start", "")) == "air" else str(s.get("airport", "")),
		"mode": "free" if Session.training == "" else Session.mode, "id": Session.training}


## F5, Try again, Restart flight: the attempt that was flying is logged, a new one begins.
func restart() -> void:
	if _done:
		return
	commit()
	tracker = LogbookTracker.new()
	_logged = false
	_tick.due_now()
	_begin()


## The flight is over (left, quit, window closed): log it, once.
func finish(_why := "left") -> void:
	if _done:
		return
	_done = true
	commit()


## Write the line of the attempt so far, unless it was tiny or already written. True when a line was written.
func commit() -> bool:
	if _logged or tracker.is_tiny():
		return false
	_logged = true  # one line per attempt, whichever way it ends
	var e := LogbookEntry.build(tracker, _context())
	var b := logbook if logbook != null else _own_book()
	if not b.append(e):
		return false
	written += 1
	last_entry = e
	return true


func _own_book() -> Logbook:
	var b := Logbook.new()
	b.persist = Session.interactive()
	return b


## The numbers of the lesson or challenge, and where the flight ended.
func _context() -> Dictionary:
	var c := _begun.duplicate()
	c.to = _airport_near(tracker.landing_pos if tracker.landings > 0 else tracker.end_pos) if (tracker.landings > 0 or tracker.on_ground) else ""
	var ts := get_parent().get_node_or_null("Training") as TrainingSession if get_parent() != null else null
	if ts != null and Session.training != "":
		c.complete = ts.result_kind == "complete" and not tracker.crashed
		c.stars = ts.score.get("stars", 0) if ts.challenge else ts.stars
		c.score = ts.score.get("total", 0) if ts.challenge else 0
	return c


## The ICAO of the airport within NEAR_M of `enu` ("" when there is none or the scene has no list of airports).
func _airport_near(enu: Vector3) -> String:
	var cam := get_parent().get_node_or_null("Camera") as CameraRig if get_parent() != null else null
	var best := ""
	var bd := NEAR_M
	for a in (cam.airports if cam != null else []):
		var d := Vector2(a.enu.x, a.enu.y).distance_to(Vector2(enu.x, enu.y))
		if d < bd:
			bd = d
			best = str(a.icao)
	return best


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finish("window closed")


func _exit_tree() -> void:
	finish("left")
