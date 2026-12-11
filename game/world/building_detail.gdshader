shader_type spatial;
render_mode fog_disabled;  // haze applied below, as building.gdshader
// Near-detail building clutter (tools/building/clutter.py, world/building_detail.gd): rooftop water tanks, AC units,
// solar heaters, masts, chimneys. CUSTOM0 = colour (rgb) + kind (a: 1 tank, 2 AC, 3 solar, 4 mast, 5 chimney).
// No textures; faces lit by a derivative normal faced to the viewer (as building.gdshader, so the Compatibility
// renderer lights them too). Only drawn within the preset's detail range.

global uniform vec3 fog_color;
global uniform float haze_density;
#include "res://world/curvature.gdshaderinc"
#include "res://world/haze_sky.gdshaderinc"
global uniform float wetness;
uniform float night = 0.0;

varying vec4 v_c0;
varying vec3 v_world;
varying float v_dist;

void vertex() {
	v_c0 = CUSTOM0;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += curve_local(MODEL_MATRIX, curve_drop((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
	float kind = floor(v_c0.a * 255.0 + 0.5);
	vec3 col = v_c0.rgb * v_c0.rgb;  // sRGB-ish palette to linear (cheap)
	float gloss = 0.0;
	if (kind > 2.5 && kind < 3.5) {  // solar panel: dark glass with a frame tone
		gloss = 0.7;
	} else if (kind > 0.5 && kind < 1.5) {  // tank: moulded plastic, faint vertical banding
		col *= 0.9 + 0.1 * sin(v_world.y * 18.0);
		gloss = 0.3;
	}
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), 0.45 * night);
	col *= mix(1.0, 0.72, wetness);
	float haze = 1.0 - exp(-v_dist * haze_density);
	ALBEDO = col * (1.0 - haze);
	EMISSION = haze_color(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * haze;
	ROUGHNESS = mix(mix(0.85, 0.3, gloss), 0.4, wetness);
	SPECULAR = mix(0.4, 0.8, gloss) * (1.0 - haze);
}
