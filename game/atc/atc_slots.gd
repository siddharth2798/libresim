class_name AtcSlots
extends RefCounted
## Fills the {slots} of the phrases from the world snapshot and the controller state (see
## atc_phraseology.gd for the formats; every slot in AtcPhraseology.SAMPLE is always present).

const DIRS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]


static func build(c: AtcController, w: Dictionary, extra := {}) -> Dictionary:
	var tuned := AtcFacilities.tuned(w)
	var apt_name := str(w.get("apt_name", ""))
	var name: String = tuned.name if tuned.name != "" else apt_name + " ATC"
	var rwy := c.runway_for(w)
	var routes: Dictionary = AtcFacilities.config().get("departure_routes", {})
	var sl := {
		"callsign": c.s.callsign, "fac": name, "fac2": name, "apt": apt_name, "rwy": rwy,
		"freq": float(w.get("com1_mhz", 118.1)), "freq2": float(w.get("com1_mhz", 118.1)), "freq3": float(w.get("com1_mhz", 118.1)),
		"wind": [wind_mag(w), float(w.get("wind_kt", 0.0)), float(w.get("gust_kt", 0.0))],
		"qnh": float(w.get("qnh", 1013.0)), "squawk": c.s.squawk, "info": c.info_word(),
		"vis": float(w.get("vis", 20000.0)), "temp": AtcAerodrome.field_temp_c(w), "clouds": _clouds(w),
		"alt": Units.m_to_ft(float(w.get("alt", 0.0))), "alt_limit": AtcAerodrome.vfr_limit_ft(w), "pos": pos_text(w),
		"where": str(w.get("where", "the apron")), "join": "", "opt_via": "",
		"opt_info": ("information %s, " % c.info_word()) if c.s.info_heard else "",
		"opt_route": ("via %s, " % routes[w.get("apt", "")]) if routes.get(w.get("apt", ""), "") != "" else "",
		"opt_wx": _wx(w), "opt_dew": _dew(w), "dest": AtcProfile.dest_text(w), "alt_init": AtcAerodrome.initial_ft(w), "alt_next": AtcAerodrome.approach_ft(w),
		"fl": AtcAerodrome.climb_fl(w), "tl": AtcAerodrome.transition_level_fl(w), "obs": AtcAerodrome.obs_time(w), "stand": "the apron", "appr": AtcProfile.approach_kind(w, rwy),
		"nature": "", "intent": "", "opt_fuel": "", "opt_rest": "", "opt_sq": "", "xpdr": str(w.get("xpdr", "")), "rel": rel_text(w), "traffic": "", "seq": 1, "opt_seq": "", "clock": "",
		"hdg": MagField.mag_from_true(float(w.get("hdg", 0.0)), w.get("pos", Vector2.ZERO))}
	if c.type_name != "":
		sl["type"] = c.type_name
	sl.merge(extra, true)
	return sl


## The wind direction ATS gives, deg MAGNETIC (D4444 11.4.3.2.3; AIP India GEN 2.1): w.wind_dir is true (weather/wind_dir_deg),
## less the variation at the aerodrome (core/mag_field.gd), or at the aircraft away from one. VOCI true 004 -> 005.5, "010".
static func wind_mag(w: Dictionary) -> float:
	var at: Vector2 = w.get("apt_pos", Vector2.ZERO) if str(w.get("apt", "")) != "" else w.get("pos", Vector2.ZERO)
	return MagField.mag_from_true(float(w.get("wind_dir", 0.0)), at)


## [amount, height above the aerodrome in ft, rounded down to 100] (AtcAerodrome.cloud_height_ft).
static func _clouds(w: Dictionary) -> Array:
	var cc := float(w.get("cloud_cover", 0.0))
	if cc < 0.1:
		return ["", 0.0]
	return ["few" if cc < 0.35 else "scattered" if cc < 0.55 else "broken" if cc < 0.85 else "overcast", AtcAerodrome.cloud_height_ft(w)]


static func _dew(w: Dictionary) -> String:
	if not w.has("dew"):
		return ""
	return ", dew point %d" % int(round(float(w.dew)))


static func _wx(w: Dictionary) -> String:
	var p := float(w.get("precip", 0.0))
	return "heavy rain, " if p > 0.6 else "moderate rain, " if p > 0.3 else "light rain, " if p > 0.05 else ""


## "8 miles south-west of the field" / "overhead the field".
static func pos_text(w: Dictionary) -> String:
	var d: Vector2 = Vector2(w.get("pos", Vector2.ZERO)) - Vector2(w.get("apt_pos", Vector2.ZERO))
	var nm := d.length() / 1852.0
	if nm < 1.0:
		return "overhead the field"
	var brg := fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)  # from the airport to the aircraft
	var n := int(round(nm))
	return "%d mile%s %s of the field" % [n, "" if n == 1 else "s", DIRS[int(round(brg / 45.0)) % 8]]


## Where the field is from the aircraft: "6 miles east of you" / "right below you".
static func rel_text(w: Dictionary) -> String:
	var d: Vector2 = Vector2(w.get("apt_pos", Vector2.ZERO)) - Vector2(w.get("pos", Vector2.ZERO))
	var nm := d.length() / 1852.0
	if nm < 1.0:
		return "right below you"
	var n := int(round(nm))
	var brg := fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)
	return "%d mile%s %s of you" % [n, "" if n == 1 else "s", DIRS[int(round(brg / 45.0)) % 8]]
