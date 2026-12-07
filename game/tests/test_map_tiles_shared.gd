extends Node
## MapTiles' shared cache (UI plan C, C3d; ui/map/map_tiles.gd): the start screen's two maps share one imagery cache,
## the last user drops it, and a second process() in the same frame uploads nothing more (two maps, one budget).
## The upload test feeds finished loads straight in, so it needs neither data nor a display.

func test_two_users_share_one_cache_and_the_last_drops_it() -> String:
	if MapTiles.users() != 0:
		return "another test left the shared cache in use (%d users)" % MapTiles.users()
	var a := MapTiles.acquire()
	var b := MapTiles.acquire()
	var err := ""
	if a != b or MapTiles.users() != 2:
		err = "two acquires should give the same cache (users %d)" % MapTiles.users()
	MapTiles.release()
	if err == "" and MapTiles.users() != 1:
		err = "one release leaves one user"
	MapTiles.release()
	if err == "" and MapTiles.users() != 0:
		err = "the last release leaves none"
	var c := MapTiles.acquire()
	if err == "" and c == a:
		err = "after the last release a new cache is made"
	MapTiles.release()
	MapTiles.release()  # one too many: never below zero
	return err if err != "" else ("" if MapTiles.users() == 0 else "users went below zero")


## Screenshot review: choosing a lesson showed coarse imagery while its tiles loaded. The Training and Challenges screen
## now asks for every item's tiles ahead (MapTiles.prefetch, through SetupMap.prefetch): a second ask for the same view
## costs nothing, and once loaded the view's cells come at the level asked, not from a coarser ancestor.
func test_prefetch_loads_a_view_ahead() -> String:
	if not FileAccess.file_exists(Paths.data("terrain/meta.json")):
		return ""  # no imagery without data/processed
	var t := MapTiles.acquire()
	var level := 2
	var ts := t.cache.level_size(level)
	var bounds := Rect2(Vector2(-ts, -ts), Vector2(2.0 * ts, 2.0 * ts))  # around the world origin, inside the data
	var n := t.prefetch(bounds, level)
	var again := t.prefetch(bounds, level)
	var capped := t.prefetch(bounds.grow(4.0 * ts), level, 1)
	t.wait_all()
	t.free_tasks()
	var err := ""
	if n == 0 or again != 0:
		err = "first ask %d tiles, second ask %d (none: they are pending)" % [n, again]
	elif capped > 1:
		err = "the limit holds: %d asked with a limit of 1" % capped
	else:
		var c := t.cell(level, 0, 0)
		if c.is_empty() or (c[1] as Rect2).size.x != float((c[0] as Texture2D).get_width()):
			err = "a prefetched cell draws its own whole tile, not part of a coarser one: %s" % [c]
	t.wait_all()
	t.free_tasks()
	MapTiles.release()
	return err


func test_one_upload_batch_per_frame() -> String:
	var t := MapTiles.new(TerrainTileCache.new())
	for i in 7:
		var k := Vector3i(99, i, 0)
		t._pending[k] = true
		t._done.append([k, null])  # a load that found no file: becomes a null entry
	t.process()
	var first := t._done.size()
	t.process()  # the second map, same frame
	var second := t._done.size()
	t.process(true)  # wait_all forces
	var forced := t._done.size()
	if first != 7 - MapTiles.MAX_UPLOADS:
		return "the first call uploads MAX_UPLOADS (%d left of 7)" % first
	if second != first:
		return "a second call in the same frame must not upload again (%d -> %d)" % [first, second]
	return "" if forced == first - mini(MapTiles.MAX_UPLOADS, first) else "process(true) uploads regardless"
