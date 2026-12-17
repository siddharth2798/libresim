class_name SceneryFiles
extends RefCounted
## Files of scenery packs on disk: which region the files a player brought belong to, how much of a download is there, and
## how far unpacking is. Pure reading (SceneryInstall does the work).


## {region: its files in order} for every missing region whose files are all among `paths` (by size, then SHA-256). Blocks.
static func match_files(paths: Array) -> Dictionary:
	var out := {}
	for region in SceneryStore.lacking(SceneryRegions.ids()):
		var got := []
		for f in SceneryStore.pack(region).get("files", []):
			for p in paths:
				if UpdateDownload.size_of(p) == int(f.size) and FileAccess.get_sha256(p) == str(f.sha256):
					got.append(p)
					break
		if not got.is_empty() and got.size() == SceneryStore.pack(region).files.size():
			out[region] = got
	return out


## Bytes of a region's download in `dir`, finished files and the one under way.
static func on_disk(region: String, dir: String) -> int:
	var n := 0
	for f in SceneryStore.pack(region).get("files", []):
		var p := dir.path_join(str(f.name))
		n += int(f.size) if FileAccess.file_exists(p) else mini(UpdateDownload.size_of(p + ".part"), int(f.size))
	return n


## unpack.sh writes a line per file.
static func count_lines(path: String) -> int:
	return FileAccess.get_file_as_bytes(path).count(10) if FileAccess.file_exists(path) else 0
