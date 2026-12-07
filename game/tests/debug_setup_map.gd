extends Node
## Debug: screenshots of the setup map (UI plan C, C2; needs a display). Two PNGs: the region around VABB
## (map_<tag>_region.png) and VABB up close with its stands, one stand chosen and the start arrow (map_<tag>_close.png).
##   FREESIM_SIZE=1920x1080  window size (default 1280x720)
##   FREESIM_SHOTS=<dir>, FREESIM_TAG=<prefix>   where / how the files are named


func _ready() -> void:
	var size := OS.get_environment("FREESIM_SIZE")
	if size.contains("x"):
		get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	var m := SetupMap.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	m.set_data(RouteEdit.db(), RoutePageData.airports())
	await get_tree().process_frame
	m.show_airport("VABB")
	m.grab_focus()
	await _settle(m)
	_shot("region")
	var apt: Dictionary = m._by_icao.get("VABB", {})
	m.stands = apt.get("stands", [])
	if not m.stands.is_empty():
		var st: Dictionary = m.stands[0]
		m.sel = {"stand": str(st.get("name", "")), "runway": ""}
		m.start = {"pos": Vector2(st.x, st.y), "heading": float(st.get("heading_deg", 0.0)), "from": Vector2.INF}
	m.frame_close()
	await _settle(m)
	_shot("close")
	get_tree().quit()


## Let the imagery load and the view settle.
func _settle(m: SetupMap) -> void:
	for i in 90:
		await get_tree().process_frame
		if m._tiles != null and not m._tiles.busy() and i > 30:
			break
	print("MAP settled, tiles busy: %s" % (m._tiles != null and m._tiles.busy()))
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw


func _shot(kind: String) -> void:
	var out := OS.get_environment("FREESIM_SHOTS")
	if out == "":
		out = OS.get_user_data_dir()
	get_viewport().get_texture().get_image().save_png(out.path_join("map_%s_%s.png" % [OS.get_environment("FREESIM_TAG"), kind]))
