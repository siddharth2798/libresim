class_name CloudShape
extends RefCounted
## The cloud shape of docs/CLOUD-PLAN.md C1, shared by the shader and its CPU twin: 3D erosion noise (billowy
## cauliflower edges that change with height), a curl warp of the coverage lookup (edges swirl instead of repeating),
## per-cell tops inside the 900 m slab and a lean downwind with the wind shear. The numbers below are repeated in
## world/cloud_density.gdshaderinc (tests/test_cloud_shape.gd compares them); the noise is built once here, on a
## worker thread (start), and both the GPU textures (CloudLayer) and the CPU samplers (CloudField.density) read the
## same bytes, so the cloud the aircraft meets is the cloud on screen.
## Build cost, measured on Apple M4 only: about 35 ms for the 64^3 cellular noise, 10 ms for the Perlin one, plus the
## GDScript mix and mipmaps; off the main thread, so no disk cache (PERFORMANCE-RULES 5 asks for one above ~50 ms
## on the main thread). Memory: 64^3 L8 + mipmaps ~300 KB, the shape map 256^2 RGBA8 + mipmaps ~350 KB.

const DETAIL_N := 64  # 3D erosion noise: DETAIL_N^3 voxels, L8, seamless
const DETAIL_M := 1500.0  # m: one tile of the 3D noise (voxels of ~23 m)
const SHAPE_N := 256  # shape map: R, G curl warp (0.5 = none), B per-cell top; tiles with the coverage noise (TILE_M)
const TILE_M := 9000.0  # m: the coverage noise tile (CloudField.TILE_M)
const CURL_M := 220.0  # m: largest sideways warp of the lookups (at the layer top; half of it at the base)
const TOP_MIN := 0.45  # lowest per-cell top, as a share of the 900 m slab (the highest is the slab top)
## C2 (taller cumulus): the shape is measured in metres from the base, so the 900 m slab keeps the C1 shape exactly
## and a 2.5 km slab (CloudField.slab_m) adds tall cells instead of stretching every cell.
const SLAB_REF_M := 900.0  # the reference slab (CloudField.THICK): the shear lean and curl growth are per this height
const TOP_MIN_M := 405.0  # m: lowest per-cell top (TOP_MIN x SLAB_REF_M)
const TOP_POW_M := 1600.0  # m of slab above the reference per +1 of the top exponent: a 2.5 km slab squares the field,
## so most cells stay under about 1 km and a few tower to the top
const BASE_RAMP_M := 90.0  # m: the flat base fades in over this height (0.1 of the 900 m slab)
const CORE_W := 0.6  # in a 2.5 km slab, the cell top follows the coverage core this much (towers grow from strong cells)
const CORE_LO := 0.6  # raw coverage noise where a core starts counting ...
const CORE_HI := 0.9  # ... and where it counts fully
const EROSION := 0.32  # erosion depth of the 2D detail noise (as before C1)
const EROSION_3D := 0.8  # deeper erosion by the 3D noise, so the billows show at a distance ...
const SHARP_3D := 4.0  # ... with a firmer edge (the 2D path's ramp is 2.2); the mean erosion is added back, so the
## 3D shape covers about as much sky as the 2D one: bias (EROSION_3D - EROSION) x 0.5 (the noise's mean is ~0.5)
const SHEAR_S := 45.0  # s: 900 m up, cloud leans this many metres downwind per m/s of wind difference aloft vs surface
const SHEAR_MAX := 400.0  # m: cap on that lean per 900 m (at most ~24 degrees; a 2.5 km tower leans proportionally more)
const CELL_W := 0.7  # share of the cellular (billow) noise in the detail, the rest Perlin fbm

static var _task := -1
static var _built := false
static var _detail_levels: Array[PackedByteArray] = []  # every mip level (m^3 bytes, x fastest), level 0 first
static var _detail: PackedByteArray  # level 0, x fastest, then y, then z
static var _shape: PackedByteArray  # level 0 RGBA8


## Starts building the noise on a worker thread (once). CloudLayer calls it when the flight scene loads.
static func start() -> void:
	if _built or _task != -1:
		return
	_task = WorkerThreadPool.add_task(_build, false, "cloud shape noise")


## True once the noise exists (never blocks).
static func is_ready() -> bool:
	if not _built and _task != -1 and WorkerThreadPool.is_task_completed(_task):
		_join()
	return _built


## Makes sure the noise exists: waits for the worker or builds it here. The CPU twin calls it on first use.
static func ensure() -> void:
	if _built:
		return
	if _task == -1:
		_build()
		_built = true
	else:
		_join()


static func _join() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_built = true


static func _build() -> void:
	_build_detail()
	_build_shape()


