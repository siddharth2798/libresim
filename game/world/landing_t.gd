class_name LandingT
extends RefCounted
## Landing direction indicator (A14 5.1.2, Fig 5-1): a white T of 4 m x 0.4 m arms on a low frame; aircraft land along the
## stem toward the cross bar. Where the AIP places one (runways.json "aerodromes" ldi x, y; tools/09_runways.py) or, where
## it lists one in words only, at the site estimated from them (ldi "est"; tools/ref/aerodromes_aip.json), outlined
## by white lights when it is lit (A14 5.1.2.4: at night, illuminated or outlined by white lights). Its landing direction:
## the AIP's (heading_true), else the end of the first runway that lands most into the prevailing wind
## (RunwayMarkings.busy_end).

const ARM := 4.0
const BAR := 0.4
const LIFT := 0.3  # top of the T above the ground


## The T's centre (ENU) and landing direction (unit ENU), or [] when runways.json has no site for it.
static func site(ldi: Dictionary, runways: Array) -> Array:
	if not ldi.has("x") or runways.is_empty():
		return []
	var hdg := float(ldi.get("heading_true", -1.0))
	if hdg < 0.0:
		var rw: Dictionary = runways[0]
		hdg = float(rw.ends[RunwayMarkings.busy_end(rw)].heading_true)
	return [Vector2(float(ldi.x), float(ldi.y)), Vector2(sin(deg_to_rad(hdg)), cos(deg_to_rad(hdg)))]


## Bars [centre, along-direction half length, across half width] of a T at c landing along d: cross bar at the head.
static func bars(c: Vector2, d: Vector2) -> Array:
	var side := Vector2(d.y, -d.x)
	return [[c + d * (ARM * 0.5 - BAR * 0.5), side, ARM * 0.5, BAR * 0.5], [c, d, ARM * 0.5, BAR * 0.5]]


## The outline lights (white, omnidirectional, low) of a lit T into s: both bar ends and the stem's foot.
static func add_lights(c: Vector2, d: Vector2, hf: Callable, s: LightSet) -> void:
	var side := Vector2(d.y, -d.x)
	var head := c + d * (ARM * 0.5 - BAR * 0.5)
	for p: Vector2 in [head + side * ARM * 0.5, head - side * ARM * 0.5, head, c - d * ARM * 0.5, c]:
		s.add(p.x, p.y, hf.call(p.x, p.y) + LIFT + 0.1, Color(1.0, 0.95, 0.85), Vector2.ZERO, 0.0, 0.0, false, 0.0, 0.6)


## One MultiMesh of the two white bars (anchor: the airport's ENU anchor, as LightSet).
static func mesh(c: Vector2, d: Vector2, hf: Callable, anchor: Vector2) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.9)
	mat.roughness = 0.8
	bm.material = mat
	mm.mesh = bm
	var bs := bars(c, d)
	mm.instance_count = bs.size()
	var h: float = hf.call(c.x, c.y)
	for k in bs.size():
		var p: Vector2 = bs[k][0]
		var ax: Vector2 = bs[k][1]
		var x := Vector3(ax.x, 0.0, -ax.y) * float(bs[k][2]) * 2.0  # render frame: x east, z south
		var z := Vector3(ax.y, 0.0, ax.x) * float(bs[k][3]) * 2.0
		var b := Basis(x, Vector3(0.0, 0.15, 0.0), z)
		mm.set_instance_transform(k, Transform3D(b, Vector3(p.x - anchor.x, h + LIFT - 0.075, -(p.y - anchor.y))))
	var mi := MultiMeshInstance3D.new()
	mi.name = "landing_t"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	VisRanges.auto(mi)
	return mi
