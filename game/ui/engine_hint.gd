class_name EngineHint
extends RefCounted
## Texts of the in-flight engine banners (ui/notifications.gd): the "engine stopped" hint line, by engine type and by
## ground or air (a turboprop relights in the air with its igniters, a piston restarts by windmilling or the starter), and the
## chip-detector and starter caution cards (failures/chip_detector, systems/electrical/starter_hot).

const CHIP := ["CHIP DETECT","Metal in the engine oil: land as soon as practical, low power changes, ready for an engine failure"]
const STARTER := ["Starter overheating", "Let go of the starter and rest it for a minute before the next try"]


## The hint while every engine is stopped. `airborne`: not on the ground; `engine_master`: the aircraft has engine master
## switches (an airliner: mode selector, then the masters).
static func text(def: AircraftDef, airborne: bool, engine_master := false) -> String:
	if engine_master:
		return "Engines stopped — set the engine mode to IGN/START, then switch the engine masters on (J: controls)"
	match def.engine_type():
		"piston":
			if airborne:
				return "Engine stopped — mixture rich, fuel selector BOTH, magnetos BOTH (M); hold S if the propeller has stopped"
			return "Engine stopped — mixture cut-off, magnetos BOTH (M), hold S, then move the mixture to rich"
		"turboprop":
			if airborne:
				var vg := int(def.section("limits").get("vg_kias", 95.0))
				return "Engine flamed out — power lever IDLE, ignition ON to relight (hold S below 12 %% Ng); no relight: condition CUTOFF, feather (Ctrl+PgDn), glide at %d kt" % vg
			return "Engine stopped — hold S (starter); at 12 % Ng set the condition lever to LOW IDLE (Ctrl+Home)"
	return "Engine stopped — hold S to start"
