extends RefCounted
## A release can leave an aircraft out (0.1.0 has no Caravan: docs/LICENSING.md). The game must then not offer its lessons,
## its name in the challenges or its loading films, and a setup saved with it must still start. AircraftDef.left_out stands
## in for the missing folder.


func _without(id: String, check: Callable) -> String:
	AircraftDef.left_out = [id]
	AircraftDef.clear_cache()
	var err: String = check.call()
	AircraftDef.left_out = []
	AircraftDef.clear_cache()
	return err


func test_lessons_of_a_missing_aircraft_are_not_listed() -> String:
	var all := TrainingLogic.load_lessons().size()
	return _without("c208", func():
		var left := TrainingLogic.load_lessons()
		if left.is_empty() or left.size() >= all:
			return "%d of %d lessons left" % [left.size(), all]
		for l in left:
			if "c208" in l.get("aircraft", []):
				return "%s is a Caravan lesson" % l.id
		return "" if not TrainingLogic.lessons_for("c172").is_empty() else "the Cessna's lessons must stay")


func test_challenges_offer_every_aircraft_once() -> String:
	return _without("c208", func():
		var list := ChallengeCatalog.load_all()
		for ch in list:
			var names := []
			for o in ChallengeFit.choices(ch, "c172").options:
				if o.id == "c208" or o.name in names:
					return "%s offers %s twice or the missing aircraft: %s" % [ch.id, o.name, o.id]
				names.append(o.name)
		return "")


func test_a_setup_saved_with_it_flies_the_default() -> String:
	return _without("c208", func():
		if "c208" in AircraftDef.list_ids():
			return "list_ids names it"
		var d := AircraftDef.load_def("c208")
		if d == null or d.id != AircraftDef.DEFAULT_ID:
			return "a saved Caravan flight should start in the Cessna"
		return "" if AircraftDef._cache.has("c208") else "it warned 9,334 times in one flight: the answer must be kept")


func test_films_of_a_missing_aircraft_are_left_out() -> String:
	return _without("c208", func():
		var left: Array = LoaderFilm.FILMED.filter(AircraftDef.installed)
		return "" if left == ["a320", "c172"] else "films of %s" % [left])


## Both packages leave the same things out, and the folder is the only place the aircraft's own files are in.
func test_both_packages_leave_the_caravan_out() -> String:
	var cf := ConfigFile.new()
	cf.load("res://export_presets.cfg")
	for s in ["preset.0", "preset.1"]:
		var out := str(cf.get_value(s, "exclude_filter", "")).split(",")
		for want in ["aircraft/c208/*", "ui/loader/c208_*"]:
			if not want in out:
				return "%s does not exclude %s" % [s, want]
	return ""
