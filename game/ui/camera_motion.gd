class_name CameraMotion
extends RefCounted
## Chase-camera lag, the cockpit seat dip, the free camera's step and the tower spot. Kept off CameraRig so that script
## stays under 300 lines.


## One step of the free camera (ENU, keys WASD / Q E, Shift x5), kept 1.5 m above the terrain. `b`: its look basis.
static func free_step(enu: Vector3, b: Basis, speed: float, dt: float, tq: TerrainQuadtree) -> Vector3:
	var mv := Vector3(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var d := b * mv.limit_length(1.0) * speed * dt * (5.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	enu += Vector3(d.x, -d.z, d.y)
	if tq:
		enu.z = maxf(enu.z, tq.height_at(enu.x, enu.y) + 1.5)
	return enu


## The tower camera spot (ENU) of the airport nearest `w`: ~200 m off its reference point, 30 m up.
static func nearest_tower(airports: Array, w: Vector3) -> Vector3:
	var best := Vector3(w.x + 300.0, w.y, w.z)
	var bd := INF
	for a in airports:
		var d: float = Vector2(a.enu.x, a.enu.y).distance_to(Vector2(w.x, w.y))
		if d < bd:
			bd = d
			best = a.enu + Vector3(150.0, 150.0, 30.0)
	return best


## One chase-camera step. `back` is the aircraft's horizontal aft direction; the smoothed copy eases toward it at
## `follow` 1/s (cornering lag). The extra distance is ground speed / follow, eased over about a second, so a speed
## change or a long frame does not zoom the picture. A zero smoothed direction snaps to `back`.
static func chase_step(back_s: Vector3, trail: float, back: Vector3, speed: float, follow: float, dt: float) -> Dictionary:
	var k := 1.0 - exp(-maxf(follow, 0.0) * maxf(dt, 0.0))
	var b := back
	if back_s.length() > 0.1:
		b = back_s.lerp(back, k)
		b = b.normalized() if b.length() > 0.1 else back
	var target := 0.0 if follow <= 0.0 else speed / follow
	var trail_k := 1.0 - exp(-maxf(dt, 0.0) / 1.2)
	return {"back": b, "trail": lerpf(trail, target, trail_k)}


## One step of the cockpit eye. It sags a few centimetres when the vertical load rises and eases back,
## so the touchdown is a dip rather than the picture stopping dead. Returns [offset m, rate m/s].
static func seat_step(offset: float, vel: float, nz: float, dt: float) -> Vector2:
	var target := clampf((1.0 - nz) * 0.028, -0.04, 0.015)
	var acc := (target - offset) * 55.0 - vel * 8.0
	vel += acc * dt
	offset = clampf(offset + vel * dt, -0.045, 0.02)
	return Vector2(offset, vel)


## The cockpit eye in the aircraft frame: the mouse-look offset on the -0.12 rad rest pitch, raised by the seat dip.
## Zoomed in, the dip shrinks with the field of view (full at 70 deg and wider). A 2 mm head movement would otherwise
## sweep a 15 deg view of the overhead by about 10 px, a bob the eye does not see while it studies one panel.
static func cockpit_eye(eye: Vector3, look: Vector2, seat: float, fov_deg: float) -> Transform3D:
	var k := clampf(fov_deg / 70.0, 0.0, 1.0)
	return Transform3D(Basis.from_euler(Vector3(look.y - 0.12, look.x, 0.0)), eye + Vector3.UP * seat * k)
