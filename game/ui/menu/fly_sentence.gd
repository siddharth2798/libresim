class_name FlySentence
extends RefCounted
## The Free-flight setup as one sentence beside the Fly button (UI plan C, 4.2): "Cessna 172S from VABB, stand Bay 1,
## at 18:00, broken cloud, wind 270 at 8." Each part names the tab that changes it, so the Fly bar can make it a link.
## Pure functions over a Session.setup-shaped Dictionary (no nodes): testable headless.
## Tabs: "aircraft" | "where" | "conditions" | "extras" ("" = plain text between the parts).

const ConditionsPage := preload("res://ui/menu/conditions_page.gd")


## [{text, tab}] in reading order; joining the texts gives the sentence.
static func parts(s: Dictionary) -> Array:
	var out: Array = []
	_add(out, aircraft_text(s), "aircraft")
	_add(out, " from ", "")
	_add(out, where_text(s), "where")
	_add(out, ", at ", "")
	_add(out, time_text(s), "conditions")
	_add(out, ", ", "")
	_add(out, weather_text(s), "conditions")
	var extra := extras(s)
	for e in extra:
		_add(out, ", ", "")
		_add(out, e[0], e[1])
	_add(out, ".", "")
	return out


static func text(s: Dictionary) -> String:
	return "".join(parts(s).map(func(p): return str(p.text)))


## BBCode for a RichTextLabel: every part with a tab is a [url=<tab>] link in bold.
static func bbcode(s: Dictionary) -> String:
	var out := ""
	for p in parts(s):
		var t := str(p.text).replace("[", "[lb]")
		out += t if p.tab == "" else "[url=%s][b]%s[/b][/url]" % [p.tab, t]
	return out


static func aircraft_text(s: Dictionary) -> String:
	var ac := AircraftDef.load_def(str(s.get("aircraft", AircraftDef.DEFAULT_ID)))
	return str(ac.data.get("short_name", ac.id)) if ac != null else "Aircraft"


## "VABB runway 27", "VABB runway 27, cold & dark", "VABB, stand Bay 1", "VABB, 1,000 ft and 4 nm out", "VABB, on route leg 2".
static func where_text(s: Dictionary) -> String:
	var icao := str(s.get("airport", ""))
	match str(s.get("start", "runway")):
		"stand":
			var st := StandNames.label(str(s.get("stand", "")))
			return "%s, %s" % [icao, st if st != "" else "a gate"]
		"air":
			var leg := RouteSetup.air_leg(s)
			if leg >= 0:
				return "%s, in the air on route leg %d" % [icao, leg + 1]
			return "%s, %s ft and %s nm out" % [icao, AirportData.thousands(roundi(float(s.get("air_ft", 0.0)))), Session.nm_text(float(s.get("air_nm", 0.0)))]
	var rw := str(s.get("runway", ""))
	if rw == "":
		rw = str(SetupChecks.runway_of(s).get("ident", ""))
	var t := "%s runway %s" % [icao, rw] if rw != "" else "%s" % icao
	return t + (", cold & dark" if bool(s.get("cold", false)) else "")


static func time_text(s: Dictionary) -> String:
	var m := roundi(fmod(float(s.get("time_h", 12.0)), 24.0) * 60.0) % 1440
	return "%02d:%02d" % [m / 60, m % 60]


## "broken cloud, wind 270 at 8", "fair, calm", "custom weather, wind 090 at 12 gusting 20".
static func weather_text(s: Dictionary) -> String:
	var name: String = ConditionsPage.weather_match(s)
	var sky := "custom weather" if name == "" else (name.to_lower() + (" cloud" if name.to_lower() in ["broken", "scattered", "few"] else ""))
	var kt := float(s.get("wind_kt", 0.0))
	if roundi(kt) <= 0:
		return sky + ", calm"
	var gust := float(s.get("gust_kt", 0.0))
	return "%s, wind %03d at %d%s" % [sky, roundi(float(s.get("wind_dir_deg", 0.0))), roundi(kt), (" gusting %d" % roundi(gust)) if gust > kt else ""]


## The optional things that are on: [[text, tab]] (a route, armed failures, recording).
static func extras(s: Dictionary) -> Array:
	var out: Array = []
	if RouteEdit.planned(RouteEdit.route_of(s)):
		out.append(["route " + RouteEdit.chip_text(s), "where"])  # the route is edited from the Where tab (C3d)
	var n := FlowValues.armed_count(s)
	if n > 0:
		out.append(["%d failure%s armed" % [n, "" if n == 1 else "s"], "extras"])
	if bool(s.get("record", false)):
		out.append(["recording", "extras"])
	return out


static func _add(out: Array, t: String, tab: String) -> void:
	if t != "":
		out.append({"text": t, "tab": tab})
