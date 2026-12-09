extends RefCounted
## Layers and the far field (docs/CLOUD-PLAN.md C5): beyond the march the layer keeps its coverage pattern (far_density)
## instead of a flat mean-density veil, the march fades into that same field, and a mid-level altocumulus layer is drawn
## in the sky. Structure only; pictures are muted captures.


func test_far_field_replaces_the_mean_veil() -> String:
	var dens := FileAccess.get_file_as_string("res://world/cloud_density.gdshaderinc")
	var vol := FileAccess.get_file_as_string("res://world/volumetric_clouds.gdshader")
	var march := FileAccess.get_file_as_string("res://world/cloud_march.gdshaderinc")
	if not dens.contains("float far_density(vec3 p, float step_m)"):
		return "the density include must define the far field"
	if not dens.contains("textureLod(noise_lo, q, max(log2(step_m / LO_TEXEL), FAR_LOD))") or not dens.contains("shear * (hm / SLAB_REF_M) + wind_offset"):
		return "the far field must read the same coverage noise, drift and lean as the march (no seam where they meet)"
	if not march.contains("mix(density_h(p, dt, cell_h), far_density(p, dt), far_w)"):
		return "the march must fade into the far field, not a mean"
	if not vol.contains("far_density(ray_at(ro, rd, kc, ft), fdt)") or not vol.contains("const int FAR_N"):
		return "beyond max_dist the shader must integrate the far field"
	if vol.contains("mean_density") or vol.contains("mean_at("):
		return "the flat mean-density veil must be gone"
	if FileAccess.get_file_as_string("res://world/cloud_layer.gd").contains("_update_mean"):
		return "CloudLayer no longer computes the mean (it cost 432 CPU density samples per 1 % of cover)"
	return ""


func test_altocumulus_amount() -> String:
	if not is_equal_approx(CloudAlto.amount(0.3, 0.0, 0.0), 0.3) or not is_equal_approx(CloudAlto.amount(7.0, 0.5, 0.0), 1.0):
		return "a set amount wins, clamped to 0..1"
	if CloudAlto.amount(-1.0, 0.0, 0.0) != 0.0 or CloudAlto.amount(-1.0, 1.0, 0.0) != 0.0:
		return "clear and overcast skies get no derived mid cloud"
	var broken := CloudAlto.amount(-1.0, 0.7, 0.0)
	if broken <= 0.1 or broken > CloudAlto.DERIVED_MAX:
		return "a broken sky carries some derived mid cloud (%.2f)" % broken
	if CloudAlto.amount(-1.0, 0.7, 1.0) >= broken:
		return "rain thins the mid layer"
	if CloudAlto.visible(0.8, 0.0) != 0.8 or CloudAlto.visible(0.8, CloudAlto.BASE_M) != 0.0:
		return "the dome layer is seen from below and gone at its height"
	return ""


func test_altocumulus_is_drawn_in_the_sky() -> String:
	var sky := FileAccess.get_file_as_string("res://world/sky_clouds.gdshader")
	if not sky.contains("uniform float alto") or not sky.contains("float alto_density(vec3 d)") or not sky.contains("dens * alto"):
		return "sky_clouds.gdshader must draw the altocumulus layer"
	var st := FileAccess.get_file_as_string("res://world/sky_time.gd")
	return "" if st.contains("params.stage(\"alto\", CloudAlto.now(cam_alt)") else "SkyTime must stage the layer (write on change via SkyParams)"
