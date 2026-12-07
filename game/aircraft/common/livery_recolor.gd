class_name LiveryRecolor
extends RefCounted
## The livery recolour rule on the CPU, texel for texel what livery.gdshader does (the shader's twin; Livery forwards
## recolor / recolor_multi / luma here). Recolour (sRGB, Rec.709): lerp(orig, colour * gain, mask). gain =
## luma(orig) / luma_base, capped at GAIN_MAX. The part of that gain above 1 is scaled by luma(colour) / luma_base, so
## a dark colour does not light a lighter grey texel (the pin-stripe tip). recolor_multi splits the luminance where
## regions meet.

const GAIN_MAX := 1.3  # a region brighter than its mean may be lifted this much, no more (livery.gdshader GAIN_MAX)


## Rec.709 luminance of the stored (sRGB) values.
static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## `recovered` is the texel's luminance, or what remains after the other regions' share. Lift above 1 scales
## with luma(colour) / luma_base, so a dark colour does not light a grey tip.
static func _gain(recovered: float, luma_base: float, colour: Color) -> float:
	var raw := clampf(recovered / maxf(luma_base, 0.0001), 0.0, GAIN_MAX)
	var room := clampf(luma(colour) / maxf(luma_base, 0.0001), 0.0, 1.0)
	return minf(raw, 1.0) + maxf(raw - 1.0, 0.0) * room


## One region on one pixel (the single-region case of recolor_multi); the alpha of `orig` is kept.
static func recolor(orig: Color, mask: float, colour: Color, luma_base: float) -> Color:
	var gain := _gain(luma(orig), luma_base, colour)
	var tint := Color(minf(colour.r * gain, 1.0), minf(colour.g * gain, 1.0), minf(colour.b * gain, 1.0))
	var m := clampf(mask, 0.0, 1.0)
	return Color(lerpf(orig.r, tint.r, m), lerpf(orig.g, tint.g, m), lerpf(orig.b, tint.b, m), orig.a)


## Several regions on one pixel, exactly what livery.gdshader does: `masks`, `colours`, `lumas` are parallel arrays.
## The weights are added up (scaled down when they exceed 1), and each region takes the shading left after the other
## regions' share of the pixel is taken out, so an edge between two paints is not darkened by the other one.
static func recolor_multi(orig: Color, masks: Array, colours: Array, lumas: Array) -> Color:
	var n := masks.size()
	var w := []
	var total := 0.0
	for i in n:
		total += clampf(masks[i], 0.0, 1.0)
	var scale := 1.0 / maxf(total, 1.0)
	var wn := minf(total, 1.0)
	for i in n:
		w.append(clampf(masks[i], 0.0, 1.0) * scale)
	var l := luma(orig)
	var rgb := Vector3(orig.r, orig.g, orig.b) * (1.0 - wn)
	for i in n:
		var others := 0.0
		for j in n:
			if j != i:
				others += w[j] * lumas[j]
		var li := maxf((l * wn - others) / maxf(w[i], 0.001), 0.0)  # w ~ 0: its own term is ~ 0 as well
		var c: Color = colours[i]
		var gain := _gain(li, lumas[i], c)
		rgb += w[i] * Vector3(minf(c.r * gain, 1.0), minf(c.g * gain, 1.0), minf(c.b * gain, 1.0))
	return Color(rgb.x, rgb.y, rgb.z, orig.a)
