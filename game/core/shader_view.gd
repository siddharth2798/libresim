class_name ShaderView
extends SubViewport
## An empty 3D view of a few pixels that asks for motion vectors, drawn for a few frames before ShaderWarm compiles the
## flight's shaders. The engine keeps optional sets of shader variants off until a view first needs them (motion blur,
## TAA, reflections) and then compiles that set for every shader there is: in the flight's first frame that was a minute
## and a half and more on High (measured on Apple M4 only). Asked for here, with hardly a shader loaded, it costs little,
## and the shaders that follow come with it.
## Nothing stands in it and no effect runs: each would be one more thing the menu has to wait for. Nobody sees it.

const FRAMES := 4  # the renderer turns a set on in one frame and uses it in the next
const SIZE := 16


static func make() -> ShaderView:
	var v := ShaderView.new()
	v.name = "ShaderView"
	v.size = Vector2i(SIZE, SIZE)
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var ask := CompositorEffect.new()  # does nothing itself
	ask.needs_motion_vectors = true
	var comp := Compositor.new()
	comp.compositor_effects = [ask]
	var cam := Camera3D.new()
	cam.environment = Environment.new()  # a plain background: no sky to build
	cam.compositor = comp
	v.add_child(cam)
	return v


## Does a flight on this preset, with the pilot's options, use that set? The renderers other than Forward+ have none.
static func wanted(preset: String, renderer: String) -> bool:
	if renderer != "forward_plus":
		return false
	var s: Dictionary = Graphics.PRESETS[preset]
	return s.taa or s.ssil or s.ssr > 0 or PostFxRules.flags_for(preset, renderer, PostFx.options(), false, 1.0).get("motion_blur", false)
