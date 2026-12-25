class_name AircraftModel
extends Node3D
## Exterior of the current aircraft (AircraftDef): models/exterior.glb when present (e.g. the FlightGear c172p
## converted by tools/blender/convert_c172p.py, GPL-2.0-or-later), else a PlaceholderAirframe sized from config.json.
## Origin = CG; -Z nose, +X right wing, +Y up. Part positions are JSBSim structural metres (x aft, y right, z up),
## converted with _s(). Animates control surfaces and propellers from the FDM; also builds the cockpit, lights and
## reflection probe. The glb frame is FlightGear's model frame (x aft, y right, z up) exported Y-up.
## aircraft.json "model" (code defaults match a glb with FlightGear-style pivot names):
##   origin_m    [x, y, z] structural position of the glb origin (default metrics.vrp_m)
##   pitch_deg   turn of the glb about that origin, deg, + = nose up (default 0). The c172p is drawn 5.2 deg nose-up
##               against its own flight model, so the C172 has -5.2; glb-frame data (eye, spots, exhausts) turns with it
##   surfaces    {pivot name: {"drive": fcs field, "sign": 1 | -1}}; glb nodes are "pivot_<name>" (hinge on +X,
##               positive moves the trailing edge down). drive = elevator | aileron | rudder (rad) or flap_deg.
##               Airliner drives are in aircraft/model_drives.gd; "slide" {dir, map} also moves the pivot along dir
##               (the A320's Fowler flaps, ModelDrives.slide_m). A leg pivot with "compress": <gear contact name>
##               (and "lift_m": metres its wheels hang below the contact point when extended, else measured) is
##               raised by the contact's compression so tyres rest on the ground; fixed gear moves its wheel parts
##               the same way (TyreContact)
##   wheels      optional {<gear contact>: [glb node names]}: parts that move with that fixed-gear wheel (default:
##               meshes named wheel / tyre / fairing / brake / strut nearest the contact); a named pivot carries
##               its children (the C172's steering and wheel pivots), its tyre is found among them
##   wheel_radius_m  optional {wheel_nose_rad | wheel_main_l_rad | wheel_main_r_rad: m} for the wheel spin drives
##   propellers  [{"pivot": name, "engine": unit index (0 = engine 1), "sign": +-1, "visual_rate": f}]
##               spins pivot_<name> about +X by sign * rpm/60 * TAU * dt * visual_rate (a turbofan's rpm is N1 in
##               percent, so a fan needs visual_rate near 0.75, a propeller 0.13)

const DEFAULTS := {
	"surfaces": {
		"aileron_L": {"drive": "aileron", "sign": 1.0}, "aileron_R": {"drive": "aileron", "sign": -1.0},
		"elevator_L": {"drive": "elevator", "sign": -1.0}, "elevator_R": {"drive": "elevator", "sign": -1.0},
		"rudder": {"drive": "rudder", "sign": -1.0}, "flaps": {"drive": "flap_deg", "sign": 1.0},
	},
	"propellers": [{"pivot": "prop", "engine": 0, "sign": -1.0, "visual_rate": 0.13}],
}
## Material.render_priority of the canopy glass and its rain pass (PERFORMANCE-RULES 17). Transparent order: ground
## ribbons (0), apron and landing-light pools, runway and vehicle lights (1), the aircraft's light halos and lamp beams
## (LightParts.PRIORITY 2: a wingtip light or beam seen from the cockpit sits behind the pane), this glass, the rain
## on it, then clouds (CloudLayer.PRIORITY: alpha capped by the scene depth, cleared near the camera) and sun glare.
const PRIO_GLASS := 3
const PRIO_RAIN := 4

var fdm_node: FdmNode
var def: AircraftDef
var cockpit: Cockpit
var _cg := Vector3.ZERO
var _model := {}  # "model" section over DEFAULTS
var _airframe: PlaceholderAirframe
var _pivots := {}  # glb mode: surface name -> [Node3D, base Basis]
var _slides := {}  # glb mode: surface name -> [base origin, unit slide dir in the pivot's parent space] (model.surfaces "slide")
var _props: Array = []  # glb mode: [Node3D, engine index, sign, visual rate]
var _wheels := {}  # wheel pivot drive -> rolling angle (ModelDrives.roll_wheels)
var _wheel_drives := false
var _tyres: TyreContact  # raises legs / wheel parts by the gear compression (aircraft/common/tyre_contact.gd)
var _glb: Node3D  # glb mode: the exterior model root (light parents, AircraftLights)


