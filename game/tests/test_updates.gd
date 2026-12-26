extends Node
## Updates without a network (core/update/, core/internet.gd): versions, the signed release list, what an install downloads,
## how an install is recognised, and what the game does after a swap. The download is tests/test_update_download.gd, the swap
## tools/package/test_update_swap.py. Scratch folder only: never the player's user://updates.

const DIR := "user://updates_test"
const ID := "0123456789abcdef"
const OLD := "fedcba9876543210"
const SHA := "a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5a3f5"
const GOT := HTTPRequest.RESULT_SUCCESS

static var _key: CryptoKey  # one key pair for the whole run (making one takes a moment)

var _keep := {}


func _begin() -> void:
	if _key == null:
		_key = Crypto.new().generate_rsa(2048)
	if _keep.is_empty():
		UserOptions.get_v("internet")
		_keep = {"dir": Updates.dir, "pem": Updates.pem, "install": Updates.install, "internet": UserOptions._v.get("internet", "")}
	_wipe()
	DirAccess.make_dir_recursive_absolute(DIR)
	Updates.dir = DIR
	Updates.pem = _key.save_to_string(true)
	Updates.install = {"kind": "tar", "target": "", "moved": false, "scenery": {"mumbai_pune": ID}}
	UserOptions._v["internet"] = "on"


func teardown() -> void:
	if _keep.is_empty():
		return
	Updates.dir = _keep.dir
	Updates.pem = _keep.pem
	Updates.install = _keep.install
	UserOptions._v["internet"] = _keep.internet
	Updates.release = {}
	Updates.plan = {}
	Updates.state = "idle"
	Updates.note = ""
	Updates.rolled_back = ""
	_keep = {}
	_wipe()


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


static func _file(name: String, size := 1000) -> Dictionary:
	return {"name": name, "size": size, "sha256": SHA, "url": UpdateFeed.downloads + "v9.9.9/" + name}


static func _release(version := "9.9.9") -> Dictionary:
	return {"version": version, "date": "2027-01-01", "notes": ["Softer touchdowns"], "page": UpdateFeed.REPO + "/releases/tag/v" + version,
		"scenery": {"packs": [{"region": "mumbai_pune", "id": ID, "files": [_file("scenery.1", 5000), _file("scenery.2", 6000)]},
			{"region": "kerala", "id": ID, "files": [_file("kerala.1", 70000)]}]},
		"packages": {"macos": _file("mac.tar.gz", 400), "tar": _file("linux.tar.gz", 300), "appimage": _file("libresim.AppImage", 9000),
			"rpm": _file("libresim-9.9.9-1.x86_64.rpm", 800)}}


func _signed(d: Dictionary) -> String:
	var payload := JSON.stringify(d)
	var sig := Crypto.new().sign(HashingContext.HASH_SHA256, payload.sha256_buffer(), _key)
	return JSON.stringify({"payload": payload, "signature": Marshalls.raw_to_base64(sig)})


func test_version_order() -> String:
	for c in [["0.2.0", "0.1.0", true], ["0.10.0", "0.9.9", true], ["v1.0.0", "0.9.9", true], ["0.1.0", "0.1.0", false], ["0.1.0", "0.2.0", false],
			["0.2.0", "0.2.0-beta.2", true], ["0.2.0-beta.10", "0.2.0-beta.2", true], ["0.2.0-beta.1", "0.2.0", false], ["loader-films-1", "0.1.0", false], ["", "0.1.0", false]]:
		if AppVersion.newer(c[0], c[1]) != c[2]:
			return "newer(%s, %s) should be %s" % c
	return "" if not AppVersion.parse(AppVersion.current()).is_empty() else "project.godot has no version: %s" % AppVersion.current()


## The version is written by hand in project.godot only; the packaging files must say the same.
func test_packaging_files_have_the_same_version() -> String:
	var v := AppVersion.current()
	var cf := ConfigFile.new()
	cf.load("res://export_presets.cfg")
	for k in ["application/short_version", "application/version"]:
		if str(cf.get_value("preset.1.options", k, "")) != v:
			return "export_presets.cfg %s is not %s" % [k, v]
	for p in [["org.freesim.FreeSim.yml", "libresim-%s-linux-x86_64.tar.gz" % v], ["org.freesim.FreeSim.metainfo.xml", "<release version=\"%s\"" % v]]:
		if not FileAccess.get_file_as_string("res://../packaging/flatpak/" + p[0]).contains(p[1]):
			return "packaging/flatpak/%s does not say %s" % p
	for s in ["preset.0", "preset.1"]:
		if not str(cf.get_value(s, "include_filter", "")).contains("core/update/*.sh,core/scenery/need.json"):
			return "%s leaves the updater's scripts or the scenery's list out of the package" % s
	return ""


