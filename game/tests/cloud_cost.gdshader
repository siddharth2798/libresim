shader_type canvas_item;
// Cost probe (tests/debug_cloud_cost.gd): every pixel calls the raymarch's density() `calls` times along a slanted line
// through the layer (60 m steps, the mip a march of that step uses). run 0 does the same loop without density(), so
// the difference between runs is density()'s own cost.
#include "res://world/cloud_density.gdshaderinc"

uniform int calls = 24;
uniform float run = 1.0;

void fragment() {
	vec3 p = vec3(FRAGCOORD.xy * 7.0, cloud_base + 20.0);
	vec3 dp = vec3(37.0, 11.0, (cloud_thick - 40.0) / float(calls));
	float s = 0.0;
	for (int i = 0; i < calls; i++) {
		s += run > 0.5 ? density(p, 60.0) : p.z * 1e-7;
		p += dp;
	}
	COLOR = vec4(vec3(s / float(calls)), 1.0);
}
