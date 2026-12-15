class_name ChallengeFit
extends RefCounted
## Which aircraft may fly a challenge: calculated from the challenge's runway and weather and the aircraft's own numbers.
##
## Candidates: the challenge's "aircraft" list (challenges.json) is the aircraft it was WRITTEN and tested for (scripted pilot,
## bands). Eligible = a candidate that also fits. An aircraft that is not a candidate is never eligible, whatever the runway:
## its numbers (speeds, stop line) were not written, so the answer is "not yet written for this aircraft".
##
## Fit (check): the runway the challenge lands on (runways.json: length, width, threshold elevation) against the aircraft's
## aircraft.json "performance" block (docs/USAGE.md "Aircraft data"):
##   needed = landing_distance_m * safety_factor / sigma      (the runway must be at least this long)
##   landing_distance_m  from 50 ft to a full stop at weight_kg, sea level, ISA, dry paved level runway, no wind
##   sigma               air density at the threshold over 1.225 kg/m3, from AtmosphereISA exactly as the flight model sees it:
##                       the challenge's temp_c is the SEA-LEVEL temperature (weather.gd: delta_t = temp_c - 15), so the air at
##                       the threshold is cooler by 6.5 K per km, and QNH is the sea-level pressure
##   1 / sigma           the physical scaling: touchdown speed is fixed in indicated terms, so the true speed squared grows with
##                       1 / sigma, and the distance (air phase and braking at a fixed deceleration) grows with it. It is
##                       slightly more severe than the POH rule of thumb (+10 % per 2,500 ft), which is the conservative side.
##   safety_factor       per aircraft: 1.5 for the Cessna (the usual general-aviation margin on POH figures), 1.67 for the airliner
##                       (dispatch: the landing distance must be 60 % of the runway on a dry runway)
## Not credited: headwind (conservative), runway slope, wet or contaminated surface, weight below the reference weight.
## The runway must also be at least performance.min_runway_width_m wide.
## When the runway is not in the data the answer is "fits" (nothing can be shown to be wrong; the challenge itself needs it).
## A shipped challenge always states temp_c and qnh_hpa (the data format resolves a missing one to the game default, never the
## pilot's own); only a hand-made challenge without them reads Session.DEFAULT here (30 C, 1012 hPa).
## An aircraft that lists the challenge but has its own per_aircraft block is checked on the listed entry: both share the runway
## and the weather the fit reads, so the answer is the same for either (the A320's variants change the wind, not the runway).
## Pure functions and one shared runway list (SetupChecks.runways); no nodes.

const RHO0 := 1.225
const ROUND_M := 50.0  # the length in a message is rounded up to this
const SIGMA_MIN := 0.5


## The aircraft ids the challenge was written for, in order (no list: the default aircraft).
static func candidates(ch: Dictionary) -> Array:
	var ids: Array = (ch.get("aircraft", []) as Array).filter(AircraftDef.installed)  # a release may leave one out
	return ids if not ids.is_empty() else [AircraftDef.DEFAULT_ID]


## {length, width, elev} (m) of the challenge's runway, {} when it is not in `runways` (default: runways.json).
static func runway_of(ch: Dictionary, runways: Array = []) -> Dictionary:
	var snap := TrainingSnapshot.new()
	var setup: Dictionary = ch.get("setup", {})
	snap.find_runway(runways if not runways.is_empty() else SetupChecks.runways(), str(setup.get("airport", "")), str(setup.get("runway", "")))
	if snap.rw.is_empty():
		return {}
	return {"length": float(snap.rw.length), "width": float(snap.rw.get("width", 0.0)), "elev": float(snap.rw.elev)}


## The sea-level temperature (C) and QNH (hPa) the challenge is flown in.
static func conditions(ch: Dictionary) -> Dictionary:
	var s: Dictionary = ch.get("setup", {})
	return {"temp_c": float(s.get("temp_c", Session.DEFAULT.temp_c)), "qnh_hpa": float(s.get("qnh_hpa", Session.DEFAULT.qnh_hpa))}