func build(node: FdmNode) -> void:
	fdm_node = node
	add_to_group(JetwayCanopy.GROUP)  # a docking jetway fits its canopy to exterior()
	def = node.fdm.def if node.fdm.def != null else AircraftDef.current()
	_model = def.section_or("model", DEFAULTS)
	_cg = node.fdm.mb.cg
	var glb := def.path("exterior")
	if ResourceLoader.exists(glb):
		_build_glb(glb)
	else:
		_airframe = PlaceholderAirframe.new()
		add_child(_airframe)
		_airframe.build(node.fdm, _s)
		_tyres = TyreContact.build(_airframe, self, node.fdm, _model)
	AircraftLights.tag_exterior(self)  # exterior on its own render layer for its lights
	var e: Array = node.fdm.cfg.metrics.eyepoint_m
	cockpit = Cockpit.new()
	add_child(cockpit)
	cockpit.build(self, _s(Vector3(e[0], e[1], e[2])))
	var lights := AircraftLights.new()
	add_child(lights)
	lights.build(_s, def.section("lights"), _glb)
	ReflectionRig.attach(self)  # reflection probe: surroundings on the glass and paint (reflection_rig.gd)
	GroundShadow.attach(self)  # its shadow and contact darkening on the ground, every preset (ground_shadow.gd)


func _build_glb(path: String) -> void:
	var inst: Node3D = ScenePreload.scene(path).instantiate()  # loaded in the background since Fly, else now (ui/scene_preload.gd)
	inst.transform = fg_transform()
	add_child(inst)
	_glb = inst
	for n in _model.surfaces:
		var pv := inst.find_child("pivot_" + n, true, false) as Node3D
		if pv:
			_pivots[n] = [pv, pv.transform.basis]
			_wheel_drives = _wheel_drives or str(_model.surfaces[n].drive).begins_with("wheel_")
			var sl: Variant = _model.surfaces[n].get("slide")
			if sl is Dictionary:
				_slides[n] = [pv.transform.origin, slide_dir(inst, pv, sl.dir)]
	for p in _model.propellers:
		var pv := inst.find_child("pivot_" + str(p.pivot), true, false) as Node3D
		if pv:
			_props.append([pv, int(p.get("engine", 0)), float(p.get("sign", -1.0)), float(p.get("visual_rate", 0.13))])
	_prop_disc(inst)
	fix_glass(inst, true)
	matte_tyres(inst)
	_tyres = TyreContact.build(inst, self, fdm_node.fdm, _model)
	PaintPipeline.apply(self, inst, def)  # livery colours + tail number from the call sign, one pass per atlas (async the first time, then cached)
	if def.id == "a320":
		var finish := MaterialFinish.new()
		add_child(finish)
		finish.follow(inst, _cg, def)  # cabin-window glow and the fuselage stain; roughness is stamped inside apply()
		FinishDetail.small_parts(inst)
		FinishMaps.follow(self, inst)
		var probe := SkinProbe.make(inst, self, _s)  # the panels lie on the measured skin
		var doors: PackedScene = ScenePreload.scene(def.path("door_model")) if def.has_file("door_model") else null  # modelled passenger doors
		for door in CabinDoorPanel.make_all(def.section("ground"), _cg, _s, probe, doors):  # every door painted on the skin
			add_child(door)
		var blur := FanBlur.new()
		add_child(blur)
		blur.follow(inst)  # static fan discs; opacity follows engines/1/n1 and engines/2/n1


## The faint disc of each turning propeller whose entry has "disc" data (aircraft/common/prop_disc.gd).
func _prop_disc(inst: Node3D) -> void:
	var rows := []
	for p in _model.propellers:
		var pv := inst.find_child("pivot_" + str(p.pivot), true, false) as Node3D
		if pv and p is Dictionary and p.has("disc"):
			rows.append([pv, int(p.get("engine", 0)), p])
	if rows.is_empty():
		return
	var disc := PropDisc.new()
	disc.name = "PropDisc"
	add_child(disc)
	disc.build(fdm_node, rows)


## The exterior model (glb, or the placeholder airframe) for things that measure the skin, such as a jetway canopy.
func exterior() -> Node3D:
	return _glb if _glb != null else _airframe


## After a situation load changed the livery: drop the old paint, then the same pass as build().
func repaint() -> void:
	if _glb == null or def == null:
		return
	PaintPipeline.begin_preview(_glb, def)
	PaintPipeline.apply(self, _glb, def)


## FlightGear glass uses an effect shader; make it a clear, slightly reflective pane. rain: draw drops / streaks on
## it (windshield_rain.gdshader, outer skin only).
## Tyres (wheel_mat, every aircraft) are matte rubber that gives off no light: at night only the landing and taxi lights,
## apron lights and the moon show them. They used to get a constant grey glow (emission 0.2), which night auto exposure
## raised until the wheels looked white. Brake discs are skipped by name: the c172p source gives RightWheelBrake the
## tyre material (wheel_mat) and LeftWheelBrake exterior-parts, so the two brakes would differ.
static func matte_tyres(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(m.name).to_lower().contains("brake"):
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and mat.resource_name == "wheel_mat":
				var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.emission_enabled = false
				d.roughness = 0.9
				d.metallic = 0.0
				d.metallic_specular = 0.3  # rubber reflects less than the 0.5 default: no bright sheen under a landing light
				m.set_surface_override_material(i, d)


static func fix_glass(root: Node, rain := false) -> void:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://aircraft/common/glass.gdshader")
	glass.render_priority = PRIO_GLASS
	if rain:
		var drops := ShaderMaterial.new()
		drops.shader = preload("res://aircraft/common/windshield_rain.gdshader")
		drops.render_priority = PRIO_RAIN  # a next pass sorts by its own priority: after the pane it lies on
		glass.next_pass = drops
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if mat and mat.resource_name.to_lower().contains("glas"):
				if mat.resource_name == "a320_glass":
					continue  # stays a StandardMaterial3D: MaterialFinish sets roughness, metal, rain and night glow
				(mi as MeshInstance3D).set_surface_override_material(i, glass)


## Structural position of the glb's origin (m): model.origin_m, else the config's visual reference point.
func _origin() -> Vector3:
	var v: Array = _model.get("origin_m", fdm_node.fdm.cfg.metrics.vrp_m)
	return Vector3(v[0], v[1], v[2])


## The glb's turn against the airframe (model.pitch_deg), in render axes.
static func drawn_turn(model: Dictionary) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(float(model.get("pitch_deg", 0.0))))


