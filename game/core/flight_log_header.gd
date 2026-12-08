class_name FlightLogHeader
extends RefCounted
## <stem>.header.json: everything a reader needs to interpret the flight without the game: the setup, the resolved lesson / challenge
## values (goal, stop line, grade bands, abort rules), the graphics, the version, the column legend. Written once at the start.
## No user name, e-mail or absolute path goes in (record_dir and the live-weather pack are left out); weather is the numbers in use.

const SKIP := ["record_dir", "live_pack", "livery", "radios"]


static func build(fdm_node: FdmNode, rw: Dictionary, ref_kt: float) -> Dictionary:
	var s: Dictionary = Session.setup
	var lesson := TrainingLogic.current()
	return {"format": 1, "game": game_info(), "started": Time.get_datetime_string_from_system(), "aircraft": str(s.get("aircraft", "")),
		"airport": str(s.get("airport", "")), "runway": str(s.get("runway", "")), "start": str(s.get("start", "")),
		"mode": "free" if Session.training == "" else Session.mode, "id": Session.training, "assist": Session.assist if Session.training != "" else "",
		"setup": setup_of(s), "weather": weather_now(), "graphics": graphics(), "runway_data": runway_of(rw),
		"challenge": resolved(lesson, ref_kt), "limits": limits_of(fdm_node),
		"contacts": (fdm_node.fdm.gear.contacts as Array).map(func(c): return str(c.name)),
		"columns": FlightLogSampler.COLS, "units": FlightLogSampler.UNITS}


static func game_info() -> Dictionary:
	var v := Engine.get_version_info()
	return {"name": str(ProjectSettings.get_setting("application/config/name", "libresim")), "commit": commit(), "godot": str(v.get("string", "")), "os": OS.get_name()}


## The short commit hash when run from a checkout (.git next to the project), else "unknown".
static func commit() -> String:
	var git := ProjectSettings.globalize_path("res://").path_join("../.git")
	var head := FileAccess.get_file_as_string(git.path_join("HEAD")).strip_edges()
	if head.begins_with("ref: "):
		head = FileAccess.get_file_as_string(git.path_join(head.substr(5))).strip_edges()
	return head.left(8) if head.length() >= 8 and head.is_valid_hex_number() else "unknown"


## The setup as scalars; failures as a list of ids, the route as a flag.
static func setup_of(s: Dictionary) -> Dictionary:
	var out := {}
	for k in s:
		if k in SKIP:
			continue
		var v = s[k]
		if k == "failures":
			out[k] = (v as Dictionary).keys().filter(func(id): return int(v[id][0]) > 0)
		elif k == "route":
			out[k] = not (v as Dictionary).is_empty()
		elif k == "random":
			out[k] = bool(v.get("enabled", false))
		elif v is float:
			out[k] = snappedf(v, 0.001)
		elif v is bool or v is int or v is String:
			out[k] = v
	return out


## The weather the flight uses (weather/* of the property tree: a live-weather flight shows what was applied).
static func weather_now() -> Dictionary:
	var out := {}
	var d := Props.dump("weather/")
	for k in d:
		if d[k] is float:
			out[str(k).trim_prefix("weather/")] = snappedf(d[k], 0.01)
		elif d[k] is bool or d[k] is int:
			out[str(k).trim_prefix("weather/")] = d[k]
	return out


static func graphics() -> Dictionary:
	var vp := Engine.get_main_loop() as SceneTree
	var size := vp.root.size if vp != null else Vector2i.ZERO
	return {"preset": Graphics.preset, "renderer": Graphics.renderer(), "render_frac": snappedf(Graphics.render_frac, 0.01), "viewport": [size.x, size.y],
		"ui_scale": str(UserOptions.get_v("ui_scale")), "adapter": RenderingServer.get_video_adapter_name(), "display": DisplayServer.get_name()}


static func runway_of(rw: Dictionary) -> Dictionary:
	if rw.is_empty():
		return {}
	return {"heading_true": snappedf(float(rw.hdg), 0.1), "elevation_m": snappedf(float(rw.elev), 0.1), "length_m": snappedf(float(rw.length), 1.0), "width_m": snappedf(float(rw.get("width", 0.0)), 1.0)}


## The aircraft's own limits the digest flags against.
static func limits_of(fdm_node: FdmNode) -> Dictionary:
	var p: Dictionary = fdm_node.fdm.damage.p
	return {"hard_landing_fpm": snappedf(float(p.hard_landing_ms) * 196.85, 1.0), "side_damage_deg": float(p.side_damage_deg), "side_collapse_deg": float(p.side_collapse_deg)}


## The lesson or challenge as resolved for this aircraft: the numbers the grades and abort rules use.
static func resolved(lesson: Dictionary, ref_kt: float) -> Dictionary:
	if lesson.is_empty():
		return {}
	var out := {"id": str(lesson.get("id", "")), "title": str(lesson.get("title", "")), "goal": str(lesson.get("goal", "")), "vref_kt": ref_kt}
	for k in ["mark_m", "stop_m"]:
		if lesson.has(k):
			out[k] = lesson[k]
	out.steps = (lesson.get("steps", []) as Array).map(func(st): return {"title": str(st.get("title", "")), "done": st.get("done", [])})
	out.grades = (lesson.get("grades", []) as Array).map(func(g): return {"label": str(g.get("label", "")), "source": g.get("source", ""), "name": g.get("name", ""),
		"good": g.get("good", []), "ok": g.get("ok", []), "weight": g.get("weight", 1.0), "unit": g.get("unit", "")})
	out.abort = (lesson.get("abort", []) as Array).map(func(r): return {"reason": str(r.get("reason", "")), "steps": r.get("steps", []), "when": r.get("when", []), "for_s": r.get("for", 0.0)})
	return out


## The top of the approach-speed band of the grades (ok.max of the "app_ias" item), else approach speed + 15.
static func ias_limit(lesson: Dictionary, ref_kt: float) -> float:
	for g in lesson.get("grades", []):
		if g.get("name", "") == "app_ias" and (g.get("ok", []) as Array).size() == 2:
			return float(g.ok[1])
	return ref_kt + 15.0
