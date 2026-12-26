class_name UpdateFeed
extends RefCounted
## The list of the newest release, update.json on GitHub (written and signed by tools/package/make_manifest.py):
##   {"payload": "<JSON text>", "signature": "<base64 RSA-SHA256 of the payload>"}
## and in the payload: version, date, notes [lines], page (the release's web page), scenery {packs: [{region, id, files}]}, packages
## {"macos" | "tar" | "appimage" | "rpm": the package of that install}. A file is {name, size, sha256, url}.
## The fixed address below always leads to the release GitHub marks "Latest", so only game releases may carry that mark
## (other releases, such as the loader films, are made with --latest=false). Pure: no network here.

const REPO := "https://github.com/siddharth2798/libresim"
const URL := REPO + "/releases/latest/download/update.json"
const MAX_BYTES := 262144
const MAX_NOTES := 6
const CHECK_S := 15.0  # the whole check, redirects included

static var downloads := REPO + "/releases/download/"  # every file must come from here; tests and the rehearsal point it elsewhere


## The release in update.json's text, or {"error": "<why>"}. Nothing of the payload is used before its signature holds.
static func read(text: String, pem: String) -> Dictionary:
	var json := JSON.new()  # quiet on bad text: a hotel's login page is an answer too
	var outer = json.data if json.parse(text) == OK else null
	if not outer is Dictionary or not outer.get("payload") is String or not outer.get("signature") is String:
		return {"error": "The release list could not be read."}
	if not signed(outer.payload, outer.signature, pem):
		return {"error": "The release list is not signed by libresim."}
	var d = JSON.parse_string(outer.payload)
	if not d is Dictionary or AppVersion.parse(str(d.get("version", ""))).is_empty() or not d.get("packages") is Dictionary:
		return {"error": "The release list could not be read."}
	for f in _all_files(d):
		if not file_ok(f):
			return {"error": "The release list names a file that is not libresim's."}
	var notes := []
	if d.get("notes") is Array:
		notes = d.notes.slice(0, MAX_NOTES).map(func(n): return str(n).left(160))
	d.notes = notes
	if not str(d.get("page", "")).begins_with(REPO + "/"):
		d.page = REPO + "/releases"
	return d


static func signed(payload: String, signature: String, pem: String) -> bool:
	if pem.strip_edges() == "" or signature == "":
		return false
	var key := CryptoKey.new()
	if key.load_from_string(pem, true) != OK:
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, payload.sha256_buffer(), Marshalls.base64_to_raw(signature), key)


static func _all_files(d: Dictionary) -> Array:
	var out := []
	for k in d.packages:
		out.append(d.packages[k])
	for p in _packs(d):
		out.append_array(p.files)
	return out


## A plain file name, a size, a SHA-256 and an address inside libresim's own releases.
static func file_ok(f) -> bool:
	if not f is Dictionary:
		return false
	var name_ok := RegEx.create_from_string("^[A-Za-z0-9_-][A-Za-z0-9._-]{0,120}$").search(str(f.get("name", ""))) != null
	var sha_ok := RegEx.create_from_string("^[0-9a-f]{64}$").search(str(f.get("sha256", ""))) != null
	var url := str(f.get("url", ""))
	return name_ok and sha_ok and float(f.get("size", 0)) > 0.0 and url.begins_with(downloads) and not url.contains("..")


## What this install has to download: {files, bytes, packs}, or {} when the release has no package for it. The scenery is most
## of the size and rarely changes: `have` is {region: id} of the installed regions, and `packs` are those of them that this
## release has in another version. A region the player does not have is not brought.
static func plan(d: Dictionary, kind: String, have: Dictionary) -> Dictionary:
	if not d.get("packages", {}).has(kind):
		return {}
	var files := [d.packages[kind]]
	var packs := _packs(d).filter(func(p): return have.has(p.region) and have[p.region] != p.id)
	for p in packs:
		files.append_array(p.files)
	return {"files": files, "bytes": files.reduce(func(a, f): return a + int(f.size), 0), "packs": packs}


## The release's scenery packs, [{region, id, files}].
static func _packs(d: Dictionary) -> Array:
	var sc = d.get("scenery", {})
	var l = sc.get("packs", []) if sc is Dictionary else []
	return (l as Array).filter(func(p): return p is Dictionary and str(p.get("region", "")) in SceneryRegions.ids() and p.get("files") is Array and SceneryStore.id_ok(str(p.get("id", "")))) if l is Array else []


## Why a check did not get the release list, for Options > Internet: `result` is HTTPRequest's (-1: the request did not start),
## `code` the HTTP status. The words say where it stopped, so a player's report tells DNS, a dead address and TLS apart.
static func check_failure(result: int, code: int) -> String:
	match result:
		-1: return "The check could not start."
		HTTPRequest.RESULT_SUCCESS: return "GitHub answered with error %d." % code
		HTTPRequest.RESULT_CANT_RESOLVE: return "No connection to GitHub: its address was not found (DNS)."
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CONNECTION_ERROR: return "No connection to GitHub: it did not answer."
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "No secure connection to GitHub (TLS). Is the computer's clock right?"
		HTTPRequest.RESULT_TIMEOUT: return "No connection to GitHub: no answer within %d s." % int(CHECK_S)
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "GitHub sent too many redirects."
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "GitHub's answer was too large to be the release list."
	return "The answer from GitHub broke off (error %d)." % result


## "254 of 410 MB", "0.8 of 2.1 GB".
static func part_text(done: int, total: int) -> String:
	return "%.1f of %s" % [done / 1e9, size_text(total)] if total >= 1_000_000_000 else "%d of %s" % [roundi(done / 1e6), size_text(total)]


## "12.4 MB/s", "640 KB/s"; "" when next to nothing comes in.
static func speed_text(per_s: float) -> String:
	if per_s < 1000.0:
		return ""
	return "%.1f MB/s" % (per_s / 1e6) if per_s >= 999_500.0 else "%d KB/s" % roundi(per_s / 1e3)


static func size_text(bytes: int) -> String:
	if bytes >= 1_000_000_000:
		return "%.1f GB" % (bytes / 1e9)
	return "%d MB" % maxi(1, roundi(bytes / 1e6))
