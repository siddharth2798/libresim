class_name Bc7Encoder
extends RefCounted
## Compresses an opaque RGBA8 image with mipmaps to BC7 on the GPU (bc7_encode.glsl), for paint made at run time: a quarter of
## the memory. Image.compress() cannot do this in a released game (its encoders are in the editor only). Runs on its own
## rendering device, so it may be called from a worker thread. null = this machine cannot: the caller keeps the plain image.

const SHADER := "res://aircraft/common/bc7_encode.glsl"
const STRIP := 1024  # rows a dispatch: keeps every buffer at 32 MB for an 8192 px image


## Whether the running renderer can show BC7 and has a device to make it with (not on Compatibility, not headless).
static func available() -> bool:
	return RenderingServer.get_rendering_device() != null and OS.has_feature("bptc") or \
			RenderingServer.get_rendering_device() != null and RenderingServer.has_os_feature("bptc")


static func encode(img: Image) -> Image:
	if img == null or img.get_format() != Image.FORMAT_RGBA8:
		return null
	var rd := RenderingServer.create_local_rendering_device()
	if rd == null:
		return null
	var out := PackedByteArray()
	var file := load(SHADER) as RDShaderFile
	var shader := rd.shader_create_from_spirv(file.get_spirv()) if file != null else RID()
	var ok := shader.is_valid()
	if ok:
		var pipe := rd.compute_pipeline_create(shader)
		var data := img.get_data()
		for level in img.get_mipmap_count() + 1:
			var size := Vector2i(maxi(1, img.get_width() >> level), maxi(1, img.get_height() >> level))
			var from := img.get_mipmap_offset(level)
			for y in range(0, size.y, STRIP):
				var rows := mini(STRIP, size.y - y)
				var part := data.slice(from + y * size.x * 4, from + (y + rows) * size.x * 4)
				out.append_array(_strip(rd, shader, pipe, part, Vector2i(size.x, rows)))
		rd.free_rid(pipe)
		rd.free_rid(shader)
	rd.free()
	return Image.create_from_data(img.get_width(), img.get_height(), img.has_mipmaps(), Image.FORMAT_BPTC_RGBA, out) if ok else null


static func _strip(rd: RenderingDevice, shader: RID, pipe: RID, part: PackedByteArray, size: Vector2i) -> PackedByteArray:
	var blocks := Vector2i((size.x + 3) / 4, (size.y + 3) / 4)
	var src := rd.storage_buffer_create(part.size(), part)
	var dst := rd.storage_buffer_create(blocks.x * blocks.y * 16)
	var us := []
	for i in 2:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = i
		u.add_id([src, dst][i])
		us.append(u)
	var uset := rd.uniform_set_create(us, shader, 0)
	var push := PackedInt32Array([size.x, size.y, 0, 0]).to_byte_array()
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipe)
	rd.compute_list_bind_uniform_set(list, uset, 0)
	rd.compute_list_set_push_constant(list, push, push.size())
	rd.compute_list_dispatch(list, (blocks.x + 7) / 8, (blocks.y + 7) / 8, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var got := rd.buffer_get_data(dst)
	for r in [uset, src, dst]:
		rd.free_rid(r)
	return got
