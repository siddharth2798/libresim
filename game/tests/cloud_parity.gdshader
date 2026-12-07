shader_type canvas_item;
// Parity probe (tests/debug_cloud_parity.gd): pixel i holds the GPU cloud density at pts[i], from the same density()
// as the raymarch (world/cloud_density.gdshaderinc), at mip 0 (a 1 m step). G holds a constant so the readback can
// check that nothing (sRGB, tonemapping) changed the values on the way.
#include "res://world/cloud_density.gdshaderinc"

uniform vec3 pts[96];

void fragment() {
	int i = clamp(int(FRAGCOORD.x), 0, 95);
	COLOR = vec4(density(pts[i], 1.0), 0.5, 0.0, 1.0);
}