## Air density ratio at `elev_m` (m MSL) for a sea-level temperature and QNH, the flight model's own atmosphere.
static func density_ratio(elev_m: float, temp_c: float, qnh_hpa: float) -> float:
	var a := AtmosphereISA.new()
	a.delta_t = temp_c - 15.0
	a.qnh_pa = qnh_hpa * 100.0
	a.update(elev_m)
	return maxf(a.density / RHO0, SIGMA_MIN)


## The factored landing distance (m) the aircraft needs at density ratio `sigma` (0 when it has no performance data).
static func required_m(perf: Dictionary, sigma: float) -> float:
	return float(perf.get("landing_distance_m", 0.0)) * float(perf.get("safety_factor", 1.0)) / sigma


## The landing weight (kg) a challenge flies `def` at when its own per_aircraft block states the payload (empty mass + fuel + cabin +
## cargo + the rest, from the aircraft's own data), else 0. The base entry's payload is never read (no patch for the aircraft): it is in
## the first Cessna-style aircraft's units and is the weight its book distance already stands for. A patch counts also for the first
## candidate (ils_mumbai_night is written for the A320 only).
static func stated_weight_kg(ch: Dictionary, aircraft_id: String, def: AircraftDef) -> float:
	var id := str(ch.get("id", ""))
	if id == "" or not "fuel_gal" in ChallengeCatalog.variant_setup_keys(id, aircraft_id):
		return 0.0
	var v := ChallengeCatalog.find(id, aircraft_id)
	if v.is_empty():
		return 0.0
	var s: Dictionary = v.setup
	var kg := float(def.data.get("empty_kg", 0.0)) + float(s.get("fuel_gal", 0.0)) * float(def.section("payload").get("fuel_kg_per_gal", 1.0))
	for k in ["cabin_kg", "cargo_kg", "copilot_kg", "rear_kg", "baggage_kg"]:
		kg += float(s.get(k, 0.0))
	return kg if float(def.data.get("empty_kg", 0.0)) > 0.0 else 0.0


## How the book landing distance scales with the weight flown: in proportion (touchdown speed squared grows with the weight and the
## braking deceleration is the same), between 0.6 and 1.5 of the reference (performance.weight_kg); 1 when no weight is stated.
static func weight_scale(perf: Dictionary, kg: float) -> float:
	var ref := float(perf.get("weight_kg", 0.0))
	return clampf(kg / ref, 0.6, 1.5) if kg > 0.0 and ref > 0.0 else 1.0


## An aircraft's own measured landing distance for this challenge: the `fit` block of its per_aircraft patch, {landing_m: m from the
## threshold to a stop as flown in the sim at the weight and in the air the variant states (max autobrake, reverse), safety_factor:
## the margin kept over it (default: the aircraft's own)}. {} when there is none. It replaces the book distance, so it is stated in the
## data, visible on the card and checked by a test; the dispatch factor of the book distance is the rule everywhere else.
static func measured(ch: Dictionary, aircraft_id: String) -> Dictionary:
	var id := str(ch.get("id", ""))
	if id == "" or not ChallengeCatalog.has_variant(id, aircraft_id):  # no patch: the base entry's own aircraft, nothing measured
		return {}
	var f =ChallengeCatalog.find(id, aircraft_id).get("fit", {})
	return f if f is Dictionary and float(f.get("landing_m", 0.0)) > 0.0 else {}


