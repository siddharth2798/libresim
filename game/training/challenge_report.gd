class_name ChallengeReport
extends RefCounted
## What the challenge report card says besides the score (challenge_hud.gd draws it): the time flown and the step list with
## done / not done. Pure functions, no nodes. A step is {title, state}, state "done" | "current" (the one the run ended on) | "todo".

const MARK := {"done": "✓  ", "current": "✗  ", "todo": "○  "}
const NOTE := {"done": "", "current": "   (not completed)", "todo": "   (not reached)"}


## 3:07 for 187 s.
static func clock(t: float) -> String:
	var s := maxi(int(t), 0)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


## Every step of the lesson as done (a finished challenge).
static func all_done(lesson: Dictionary) -> Array:
	return (lesson.steps as Array).map(func(st): return {"title": str(st.title), "state": "done"})


## One line of the step list, e.g. "✓  Final approach" or "✗  Touchdown   (not completed)".
static func step_line(st: Dictionary) -> String:
	var state := str(st.get("state", "todo"))
	return str(MARK.get(state, "○  ")) + str(st.title) + str(NOTE.get(state, ""))