## Inverted cellular fbm (round billows) mixed with Perlin fbm, normalised, with box-filtered mipmaps.
static func _build_detail() -> void:
	var n := DETAIL_N
	var c := FastNoiseLite.new()
	c.seed = 11
	c.noise_type = FastNoiseLite.TYPE_CELLULAR
	c.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	c.frequency = 4.0 / n
	c.fractal_type = FastNoiseLite.FRACTAL_FBM
	c.fractal_octaves = 3
	var p := FastNoiseLite.new()
	p.seed = 12
	p.noise_type = FastNoiseLite.TYPE_PERLIN
	p.frequency = 3.0 / n
	p.fractal_octaves = 3
	var ci := c.get_seamless_image_3d(n, n, n, true, 0.1, true)
	var pi := p.get_seamless_image_3d(n, n, n, false, 0.1, true)
	var lvl0 := PackedByteArray()
	lvl0.resize(n * n * n)
	for z in n:
		var a: PackedByteArray = (ci[z] as Image).get_data()
		var b: PackedByteArray = (pi[z] as Image).get_data()
		var o := z * n * n
		for i in n * n:
			lvl0[o + i] = roundi(CELL_W * a[i] + (1.0 - CELL_W) * b[i])
	var levels: Array[PackedByteArray] = [lvl0]
	var cur := lvl0
	var m := n
	while m > 1:
		cur = _halve(cur, m)
		m /= 2
		levels.append(cur)
	_detail = lvl0
	_detail_levels = levels


## Next mip level of an m^3 volume: the mean of each 2x2x2 block.
static func _halve(v: PackedByteArray, m: int) -> PackedByteArray:
	var h := m / 2
	var out := PackedByteArray()
	out.resize(h * h * h)
	for z in h:
		for y in h:
			for x in h:
				var i := (2 * z * m + 2 * y) * m + 2 * x
				var s := v[i] + v[i + 1] + v[i + m] + v[i + m + 1]
				i += m * m
				s += v[i] + v[i + 1] + v[i + m] + v[i + m + 1]
				out[(z * h + y) * h + x] = (s + 4) / 8
	return out


## R, G: the coverage noise's gradient turned 90 degrees (a curl: it swirls along the cloud edges, it does not push
## cloud in or out), scaled to +-1 by its largest value. B: a per-cell top field, its own noise at cell size. A: a per-cell
## life phase (CloudCycle.life, C4), another noise at cell size (continuous, so neighbouring cells drift apart smoothly).
static func _build_shape() -> void:
	var w := SHAPE_N
	var lo: PackedByteArray = CloudField._image(0.012, 4, 1).get_data()  # the coverage noise itself
	var top: PackedByteArray = CloudField._image(0.018, 2, 3).get_data()
	var phase: PackedByteArray = CloudField._image(0.018, 2, 4).get_data()  # A: each cell's life phase (CloudCycle, C4)
	var gx := PackedFloat32Array()
	var gy := PackedFloat32Array()
	gx.resize(w * w)
	gy.resize(w * w)
	var big := 1.0
	for y in w:
		for x in w:
			var dx := float(lo[y * w + (x + 1) % w]) - float(lo[y * w + (x + w - 1) % w])
			var dy := float(lo[((y + 1) % w) * w + x]) - float(lo[((y + w - 1) % w) * w + x])
			gx[y * w + x] = dy
			gy[y * w + x] = -dx
			big = maxf(big, maxf(absf(dx), absf(dy)))
	var d := PackedByteArray()
	d.resize(w * w * 4)
	for i in w * w:
		d[i * 4] = clampi(roundi(127.5 + 127.5 * gx[i] / big), 0, 255)
		d[i * 4 + 1] = clampi(roundi(127.5 + 127.5 * gy[i] / big), 0, 255)
		d[i * 4 + 2] = top[i]
		d[i * 4 + 3] = phase[i]
	_shape = d


## GPU textures of the noise (call when is_ready): [shape map ImageTexture, detail ImageTexture3D]. The Images live only
## here: the caches are plain bytes, so nothing static holds a Resource at exit.
static func textures() -> Array:
	ensure()
	var slices: Array[Image] = []
	var m := DETAIL_N
	for lvl in _detail_levels:
		for z in m:
			slices.append(Image.create_from_data(m, m, false, Image.FORMAT_L8, lvl.slice(z * m * m, (z + 1) * m * m)))
		m /= 2
	var t3 := ImageTexture3D.new()
	t3.create(Image.FORMAT_L8, DETAIL_N, DETAIL_N, DETAIL_N, true, slices)
	var img := Image.create_from_data(SHAPE_N, SHAPE_N, false, Image.FORMAT_RGBA8, _shape)
	img.generate_mipmaps()
	return [ImageTexture.create_from_image(img), t3]


