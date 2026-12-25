class_name AircraftSystems
extends Node
## Builds the systems of the aircraft being flown from its aircraft.json "systems.profile":
## - "ga" (default): nothing. world/flight.tscn keeps its C172 nodes (Electrical, Fuel, Vacuum, PitotStatic).
## - "airliner": AirlinerElectrical, AirlinerHydraulics, AirlinerFuel, AirlinerLights, AirlinerCabin and AirlinerWarnings as
##   children, and PitotStatic (data-driven, "systems.pitot_static") when no sibling or child has one. The C172-only siblings in
##   GA_NODES (piston electrical, selector fuel, vacuum pump) are removed from the parent, so put this node first under Systems
##   (their _ready never runs, no stale controls/electrical/master_bat Props). The APU node is added by FdmNode, not here.
## Every part reads its own "systems.<name>" section of aircraft.json, merged over its DEFAULTS.

const GA_NODES := ["Electrical", "Fuel", "Vacuum"]
const PROFILES := ["ga", "airliner"]

var def: AircraftDef  # tests set it; otherwise the current aircraft
var parts: Array = []


## "ga" or "airliner" (an unknown profile counts as "ga").
static func profile_of(d: AircraftDef) -> String:
	var p := str(d.section("systems").get("profile", "ga"))
	return p if p in PROFILES else "ga"


func _ready() -> void:
	build()


## Creates the part nodes (once); returns them.
func build() -> Array:
	if not parts.is_empty():
		return parts
	if def == null:
		def = AircraftDef.current()
	_autopilot()
	_cas_aural()
	_annunciators()
	if profile_of(def) != "airliner":
		return parts
	var parent := get_parent()
	if parent:
		for n in GA_NODES:
			var old := parent.get_node_or_null(n)
			if old == null:
				continue
			if parent.is_inside_tree() and not parent.is_node_ready():  # the scene is still being readied: remove after it
				old.process_mode = Node.PROCESS_MODE_DISABLED
				parent.remove_child.call_deferred(old)
				old.queue_free.call_deferred()
			else:
				parent.remove_child(old)
				old.queue_free()
	var make := [
		["Electrical", AirlinerElectrical], ["Hydraulics", AirlinerHydraulics], ["Fuel", AirlinerFuel],
		["Lights", AirlinerLights], ["Cabin", AirlinerCabin], ["Warnings", AirlinerWarnings],
	]
	for m in make:
		var node: Node = m[1].new()
		node.name = "Airliner" + m[0]
		node.set("def", def)
		add_child(node)
		parts.append(node)
	if (parent == null or parent.get_node_or_null("PitotStatic") == null) and get_node_or_null("PitotStatic") == null:
		var ps := PitotStatic.new()
		ps.name = "PitotStatic"
		add_child(ps)
		parts.append(ps)
	return parts


## aircraft.json "autopilot": {"type": "gfc700"} adds the GFC 700 (systems/gfc700.gd). The A320's autoflight is wired elsewhere
## (world/airliner_nodes.gd).
func _autopilot() -> void:
	if str(def.section("autopilot").get("type", "")) != "gfc700" or get_node_or_null("Gfc700") != null:
		return
	var ap := Gfc700.new()
	ap.name = "Gfc700"
	add_child(ap)
	parts.append(ap)


## aircraft.json "systems.annunciators" adds the steam panel's warning strip (systems/annunciators.gd).
func _annunciators() -> void:
	if not def.section("systems").has("annunciators") or get_node_or_null("Annunciators") != null:
		return
	var a := Annunciators.new()
	a.name = "Annunciators"
	add_child(a)
	parts.append(a)


## aircraft.json "systems.cas_aural": true adds the G1000 alert chimes (systems/cas_aural.gd).
func _cas_aural() -> void:
	if not bool(def.section("systems").get("cas_aural", false)) or get_node_or_null("CasAural") != null:
		return
	var cas := CasAural.new()
	cas.name = "CasAural"
	add_child(cas)
	parts.append(cas)
