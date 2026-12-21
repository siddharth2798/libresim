extends RefCounted
## The C172 ailerons in the glb move with the roll command and in opposite directions (aircraft.json model.surfaces,
## ModelDrives, AircraftModel._animate_glb). The A320's extended flaps clear their track fairings.

const FLAP_FAIRINGS := {"L": ["fairing_L1", "fairing_L2", "fairing_L3", "fairing_L_pylon"], "R": ["fairing_R1", "fairing_R2", "fairing_R3", "fairing_R_pylon"]}

func _rig(id: String) -> Array:
	var def := AircraftDef.load_def(id)
	var f := FDM.new(def)
	f.set_airborne(0.0, 0.0, 1000.0, 0.0, 50.0)
	var surf: Dictionary = def.section("model").surfaces
	var inst: Node3D = (load(def.path("exterior")) as PackedScene).instantiate()
	return [f, surf, inst]


func test_ailerons_follow_roll() -> String:
	for id in ["c172", "a320", "c208"]:
		var e := _check(id)
		if e != "":
			return "%s: %s" % [id, e]
	return ""


func _check(id: String) -> String:
	var r := _rig(id)
	var f: FDM = r[0]
	var surf: Dictionary = r[1]
	var inst: Node3D = r[2]
	f.fcs.roll = 1.0
	f.fcs.act_roll = 1.0
	for i in 120:  # a second: the A320's law and actuators need time and the FDM's sensed state
		f.step(1.0 / 120.0)
	var out := ""
	if absf(f.fcs.aileron) < 0.1:
		out = "fcs.aileron = %s after full right roll" % f.fcs.aileron
	var ang := {}
	for n in ["aileron_L", "aileron_R"]:
		if not surf.has(n) or inst.find_child("pivot_" + n, true, false) == null:
			out = "no %s surface or pivot" % n
		else:
			ang[n] = ModelDrives.angle(n, surf[n], f, {}) * float(surf[n].get("sign", 1.0))
	if out == "" and (absf(ang.aileron_L) < 0.1 or ang.aileron_L * ang.aileron_R > 0.0):
		out = "aileron angles %s should be opposite" % [ang]
	inst.free()
	return out


## The glb pivot of each aileron exists and turning it by the drive angle really moves the surface's mesh.
func test_aileron_meshes_move() -> String:
	for id in ["c172", "a320", "c208"]:
		var r := _rig(id)
		var inst: Node3D = r[2]
		for n in ["aileron_L", "aileron_R"]:
			var pv := inst.find_child("pivot_" + n, true, false) as Node3D
			if pv == null:
				inst.free()
				return "%s: no pivot_%s in the exterior glb" % [id, n]
			var mi := pv.find_children("*", "MeshInstance3D", true, false)
			if mi.is_empty():
				inst.free()
				return "%s: pivot_%s has no mesh under it" % [id, n]
			var m: MeshInstance3D = mi[0]
			var before := m.transform * m.get_aabb().get_center()
			var base := pv.transform.basis
			pv.transform.basis = base * Basis(Vector3.RIGHT, deg_to_rad(15.0))
			var after := pv.transform * (m.transform * m.get_aabb().get_center())
			var was := pv.transform.origin + base * (m.transform * m.get_aabb().get_center())
			if after.distance_to(was) < 0.005:
				inst.free()
				return "%s: %s mesh does not move when the pivot turns (hinge through its centre?)" % [id, n]
		inst.free()
	return ""


## Posed like AircraftModel._animate_glb: every pivot of model.surfaces turned (and slid) for the FDM state.
func _pose(inst: Node3D, surf: Dictionary, f: FDM, base: Dictionary) -> void:
	for n in surf:
		var pv := inst.find_child("pivot_" + n, true, false) as Node3D
		if pv == null:
			continue
		if not base.has(n):
			base[n] = pv.transform
		var s: Dictionary = surf[n]
		var t: Transform3D = base[n]
		pv.transform.basis = t.basis * Basis(Vector3.RIGHT, ModelDrives.angle(n, s, f, {}) * float(s.get("sign", 1.0)))
		pv.transform.origin = t.origin
		if s.get("slide") is Dictionary:
			pv.transform.origin += AircraftModel.slide_dir(inst, pv, s.slide.dir) * ModelDrives.slide_m(n, s, f)


## Mesh vertices under the pivot (not nested pivots) in the glb root's space (glTF: +Y up), and its triangles.
func _geom(inst: Node3D, pivot: String) -> Array:
	var verts := PackedVector3Array()
	var tris := []
	for mi in inst.find_child("pivot_" + pivot, true, false).find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != inst:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for k in (mi as MeshInstance3D).mesh.get_surface_count():
			var a := (mi as MeshInstance3D).mesh.surface_get_arrays(k)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var off := verts.size()
			for p in v:
				verts.append(xf * p)
			for i in range(0, idx.size(), 3):
				tris.append([verts[off + idx[i]], verts[off + idx[i + 1]], verts[off + idx[i + 2]]])
	return [verts, tris]


## Fairing vertices that have a flap below them: the flap has passed through the fairing.
func _through(fair: PackedVector3Array, flap_tris: Array) -> int:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in fair:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var near := []
	for t in flap_tris:  # only the flap triangles over the fairing's footprint
		var tl := Vector2(minf(minf(t[0].x, t[1].x), t[2].x), minf(minf(t[0].z, t[1].z), t[2].z))
		var th := Vector2(maxf(maxf(t[0].x, t[1].x), t[2].x), maxf(maxf(t[0].z, t[1].z), t[2].z))
		if tl.x <= hi.x and th.x >= lo.x and tl.y <= hi.y and th.y >= lo.y:
			near.append(t)
	var n := 0
	for p in fair:
		for t in near:
			if Geometry3D.ray_intersects_triangle(p, Vector3.DOWN, t[0], t[1], t[2]) != null:
				n += 1
				break
	return n


## The A320 flap track fairings ("canoes") and the pylons' aft fairings are pivots that drop with the flaps, and the
## flaps run aft and down their tracks (upstream's rotate + translate): at every flap setting no fairing vertex has a flap
## below it. Before, the fairings were part of the static body and the flaps only turned, so CONF 2 to FULL passed through
## them (tens of vertices each).
func test_a320_flaps_clear_their_fairings() -> String:
	var r := _rig("a320")
	var f: FDM = r[0]
	var surf: Dictionary = r[1]
	var inst: Node3D = r[2]
	var bad := []
	var base := {}
	for side in FLAP_FAIRINGS:
		for k in FLAP_FAIRINGS[side] + ["flap_%s1" % side, "flap_%s2" % side]:
			if not surf.has(k) or inst.find_child("pivot_" + k, true, false) == null:
				bad.append("no %s pivot / model.surfaces entry" % k)
	for deg in [10.0, 15.0, 20.0, 35.0]:
		if not bad.is_empty():
			break
		f.fcs.flap_deg = deg
		_pose(inst, surf, f, base)
		for side in FLAP_FAIRINGS:
			var flap_tris: Array = _geom(inst, "flap_%s1" % side)[1] + _geom(inst, "flap_%s2" % side)[1]
			for k in FLAP_FAIRINGS[side]:
				var n := _through(_geom(inst, k)[0], flap_tris)
				if n > 0:
					bad.append("flap %.0f deg: %d vertices of %s under a flap" % [deg, n, k])
	inst.free()
	return "" if bad.is_empty() else "\n".join(bad)
