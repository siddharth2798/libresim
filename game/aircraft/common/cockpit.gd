class_name Cockpit
extends Node3D
## 3D cockpit. With the aircraft's interior glb (def.path("interior"), e.g. the FlightGear c172p interior, GPL-2.0-or-later)
## and spots, the InstrumentPanel SubViewport gauges are mapped onto small quads at the real instrument positions; otherwise
## a placeholder panel quad + frame. Mouse clicks on a gauge quad are forwarded to the SubViewport (knobs work).
## Child of AircraftModel (local: -Z nose, +Y up, origin = CG). aircraft.json "cockpit":
##   eye         [x, y, z] pilot eye in the glb model frame (x aft, y right, z up from the model origin)
##   panel_mesh  name of the gauge panel's mesh node (round gauges are lifted clear of its bezels)
##   spots       {item name: {"pos": [x,y,z] model frame, "size": face width m, "round": bool, "screen": name, "item": panel item}}
##   screens     {name: {centre, width, height, u_dir, v_dir, normal}} glass displays measured on the glb (model frame, m).
##               A spot whose item (or "screen") names one gets a quad of that size and tilt; other spots are upright
##               quads of "size" wide.
##   levers      {pivot: {drive, map, ...}} moving controls of the interior glb (cockpit_levers.gd); absent = static
##   bar_lamps   the FCU / EFIS green bars (cockpit_bar_lamps.gd);  fcu_lcd  the FCU's LCD strip (fcu_lcd.gd)
## Item names are the InstrumentPanel ones (panel.json): gauges, "radios", "strip", "switches".

const REFRESH := 1.0 / 30.0
const FACE_GAP := 0.0015  # gauge quads sit this far in front of the panel's frontmost surface (m)

var viewport: SubViewport
var panel_ui: InstrumentPanel
var eye := Vector3.ZERO  # local, for the camera
var interior: Node3D
var levers: CockpitLevers  # moving controls (aircraft.json cockpit.levers), null on a static cockpit
var _quads: Array = []  # [MeshInstance3D, Rect2 panel px]
var _acc := 0.0
var _panel_mesh := ""
var _frame := StandardMaterial3D.new()


func build(model: AircraftModel, fallback_eye: Vector3) -> void:
	var def := model.def
	var cfg := def.section("cockpit")
	viewport = SubViewport.new()
	viewport.size = Vector2i(InstrumentPanel.natural_size())
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	panel_ui = InstrumentPanel.new()
	panel_ui.size = InstrumentPanel.natural_size()
	viewport.add_child(panel_ui)
	var rects := InstrumentPanel.rects()
	var spots: Dictionary = cfg.get("spots", {})
	_panel_mesh = str(cfg.get("panel_mesh", ""))
	eye = fallback_eye
	if ResourceLoader.exists(def.path("interior")):
		interior = ScenePreload.scene(def.path("interior")).instantiate()  # loaded in the background since Fly (ui/scene_preload.gd)
		interior.transform = model.fg_transform()
		add_child(interior)
		AircraftModel.fix_glass(interior)
		if cfg.has("eye"):
			eye = model.fg_to_local(_vec(cfg.eye))
		if cfg.get("levers") is Dictionary:
			levers = CockpitLevers.new()
			add_child(levers)
			levers.build(interior, cfg.levers)
	if interior != null and not spots.is_empty():
		var drawn := model.drawn_transform()  # quads are laid out upright in the drawing, then turned with it
		var front := _panel_front()
		var eye_d := drawn.affine_inverse() * eye
		for k in spots:
			var item := str(spots[k].get("item", k))  # "item": the panel item a second spot (the first officer's) shows
			if not rects.has(item):
				continue
			var r: Rect2 = rects[item]
			var w: float = spots[k].size
			var pos := _dir(spots[k].pos) + Vector3(0, 0, 0.004)
			var s := 1.0
			if spots[k].get("round", false) and not is_nan(front) and front + FACE_GAP > pos.z:
				# the panel's bezels stand proud of the nominal face plane and would clip the gauge:
				# lift the quad clear of them and shrink it so it looks the same size from the eye
				var lifted := Vector3(pos.x, pos.y, front + FACE_GAP)
				s = (eye_d - lifted).length() / (eye_d - pos).length()
				pos = lifted
			var sc = cfg.get("screens", {}).get(str(spots[k].get("screen", k)))
			if sc is Dictionary:
				var u := _dir(sc.u_dir)
				var v := _dir(sc.v_dir)
				var n := _dir(sc.normal)
				_add_quad(drawn * Transform3D(Basis(u, v, n), _dir(sc.centre) + n * 0.003), Vector2(sc.width, sc.height), r)
				continue
			_add_quad(drawn * Transform3D(Basis(), pos), Vector2(w, w * r.size.y / r.size.x) * s, r)
	else:
		_build_placeholder(fallback_eye)
	var lighting := CockpitLighting.new()
	add_child(lighting)
	lighting.setup(_quads, [rects["radios"]] if interior != null and not spots.is_empty() and rects.has("radios") else [], eye, def.id)
	var precision := CockpitPrecision.new()  # after the lighting has made its materials: rigid to the eye in cruise
	add_child(precision)
	precision.build(model, self)
	if interior != null:
		_build_glareshield(model, cfg)


## The FCU / EFIS green bars (CockpitBarLamps) and the FCU's LCD strip (FcuLcd), after the lighting has bound its materials.
func _build_glareshield(model: AircraftModel, cfg: Dictionary) -> void:
	if cfg.get("bar_lamps") is Dictionary:
		var bars := CockpitBarLamps.new()
		bars.name = "BarLamps"
		add_child(bars)
		bars.build(interior, cfg.bar_lamps)
	if cfg.get("fcu_lcd") is Dictionary:
		var lcd := FcuLcd.new()
		lcd.name = "FcuLcd"
		add_child(lcd)
		lcd.build(model, interior, cfg.fcu_lcd)


