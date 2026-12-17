// Lit opaque cockpit surface with tiling surface detail, grime and wear (cockpit_surface.gdshaderinc, CKPT_DETAIL).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#define CKPT_LIT
#define CKPT_DETAIL
#include "res://aircraft/common/cockpit_surface.gdshaderinc"
