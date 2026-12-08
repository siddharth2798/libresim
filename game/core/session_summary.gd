class_name SessionSummary
extends RefCounted
## The one-line summary of a flight setup for the start screen (Session.summary()).


static func of(setup: Dictionary) -> String:
	var where: String = {"runway": "runway %s" % (setup.runway if setup.runway != "" else "(longest)"),
		"stand": StandNames.label(str(setup.stand)) if setup.stand != "" else "stand (gate)",
		"air": "%d ft, %s nm final" % [int(setup.air_ft), Session.nm_text(float(setup.air_nm))]}[setup.start]
	var t := float(setup.time_h)
	var nf := 0
	for id in setup.failures:
		if int(setup.failures[id][0]) > 0:
			nf += 1
	return "%s · %s%s · %s · %02d:%02d IST · wind %03d/%d%s · %d failure(s)%s" % [setup.airport, where,
		" · cold & dark" if (setup.cold and setup.start == "runway") or setup.start == "stand" else "", setup.weather, int(t), int(fmod(t, 1.0) * 60.0),
		int(setup.wind_dir_deg), int(setup.wind_kt), ("G%d" % int(setup.gust_kt)) if setup.gust_kt > setup.wind_kt else "",
		nf, " + random" if setup.random.enabled else ""] + ("  · ● REC" if setup.get("record", false) else "")
