class_name PaintTexture
extends Texture2DRD
## A big compressed sheet on the graphics card, sent through the renderer's shared upload buffer. ImageTexture would do, but for
## block-compressed pictures Godot 4.7 reserves four times the picture for the transfer and keeps it: 512 MB for an 8192 px sheet.
## Frees its picture when nothing uses it any more, or when the game quits.

static var freed := 0  # pictures given back, for the tests
var _rid := RID()


## A texture of a BC7 image with all its mipmaps; an ordinary ImageTexture where that cannot be made.
static func make(img: Image) -> Texture2D:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or img.get_format() != Image.FORMAT_BPTC_RGBA:
		return ImageTexture.create_from_image(img)
	var f := RDTextureFormat.new()
	f.width = img.get_width()
	f.height = img.get_height()
	f.mipmaps = img.get_mipmap_count() + 1
	f.format = RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	f.add_shareable_format(RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK)
	f.add_shareable_format(RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK)  # colour is read through this view
	var rid := rd.texture_create(f, RDTextureView.new())
	if not rid.is_valid():
		return ImageTexture.create_from_image(img)
	if rd.texture_update(rid, 0, img.get_data()) != OK:
		rd.free_rid(rid)
		return ImageTexture.create_from_image(img)
	var t := PaintTexture.new()
	t._rid = rid
	t.texture_rd_rid = rid
	(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(t.drop)  # the paint cache outlives the renderer at quit
	return t


## At quit, before the renderer goes.
func drop() -> void:
	if _rid.is_valid():
		texture_rd_rid = RID()
		_free(_rid)
		_rid = RID()


## An object being deleted cannot call its own functions: a static one, after the texture that shows the picture is gone.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rid.is_valid():
		_free.call_deferred(_rid)
		freed += 1


static func _free(rid: RID) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd != null:
		rd.free_rid(rid)
