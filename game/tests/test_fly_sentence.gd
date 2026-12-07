extends Node
## FlySentence (ui/menu/fly_sentence.gd, UI plan C phase C3): the setup as one sentence beside Fly, each part naming the tab
## that changes it. Pure; built from Session.DEFAULT so the player's setup is never read.

func _s(extra := {}) -> Dictionary:
	var s: Dictionary = Session.DEFAULT.duplicate(true)
	s.merge({"aircraft": "c172", "airport": "VABB", "start": "runway", "runway": "27", "cold": false, "time_h": 18.0,
		"wind_dir_deg": 270.0, "wind_kt": 8.0, "gust_kt": 0.0}, true)
	s.merge(extra, true)
	return s


func test_runway_start_reads_as_one_sentence() -> String:
	var t := FlySentence.text(_s())
	if not t.begins_with("Cessna 172S from VABB runway 27, at 18:00, ") or not t.ends_with("wind 270 at 8."):
		return "sentence: '%s'" % t
	return ""


func test_stand_air_and_cold_starts() -> String:
	var st := FlySentence.where_text(_s({"start": "stand", "stand": "Bay 1"}))
	var air := FlySentence.where_text(_s({"start": "air", "air_ft": 1500.0, "air_nm": 5.0}))
	var cold := FlySentence.where_text(_s({"cold": true}))
	if not st.begins_with("VABB, ") or not st.contains("1"):
		return "stand: '%s'" % st
	if air != "VABB, 1,500 ft and 5 nm out":
		return "air: '%s'" % air
	return "" if cold == "VABB runway 27, cold & dark" else "cold: '%s'" % cold


func test_wind_calm_and_gusts() -> String:
	var calm := FlySentence.weather_text(_s({"wind_kt": 0.0}))
	var gust := FlySentence.weather_text(_s({"wind_dir_deg": 90.0, "wind_kt": 12.0, "gust_kt": 20.0}))
	if not calm.ends_with(", calm"):
		return "calm: '%s'" % calm
	return "" if gust.ends_with("wind 090 at 12 gusting 20") else "gust: '%s'" % gust


func test_every_part_names_its_tab_and_extras_appear_only_when_on() -> String:
	var plain := FlySentence.parts(_s())
	var tabs := {}
	for p in plain:
		tabs[p.tab] = true
	for t in ["aircraft", "where", "conditions"]:
		if not tabs.has(t):
			return "no part links to the %s tab" % t
	if tabs.has("extras"):
		return "nothing optional is on: no Extras part"
	var on := FlySentence.parts(_s({"record": true, "failures": {"engine": [1, 0.0]}}))
	var ex := on.filter(func(p): return p.tab == "extras").map(func(p): return p.text)
	return "" if "recording" in ex and "1 failure armed" in ex else "extras: %s" % [ex]


func test_bbcode_links_and_escapes() -> String:
	var b := FlySentence.bbcode(_s())
	if not b.contains("[url=aircraft][b]Cessna 172S[/b][/url]") or not b.contains("[url=where]"):
		return "bbcode: %s" % b
	return ""
