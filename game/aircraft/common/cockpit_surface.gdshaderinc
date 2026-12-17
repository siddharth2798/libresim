// Cockpit surfaces (aircraft/common/cockpit_surface.gd converts the cockpit's StandardMaterial3D surfaces to these).
// Same look as the StandardMaterial3D features the cockpit glbs use (albedo, roughness, metallic, specular, AO,
// additive emission, alpha), plus:
// 1. Camera-relative position in the cockpit view (cockpit_precise.gdshaderinc), so the cockpit stays rigid at altitude.
// 2. Anisotropic filtering, so placards stay readable at grazing angles (the overhead seen from the seat).
// 3. Display quads (unshaded) average four taps across the pixel: their SubViewport has no mipmaps.
// 4. CKPT_DETAIL (cockpit_lit_detail.gdshader): surface detail from a tiling map on UV2 (metres): RG = detail normal,
//    B = albedo variation, A = roughness variation (0.5 = none), plus grime (G) and edge wear (B) from the baked AO
//    atlas, multi-bounce AO and the sun's bounce inside the cabin (global ckpt_bounce), so light surfaces stay light and
//    warm in shade. Set per material by CockpitSurface.make from aircraft.json cockpit.surface_detail (the C208).
// Variant switches, #defined before the #include: CKPT_LIT (else unshaded), CKPT_ALPHA, CKPT_DETAIL (with CKPT_LIT).

#include "res://aircraft/common/cockpit_precise.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
#ifdef CKPT_LIT
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D texture_roughness : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 roughness_texture_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D texture_metallic : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 metallic_texture_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float specular : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D texture_ambient_occlusion : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 ao_texture_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float ao_light_affect : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D texture_emission : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float emission_energy = 0.0;
#endif
#ifdef CKPT_DETAIL
uniform sampler2D texture_detail : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_tiles = 8.0;        // tiles a metre
uniform float detail_normal = 0.0;       // NORMAL_MAP_DEPTH
uniform float detail_albedo = 0.0;       // albedo * (1 + this * (B - 0.5) * 2)
uniform float detail_rough = 0.0;        // roughness * (1 + this * (A - 0.5) * 2)
uniform float detail_grime = 0.0;        // how much of the atlas grime mask darkens and dulls this material
uniform float detail_wear = 0.0;         // how much of the atlas edge-wear mask shows
uniform vec3 wear_color : source_color = vec3(0.3);
uniform float wear_roughness = 0.35;
global uniform vec3 ckpt_bounce;         // sunlight (linear colour * energy), CockpitPrecision.sun_bounce; 0 at night
const float CABIN_BOUNCE = 0.06;        // share of it bounced onto every cabin surface by the sunlit seats, panel, floor
#endif

void vertex() {
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	CKPT_PRECISE_MODELVIEW
}

void fragment() {
#ifdef CKPT_LIT
	vec4 albedo_tex = texture(texture_albedo, UV);
#else
	// Display quads show a SubViewport, which has no mipmaps: from the seat its text is 2-3 texels a pixel and
	// shimmered. Four taps across this pixel's footprint; zoomed in (footprint under a texel) it is one plain sample.
	vec2 qx = dFdx(UV) * 0.25;
	vec2 qy = dFdy(UV) * 0.25;
	vec4 albedo_tex = 0.25 * (texture(texture_albedo, UV + qx + qy) + texture(texture_albedo, UV - qx - qy)
			+ texture(texture_albedo, UV + qx - qy) + texture(texture_albedo, UV - qx + qy));
#endif
	ALBEDO = albedo.rgb * albedo_tex.rgb;
#ifdef CKPT_ALPHA
	ALPHA = albedo.a * albedo_tex.a;
#endif
#ifdef CKPT_LIT
	METALLIC = metallic * dot(texture(texture_metallic, UV), metallic_texture_channel);
	ROUGHNESS = roughness * dot(texture(texture_roughness, UV), roughness_texture_channel);
	SPECULAR = specular;
#ifdef CKPT_DETAIL
	vec4 masks = texture(texture_ambient_occlusion, UV);  // R = AO, G = grime, B = edge wear (c208_interior_masks.py)
	vec4 det = texture(texture_detail, UV2 * detail_tiles);
	float grime = masks.g * detail_grime;
	float wear = masks.b * detail_wear;
	ALBEDO *= 1.0 + detail_albedo * (det.b - 0.5) * 2.0;
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.62, 0.58, 0.52), grime);
	ALBEDO = mix(ALBEDO, wear_color, wear);
	ROUGHNESS = clamp(ROUGHNESS * (1.0 + detail_rough * (det.a - 0.5) * 2.0) + grime * 0.12, 0.04, 1.0);
	ROUGHNESS = mix(ROUGHNESS, wear_roughness, wear);
	NORMAL_MAP = vec3(det.rg, 1.0);
	NORMAL_MAP_DEPTH = detail_normal * (1.0 - 0.6 * wear);
#endif
	AO = dot(texture(texture_ambient_occlusion, UV), ao_texture_channel);
#ifdef CKPT_DETAIL
	// Multi-bounce AO (Jimenez et al. 2016): a closed cabin's shade is lit by light bounced off its own walls, so a
	// light, warm surface stays light and warm in shade instead of turning to the sky's blue grey; dark surfaces keep
	// their AO. Godot's AO is one number: its brightest channel goes to AO, the colour ratio into the albedo.
	vec3 mb = max(vec3(AO), (((2.0404 * ALBEDO - 0.3324) * AO + (0.6417 - 4.7951 * ALBEDO)) * AO
			+ (2.7552 * ALBEDO + 0.6903)) * AO);
	float mbm = max(max(mb.r, mb.g), max(mb.b, 0.001));
	ALBEDO *= mb / mbm;
	AO = mbm;
#endif
	AO_LIGHT_AFFECT = ao_light_affect;
	EMISSION = (emission.rgb + texture(texture_emission, UV).rgb) * emission_energy;
#ifdef CKPT_DETAIL
	EMISSION += ALBEDO * ckpt_bounce * (CABIN_BOUNCE * AO);  // the cabin's own bounce light: warm, gone at night
#endif
#endif
}