## Basis of a FlightGear-frame glb in the aircraft's render axes: x aft, y right, z up exported Y-up, then the turn.
static func glb_basis(model: Dictionary) -> Basis:
	return drawn_turn(model) * Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))


## Transform placing a FlightGear-frame glb (origin = VRP) in this node.
func fg_transform() -> Transform3D:
	return Transform3D(glb_basis(_model), _s(_origin()))


## The drawing's own frame (render axes, from the glb origin, not turned) -> local.
func drawn_transform() -> Transform3D:
	return Transform3D(drawn_turn(_model), _s(_origin()))


## FlightGear model-frame point (x aft, y right, z up, from VRP) -> local.
func fg_to_local(p: Vector3) -> Vector3:
	return drawn_transform() * Vector3(p.y, p.z, p.x)


## JSBSim structural point -> local render offset from the CG.
## Model-local position of a structural point (metres: x aft, y right, z up).
func structural(p: Vector3) -> Vector3:
	return _s(p)


func _s(p: Vector3) -> Vector3:
	return Vector3(p.y - _cg.y, p.z - _cg.z, p.x - _cg.x)


func _process(dt: float) -> void:
	if fdm_node == null:
		return
	transform = fdm_node.render_transform()
	if _airframe:
		_airframe.animate(fdm_node.fdm, dt)
	else:
		_animate_glb(fdm_node.fdm, dt)
	if _tyres:
		_tyres.update(fdm_node.fdm, self)  # tyres on the ground: legs / wheel parts raised by the gear compression


## The meshes that move with the glb pivot `name` ("rudder", "flaps"), without those of a pivot nested in it (the trim tab on
## the elevator). For colouring the part a lesson talks about; empty on the placeholder airframe.
func pivot_meshes(name: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var pv := _glb.find_child("pivot_" + name, true, false) if _glb != null else null
	var todo: Array = pv.get_children() if pv != null else []
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n.name.begins_with("pivot_"):
			continue
		if n is MeshInstance3D:
			out.append(n)
		todo.append_array(n.get_children())
	return out


## Turn the wheels at `rate` rad/s in the air (the controls lesson shows the brakes stopping them).
func spin_wheels(rate: float) -> void:
	for k in ["wheel_nose_rad", "wheel_main_l_rad", "wheel_main_r_rad"]:
		_wheels[k + "_rate"] = rate


## Unit vector, in the parent space of the glb pivot `pv`, of a "slide" dir given in the FlightGear model frame (x aft, y
## right, z up; the glb is that frame exported Y-up: glTF (x, z, -y)).
static func slide_dir(inst: Node3D, pv: Node3D, dir: Array) -> Vector3:
	var d := Vector3(float(dir[0]), float(dir[2]), -float(dir[1])).normalized()
	var b := Basis.IDENTITY
	var p := pv.get_parent()
	while p != null and p != inst and p is Node3D:
		b = (p as Node3D).transform.basis * b
		p = p.get_parent()
	return (b.inverse() * d).normalized()


## Signs come from each hinge axis (see convert_c172p.py HINGES): +angle about the pivot's +X moves the trailing edge
## down (ailerons, flaps), up (elevators, axis reversed), right (rudder); model.surfaces carries them.
func _animate_glb(f: FDM, dt: float) -> void:
	if _wheel_drives:
		ModelDrives.roll_wheels(_wheels, f, dt, _model.get("wheel_radius_m", {}))
	for k in _pivots:
		var s: Dictionary = _model.surfaces[k]
		var v := ModelDrives.angle(k, s, f, _wheels)  # drives and "map": aircraft/model_drives.gd
		_pivots[k][0].transform.basis = _pivots[k][1] * Basis(Vector3.RIGHT, v * float(s.get("sign", 1.0)))
		if _slides.has(k):  # a Fowler flap also runs aft and down its tracks
			_pivots[k][0].transform.origin = _slides[k][0] + _slides[k][1] * ModelDrives.slide_m(k, s, f)
	for p in _props:
		if p[1] < f.units.size():
			(p[0] as Node3D).rotate_object_local(Vector3.RIGHT, p[2] * f.units[p[1]].thruster.rpm / 60.0 * TAU * dt * p[3])