## Shape map at tile coordinates uv (bilinear, wrapping, like the GPU sampler at mip 0): (curl x, curl y in -1..1, top 0..1,
## life phase 0..1).
static func shape_at(uv: Vector2) -> Vector4:
	ensure()
	var w := SHAPE_N
	var x := uv.x * w - 0.5
	var y := uv.y * w - 0.5
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - x0
	var fy := y - y0
	var xa := posmod(x0, w)
	var xb := posmod(x0 + 1, w)
	var ya := posmod(y0, w) * w
	var yb := posmod(y0 + 1, w) * w
	var out := Vector4.ZERO
	for k in 4:
		var v := lerpf(lerpf(_shape[(ya + xa) * 4 + k], _shape[(ya + xb) * 4 + k], fx),
			lerpf(_shape[(yb + xa) * 4 + k], _shape[(yb + xb) * 4 + k], fx), fy) / 255.0
		out[k] = v
	return Vector4(out.x * 2.0 - 1.0, out.y * 2.0 - 1.0, out.z, out.w)


## 3D detail noise 0..1 at tile coordinates u (trilinear, wrapping, mip 0).
static func detail_at(u: Vector3) -> float:
	ensure()
	var n := DETAIL_N
	var x := u.x * n - 0.5
	var y := u.y * n - 0.5
	var z := u.z * n - 0.5
	var x0 := floori(x)
	var y0 := floori(y)
	var z0 := floori(z)
	var fx := x - x0
	var fy := y - y0
	var fz := z - z0
	var xa := posmod(x0, n)
	var xb := posmod(x0 + 1, n)
	var ya := posmod(y0, n) * n
	var yb := posmod(y0 + 1, n) * n
	var za := posmod(z0, n) * n * n
	var zb := posmod(z0 + 1, n) * n * n
	var d := _detail
	var a := lerpf(lerpf(d[za + ya + xa], d[za + ya + xb], fx), lerpf(d[za + yb + xa], d[za + yb + xb], fx), fy)
	var b := lerpf(lerpf(d[zb + ya + xa], d[zb + ya + xb], fx), lerpf(d[zb + yb + xa], d[zb + yb + xb], fx), fy)
	return lerpf(a, b, fz) / 255.0


## Per-cell top (m above the base, TOP_MIN_M..slab) for the top field value b in a slab of slab_m; even decks (cover
## 0.8 to 1) flatten out to the slab top. At the 900 m slab this is C1's TOP_MIN..1 share, linear in b; taller slabs
## raise b to a power (1 + extra / TOP_POW_M), so tall cells are the few.
## core: the raw coverage noise there (0..1); in a deep slab tall tops grow from the strongest cores (CORE_W of the
## field, weighted by how far the slab exceeds the reference, so the 900 m slab is unchanged).
static func top_m(b: float, cover: float, slab_m := SLAB_REF_M, core := 0.0) -> float:
	var extra := maxf(slab_m - SLAB_REF_M, 0.0) / TOP_POW_M
	var cw := CORE_W * minf(extra, 1.0)
	var bt := clampf(b * (1.0 - cw) + cw * smoothstep(CORE_LO, CORE_HI, core), 0.0, 1.0)
	return slab_m - (slab_m - TOP_MIN_M) * (1.0 - pow(bt, 1.0 + extra)) * (1.0 - smoothstep(0.8, 1.0, cover))


## top_m as a share of the 900 m slab (C1's form, kept for its tests).
static func top_of(b: float, cover: float) -> float:
	return top_m(b, cover) / SLAB_REF_M


## Lean of the layer top (ENU metres, east / north) for the surface and aloft winds (ENU m/s, the direction the air
## moves): downwind of the surface by SHEAR_S seconds of their difference, capped at SHEAR_MAX. Zero when they match.
static func shear(surface_en: Vector2, aloft_en: Vector2) -> Vector2:
	return ((aloft_en - surface_en) * SHEAR_S).limit_length(SHEAR_MAX)


## shear() for the weather now (weather/wind_*, weather/aloft_*, directions the wind blows FROM).
static func shear_now() -> Vector2:
	return shear(_to_en(Props.get_f("weather/wind_dir_deg"), Props.get_f("weather/wind_kt")),
		_to_en(Props.get_f("weather/aloft_dir_deg"), Props.get_f("weather/aloft_kt")))


static func _to_en(from_deg: float, kt: float) -> Vector2:
	var a := deg_to_rad(from_deg)
	return -Vector2(sin(a), cos(a)) * kt * Units.KT