func test_only_a_list_signed_with_our_key_is_read() -> String:
	_begin()
	var good := _signed(_release())
	if UpdateFeed.read(good, Updates.pem).get("version") != "9.9.9":
		return "a signed list should be read: %s" % UpdateFeed.read(good, Updates.pem)
	var other := Crypto.new().generate_rsa(2048).save_to_string(true)
	var outer: Dictionary = JSON.parse_string(good)
	var changed := outer.duplicate()
	changed.payload = changed.payload.replace("9.9.9", "9.9.8")
	for c in [["another key", good, other], ["no key in the build", good, ""], ["a changed payload", JSON.stringify(changed), Updates.pem],
			["no signature", JSON.stringify({"payload": outer.payload, "signature": ""}), Updates.pem], ["a web page", "<html>", Updates.pem]]:
		if not UpdateFeed.read(c[1], c[2]).has("error"):
			return "%s must be refused" % c[0]
	return ""


func test_files_outside_our_releases_are_refused() -> String:
	_begin()
	for bad in [{"url": "https://example.com/x"}, {"name": "../../evil"}, {"sha256": "abc"}, {"size": 0}, {"url": UpdateFeed.downloads + "../../x"}]:
		var d := _release()
		d.packages.tar.merge(bad, true)
		var s := _release()
		s.scenery.packs[1].files[0].merge(bad, true)
		if not UpdateFeed.read(_signed(d), Updates.pem).has("error") or not UpdateFeed.read(_signed(s), Updates.pem).has("error"):
			return "a list with %s must be refused" % bad
	return ""


func test_an_update_brings_only_installed_regions_that_changed() -> String:
	var d := _release()
	var same := UpdateFeed.plan(d, "tar", {"mumbai_pune": ID, "kerala": ID})
	if not same.packs.is_empty() or same.bytes != 300:
		return "every installed region is the release's: program only, got %s" % same
	var one := UpdateFeed.plan(d, "macos", {"mumbai_pune": OLD, "kerala": ID})
	if one.packs.map(func(p): return p.region) != ["mumbai_pune"] or one.bytes != 11400 or one.files.size() != 3:
		return "one region changed: program and its two parts, got %s" % one
	var few := UpdateFeed.plan(d, "appimage", {"mumbai_pune": ID})
	if few.bytes != 9000 or not few.packs.is_empty():
		return "a region the player does not have is not brought, got %s" % few
	if UpdateFeed.plan(d, "tar", {"mumbai_pune": OLD, "kerala": OLD}).files.size() != 4:
		return "both changed: both come"
	d.scenery.packs[0].id = "../../x"
	if not UpdateFeed.plan(d, "tar", {"mumbai_pune": OLD}).packs.is_empty():
		return "an id names a folder: a bad one is never used"
	return "" if UpdateFeed.plan(d, "flatpak", {}).is_empty() else "no package, no plan"


func test_the_card_says_which_scenery_comes() -> String:
	for c in [[[], ["mumbai_pune"], " Your scenery has not changed, so it is kept."], [["mumbai_pune"], ["mumbai_pune"], " It brings new scenery for Maharashtra."],
			[["mumbai_pune"], ["mumbai_pune", "kerala"], " It brings new scenery for Maharashtra. Kerala and Lakshadweep has not changed, so it is kept."]]:
		if UpdateCard.scenery_text(c[0], c[1]) != c[2]:
			return "%s: %s" % [c[0], UpdateCard.scenery_text(c[0], c[1])]
	return ""


func test_install_kinds() -> String:
	var app := "/Applications/libresim.app/Contents/MacOS/libresim"
	for c in [[[true, "macOS", app, "", ""], "source", ""], [[false, "macOS", app, "", ""], "macos", "/Applications/libresim.app"],
			[[false, "Linux", "/home/a/libresim/libresim.x86_64", "", ""], "tar", "/home/a/libresim"],
			[[false, "Linux", "/tmp/.mount_x/libresim.x86_64", "/home/a/libresim.AppImage", ""], "appimage", "/home/a/libresim.AppImage"],
			[[false, "Linux", "/usr/lib/libresim/libresim.x86_64", "", ""], "rpm", ""],
			[[false, "Linux", "/app/lib/libresim/libresim.x86_64", "", "org.freesim.FreeSim"], "flatpak", ""], [[false, "Windows", "C:/x.exe", "", ""], "unknown", ""]]:
		var d: Dictionary = UpdateInstall.detect.callv(c[0])
		if d.kind != c[1] or d.target != c[2]:
			return "%s gave %s" % [c[0], d]
		if d.target == "" and UpdateInstall.replaceable(d):
			return "%s must never be replaced" % d.kind
	var moved := UpdateInstall.detect(false, "macOS", "/private/var/folders/x/AppTranslocation/Y/d/libresim.app/Contents/MacOS/libresim", "", "")
	return "" if moved.moved and not UpdateInstall.replaceable(moved) else "a translocated Mac app cannot replace itself"


