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
