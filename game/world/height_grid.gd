class_name HeightGrid
extends RefCounted
## Height inside one r16 height tile ((n + 1)^2 uint16 LE, row 0 = south), interpolated as the terrain mesh draws it: two
## triangles per cell split along the (i+1, j)-(i, j+1) diagonal (TerrainMesh). Shared by the flight model's ground
## (TerrainTileCache.height_at) and tree placement (TreeSampler), so both stand on the drawn surface.


## Raw (unscaled) height at fractional sample (fx, fy) of a tile with n cells per edge.
static func sample(b: PackedByteArray, n: int, fx: float, fy: float) -> float:
	var i := clampi(floori(fx), 0, n - 1)
	var j := clampi(floori(fy), 0, n - 1)
	var u := fx - i
	var v := fy - j
	var w := n + 1
	var h00 := b.decode_u16((j * w + i) * 2)
	var h10 := b.decode_u16((j * w + i + 1) * 2)
	var h01 := b.decode_u16(((j + 1) * w + i) * 2)
	var h11 := b.decode_u16(((j + 1) * w + i + 1) * 2)
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)