## Can `aircraft_id` land on this challenge's runway, and is the challenge written for it?
## {ok (fits and written), fits, written, reasons: [short texts for the player], needs: {landing_m, required_m, width_m, sigma,
## da_ft}, has: {length_m, width_m, elev_m} ({} when the runway is unknown}, aircraft}.
static func check(ch: Dictionary, aircraft_id: String, runways: Array = []) -> Dictionary:
	var out := {"ok": false, "fits": false, "written": aircraft_id in candidates(ch), "reasons": [] as Array[String],
		"needs": {}, "has": {}, "aircraft": aircraft_id}
	if not aircraft_id in AircraftDef.list_ids():
		out.reasons.append("Unknown aircraft '%s'" % aircraft_id)
		return out
	var def := AircraftDef.load_def(aircraft_id)
	var perf := def.section("performance")
	var name := short_name(def)
	if perf.is_empty():
		out.reasons.append("No performance data for the %s" % name)
		return out
	var rw := runway_of(ch, runways)
	var env := conditions(ch)
	var sigma := density_ratio(float(rw.get("elev", 0.0)), env.temp_c, env.qnh_hpa)
	var kg := stated_weight_kg(ch, aircraft_id, def)  # 0: the challenge states no weight for this aircraft: the reference weight
	var scale := weight_scale(perf, kg)
	perf = perf.duplicate()
	perf.landing_distance_m = float(perf.get("landing_distance_m", 0.0)) * scale
	var need := required_m(perf, sigma)
	var width := float(perf.get("min_runway_width_m", 0.0))
	out.needs = {"landing_m": float(perf.get("landing_distance_m", 0.0)) / sigma, "required_m": need, "width_m": width, "sigma": sigma,
		"da_ft": Units.m_to_ft(AtmosphereISA.density_altitude(sigma * RHO0)), "weight_kg": kg, "weight_scale": scale, "measured": false}
	var m := measured(ch, aircraft_id)
	if not m.is_empty():  # the challenge states the distance flown in the sim: it already holds the weight and the air, and its own margin
		need = float(m.landing_m) * float(m.get("safety_factor", perf.get("safety_factor", 1.0)))
		out.needs.landing_m = float(m.landing_m)
		out.needs.required_m = need
		out.needs.measured = true
	if not rw.is_empty():
		out.has = {"length_m": rw.length, "width_m": rw.width, "elev_m": rw.elev}
		if rw.length < need:
			out.reasons.append("Runway %s m: the %s needs about %s m here%s" % [_m(rw.length), name, _m(ceilf(need / ROUND_M) * ROUND_M),
				(" at %.1f t" % (kg / 1000.0)) if kg > 0.0 else ""])
		if rw.width > 0.0 and rw.width < width:
			out.reasons.append("Runway %s m wide: the %s needs %s m" % [_m(rw.width), name, _m(width)])
	out.fits = out.reasons.is_empty()
	if out.fits and not out.written:
		out.reasons.append("Not yet written for this aircraft")
	out.ok = out.fits and out.written
	return out


## Candidates that pass check(), in the challenge's order.
static func eligible(ch: Dictionary, runways: Array = []) -> Array:
	return candidates(ch).filter(func(id): return check(ch, str(id), runways).ok)


## What the aircraft picker shows: every installed aircraft (the candidates first), each {id, name, ok, reason ("" when ok)};
## `default` is `preferred` if it is eligible, else the first eligible one, else the first candidate.
static func choices(ch: Dictionary, preferred: String, runways: Array = []) -> Dictionary:
	var ids := candidates(ch)
	for id in AircraftDef.list_ids():
		if not id in ids:
			ids.append(id)
	var options := []
	for id in ids:
		var c := check(ch, str(id), runways)
		options.append({"id": str(id), "name": short_name(AircraftDef.load_def(str(id))), "ok": c.ok, "reason": "" if c.ok else str(c.reasons[0])})
	var pick := ""
	for o in options:
		if o.ok and (pick == "" or o.id == preferred):
			pick = o.id
		if o.ok and o.id == preferred:
			break
	return {"options": options, "default": pick if pick != "" else str(candidates(ch)[0])}


## Why `aircraft_id` may not fly the challenge ("" when it may): the reasons joined, for the command line.
static func refusal(ch: Dictionary, aircraft_id: String, runways: Array = []) -> String:
	var c := check(ch, aircraft_id, runways)
	return "" if c.ok else "; ".join(c.reasons)


static func short_name(def: AircraftDef) -> String:
	return str(def.data.get("short_name", def.display_name()))


## 1196 -> "1,196".
static func _m(v: float) -> String:
	var s := str(int(roundf(v)))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