func test_a_newer_version_shows_until_skipped() -> String:
	_begin()
	Updates._checked(GOT, 200, _signed(_release()))
	if Updates.state != "available" or not Updates.notice() or Updates.plan.bytes != 300:
		return "9.9.9 should be offered: %s %s" % [Updates.state, Updates.note]
	Updates.skip()
	if Updates.notice():
		return "a skipped version must not show"
	Updates._checked(GOT, 200, _signed(_release("9.9.10")))
	if not Updates.notice():
		return "the version after the skipped one must show"
	Updates._checked(GOT, 200, _signed(_release(AppVersion.current())))
	if Updates.notice() or Updates.note != "Up to date.":
		return "the same version is up to date: %s" % Updates.note
	Updates._checked(GOT, 404, "")
	return "" if Updates.note == "Up to date." and Updates.state == "idle" else "no game release yet is not an error: %s" % Updates.note


## A failed check says where it stopped (a player on 0.1.0 saw only "No connection to GitHub." whatever went wrong), and
## keeps a version found before.
func test_a_failed_check_says_why() -> String:
	_begin()
	var cases := [[HTTPRequest.RESULT_CANT_RESOLVE, 0, "DNS"], [HTTPRequest.RESULT_CANT_CONNECT, 0, "did not answer"],
		[HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR, 0, "TLS"], [HTTPRequest.RESULT_TIMEOUT, 0, "within 15 s"],
		[HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED, 0, "redirects"], [HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED, 0, "too large"],
		[HTTPRequest.RESULT_NO_RESPONSE, 0, "broke off"], [GOT, 503, "error 503"], [-1, 0, "could not start"]]
	var seen := {}
	for c in cases:
		Updates._checked(c[0], c[1], "")
		if not Updates.note.contains(c[2]) or Updates.state != "idle":
			return "result %d, code %d: '%s' (%s) should say '%s'" % [c[0], c[1], Updates.note, Updates.state, c[2]]
		seen[Updates.note] = true
	if seen.size() != cases.size():
		return "every failure has its own words: %s" % seen.keys()
	Updates._checked(GOT, 200, _signed(_release()))
	Updates._checked(HTTPRequest.RESULT_TIMEOUT, 0, "")
	return "" if Updates.state == "available" and Updates.version() == "9.9.9" else "a failed check keeps the version found before"


func test_nothing_goes_online_without_a_yes() -> String:
	_begin()
	var before := Updates.get_child_count()
	for a in ["", "off"]:
		UserOptions._v["internet"] = a
		Updates.check(true)
		Updates._checked(GOT, 200, _signed(_release()))
		Updates.download()
		if Updates.get_child_count() != before or Updates.state != "available":
			return "answer '%s': a request was made (%s)" % [a, Updates.state]
		if Internet.may_check_updates():
			return "answer '%s' allows the daily check" % a
	UserOptions._v["internet"] = "on"
	Updates.pem = ""
	Updates.check(true)
	return "" if Updates.get_child_count() == before else "a build without a key must not ask GitHub"


func test_once_a_day() -> String:
	var t := 1_800_000_000
	if Updates.due(t - 3600, t) or not Updates.due(t - 86400, t) or not Updates.due(0, t) or not Updates.due(t + 500, t):
		return "due an hour later, a day later, never checked, clock set back"
	return ""


func test_after_a_swap_the_new_version_reports_in() -> String:
	_begin()
	var path := DIR.path_join("state")
	_write(path, "trying " + AppVersion.current())
	Updates._after_swap()
	if FileAccess.get_file_as_string(path) != "started " + AppVersion.current():
		return "swap.sh waits for 'started': %s" % FileAccess.get_file_as_string(path)
	_write(path, "failed 9.9.9 It did not start.")
	Updates._after_swap()
	if Updates.rolled_back != "9.9.9" or not Updates.notice() or str(Updates._kept("skip", "")) != "9.9.9":
		return "a version that did not start is told once and skipped"
	return "" if not FileAccess.file_exists(path) else "told once, not at every start"


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func test_swap_arguments_match_the_script() -> String:
	var a := UpdateStage.swap_args("s.sh", 7, {"kind": "tar", "target": "/x"}, "/n", "/st", "9.9.9", false)
	if a != PackedStringArray(["s.sh", "swap", "7", "tar", "/x", "/n", "/st", "9.9.9", "leave"]):
		return "arguments: %s" % [a]
	for s in ["swap.sh", "unpack.sh"]:
		if not FileAccess.get_file_as_string(UpdateStage.DIR + s).begins_with("#!/bin/sh"):
			return "%s is missing" % s
	return ""
