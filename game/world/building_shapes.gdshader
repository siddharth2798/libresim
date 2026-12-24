shader_type spatial;
render_mode fog_disabled, cull_disabled;  // haze applied below, as building.gdshader; thin roofs are seen from below
// Verandahs and upper rooms (world/building_shapes.gd, tools/building/shapes.py), one MultiMesh per cell. UV.x = part
// (0 roof, 1 wall, 2 opening, 3 parapet line). INSTANCE_CUSTOM = pid * 4 + roof kind, the two wall-height bytes of the
// house and its mean roof grey (0-255): the same seed as the house in building.gdshader, so the colours match it.
// Faces are lit by a derivative normal faced to the viewer, as building.gdshader (the Compatibility renderer too).

global uniform vec3 fog_color;
global uniform float haze_density;
#include "res://world/curvature.gdshaderinc"
#include "res://world/haze_sky.gdshaderinc"
global uniform float wetness;
global uniform vec2 pattern_origin;
uniform float night = 0.0;

varying vec3 v_world;
varying float v_dist;
varying flat vec4 v_house;
varying float v_part;

void vertex() {
	v_house = INSTANCE_CUSTOM;
	v_part = UV.x;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(pattern_origin.x, 0.0, -pattern_origin.y);
	v_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += curve_local(MODEL_MATRIX, curve_drop((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

#include "res://world/building_common.gdshaderinc"
#include "res://world/building_palette.gdshaderinc"
#include "res://world/building_roof.gdshaderinc"

void fragment() {
	vec3 n_world = normalize(cross(dFdx(v_world), dFdy(v_world)));
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
	float s = floor(v_house.x + 0.5);
	float kind = mod(s, 4.0);
	float raw = floor(v_house.y + 0.5) + 256.0 * floor(v_house.z + 0.5);
	float cls = mod(raw, 16.0);
	float id = building_id(floor(s / 4.0), wall_height(raw));
	vec3 img = vec3(v_house.w / 255.0);
	vec3 wall = wall_colour(cls, 0.0, id) * (0.9 + 0.2 * rb(id, 2.0));
	vec3 col;
	if (v_part < 0.5) {
		col = kind > 2.5 ? flat_roof_colour(cls, rb(id, 10.0), img) * (0.86 + 0.28 * vnoise(v_world.xz * 0.33 + id * 40.0))
			: pitched_roof(kind * ROOF_KIND_STEP, cls, id, img, v_world, n_world);
	} else if (v_part < 1.5) {
		col = wall * (0.86 + 0.12 * vnoise(v_world.xz * 0.6 + v_world.y));
	} else if (v_part < 2.5) {
		col = vec3(0.03, 0.045, 0.06) + fog_color * 0.05;
	} else {
		col = mix(wall * 1.2, look_cap.rgb * 1.15, look_cap.a);
	}
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), 0.45 * night);
	col *= mix(1.0, 0.72, wetness);
	float haze = 1.0 - exp(-v_dist * haze_density);
	ALBEDO = col * (1.0 - haze);
	EMISSION = haze_color(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * haze;
	ROUGHNESS = mix(0.85, 0.4, wetness);
	SPECULAR = 0.4 * (1.0 - haze);
}