## A model-frame direction (x aft, y right, z up) in the aircraft's local frame (x right, y up, z aft).
func _dir(a: Array) -> Vector3:
	return Vector3(a[1], a[2], a[0])


func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Drawing-frame z of the frontmost (toward the pilot) point of the gauge panel mesh, NAN if there is none.
func _panel_front() -> float:
	var best := NAN
	if _panel_mesh == "":
		return NAN
	for mi in interior.find_children(_panel_mesh, "MeshInstance3D", true, false):
		var t: Transform3D = (mi as MeshInstance3D).transform
		var p := mi.get_parent()
		while p != null and p != interior:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var z := (Transform3D(AircraftModel.glb_basis({})) * t * (mi as MeshInstance3D).get_aabb()).end.z
		best = z if is_nan(best) else maxf(best, z)
	return best


func _add_quad(at: Transform3D, size: Vector2, r: Rect2) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = viewport.get_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var vs := InstrumentPanel.natural_size()
	m.uv1_offset = Vector3(r.position.x / vs.x, r.position.y / vs.y, 0)
	m.uv1_scale = Vector3(r.size.x / vs.x, r.size.y / vs.y, 1)
	mi.material_override = m
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_quads.append([mi, r])


func _build_placeholder(e: Vector3) -> void:
	var vs := InstrumentPanel.natural_size()
	var w := 1.05
	_add_quad(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), e + Vector3(0.12, -0.27, -0.72)), Vector2(w, w * vs.y / vs.x), Rect2(Vector2.ZERO, vs))
	_frame.albedo_color = Color(0.11, 0.11, 0.12)
	_box(e + Vector3(0.0, -0.27 + 0.22 + 0.04, -0.82), Vector3(1.3, 0.06, 0.32))
	for s in [-1.0, 1.0]:
		_box(e + Vector3(s * 0.56, 0.12, -0.78), Vector3(0.05, 0.75, 0.05), Vector3(0, 0, s * -0.35))


func _box(p: Vector3, s: Vector3, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = _frame
	mi.position = p
	mi.rotation = rot
	add_child(mi)


func _process(dt: float) -> void:
	_acc += dt
	if _acc >= REFRESH:
		_acc = fmod(_acc, REFRESH)  # keep the remainder (35-50 fps still gives 30 Hz); a long hitch drops whole periods, no burst
		if str(Props.get_v("view/mode", "")) == "Cockpit":  # the 3D panel is only seen from inside
			panel_ui.refresh()
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## The corners of panel item `item`'s face in the world (a lesson's ring, training/look_marker.gd); empty when it is not there.
func item_corners(item: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r: Rect2 = InstrumentPanel.rects().get(item, Rect2())
	for q in _quads:
		if q[1] == r and r.has_area():
			var mi: MeshInstance3D = q[0]
			var h := (mi.mesh as QuadMesh).size * 0.5
			for c in [Vector3(-h.x, -h.y, 0), Vector3(h.x, -h.y, 0), Vector3(h.x, h.y, 0), Vector3(-h.x, h.y, 0)]:
				out.append(mi.global_transform * c)
			break
	return out


func hits_glass(cam: Camera3D, screen: Vector2) -> bool:
	return _hit(cam, screen) != null


func panel_hit(cam: Camera3D, screen: Vector2) -> Variant:
	return _hit(cam, screen)


func lever_items() -> Array:
	return levers._items if levers != null else []


## Forward a mouse event from the main viewport to the panel if it hits a gauge quad.
func forward_mouse(e: InputEventMouse, cam: Camera3D) -> bool:
	var hit = _hit(cam, e.position)
	if hit == null:
		return false
	var ev: InputEventMouse = e.duplicate()
	ev.position = hit.at
	ev.global_position = ev.position
	viewport.push_input(ev)
	return true


## Type into the MCDU when the pointer is over its quad. Letters stay flight keys everywhere else.
func forward_key(e: InputEventKey, cam: Camera3D) -> bool:
	if not MCDU.wants_key(e):
		return false
	var owner := cam.get_viewport().gui_get_focus_owner()
	if owner is LineEdit:
		return false
	var rects := InstrumentPanel.rects()
	if not rects.has("mcdu"):
		return false
	var hit = _hit(cam, cam.get_viewport().get_mouse_position())
	if hit == null or not (hit.rect as Rect2).intersects(rects.mcdu):
		return false
	var unit := panel_ui.get_node_or_null("mcdu")
	return unit != null and unit.has_method("type_key") and unit.type_key(e)


## The panel rect under `screen`, and the pixel inside it. Null when the ray misses every quad.
func _hit(cam: Camera3D, screen: Vector2) -> Variant:
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	for item in _quads:
		var mi: MeshInstance3D = item[0]
		var r: Rect2 = item[1]
		var xf := mi.global_transform
		var n := xf.basis.z.normalized()
		var denom := dir.dot(n)
		if absf(denom) < 1e-4:
			continue
		var t := (xf.origin - from).dot(n) / denom
		if t <= 0.0:
			continue
		var local := xf.affine_inverse() * (from + dir * t)
		var qs: Vector2 = (mi.mesh as QuadMesh).size
		var uv := Vector2(local.x / qs.x + 0.5, 0.5 - local.y / qs.y)
		if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
			continue
		return {"rect": r, "at": r.position + uv * r.size}
	return null
