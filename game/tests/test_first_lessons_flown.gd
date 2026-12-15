extends Node
## Can a beginner finish lessons 2 to 4? A scripted one flies each of them with the real flight model through the real keyboard
## controls (tests/lesson_pilots_first.gd): a careful one, and a clumsy one who looks half as often, presses nearly twice as long
## and answers a question wrong. Both must get to the end in reasonable time without hurting the aircraft. In still air over flat
## ground; the same pilots fly in the real scene with tests/landing_probe.tscn.

var _rig: FirstLessonRig


func teardown() -> void:
	if _rig != null:
		_rig.end()
		_rig = null


func _fly(id: String, kind: String, most_s: float) -> String:
	_rig = FirstLessonRig.new()
	_rig.begin(self, id, "full")
	_rig.seat(kind)
	while not _rig.ts.run.done and _rig.t < most_s:
		_rig.step()
	var run := _rig.ts.run
	if _rig.ts.result_kind != "complete":
		var i := mini(run.step, run.lesson.steps.size() - 1)
		return "%s, %s: stopped at step %d '%s' after %.0f s (%s)" % [id, kind, i + 1, run.lesson.steps[i].title, _rig.t, run.aborted.get("reason", "time is up")]
	if not _rig.fdm.fdm.damage.events.is_empty():
		return "%s, %s: the aircraft was hurt: %s" % [id, kind, _rig.fdm.fdm.damage.events]
	if _rig.ts.stars < (3 if kind == "good" else 2):
		return "%s, %s: %d stars, %s" % [id, kind, _rig.ts.stars, TrainingLogic.grade(run).items]
	return ""


func test_a_careful_beginner_finishes_the_dials() -> String:
	return _fly("dials", "good", 180.0)


func test_a_clumsy_beginner_finishes_the_dials() -> String:
	return _fly("dials", "clumsy", 240.0)


func test_a_careful_beginner_finishes_straight_and_level() -> String:
	return _fly("level", "good", 180.0)


func test_a_clumsy_beginner_finishes_straight_and_level() -> String:
	return _fly("level", "clumsy", 300.0)


func test_a_careful_beginner_finishes_turns_climbs_and_descents() -> String:
	return _fly("turns", "good", 360.0)


func test_a_clumsy_beginner_finishes_turns_climbs_and_descents() -> String:
	return _fly("turns", "clumsy", 480.0)


## Nobody at the keys: the lesson waits, and the aircraft flies on by itself.
func test_nothing_happens_to_somebody_who_only_watches() -> String:
	_rig = FirstLessonRig.new()
	_rig.begin(self, "level", "full")
	_rig.seat("idle")
	_rig.fly(120.0)
	if _rig.ts.run.done or _rig.ts.run.step != 0 or _rig.worst_pitch > 10.0:
		return "two minutes hands off: still level, still on step 1 (step %d, pitch up to %.0f)" % [_rig.ts.run.step + 1, _rig.worst_pitch]
	return ""
