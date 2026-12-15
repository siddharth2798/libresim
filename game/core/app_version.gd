class_name AppVersion
extends RefCounted
## The game's version, "0.1.0": project.godot application/config/version is the one place it is written by hand
## (tools/package/make_release.sh reads it there; tests/test_updates.gd checks the packaging files agree). Pure.

const SETTING := "application/config/version"


static func current() -> String:
	return str(ProjectSettings.get_setting(SETTING, "0.0.0"))


## [major, minor, patch, pre-release] of "1.2.3", "v1.2.3" or "1.2.3-beta.1"; [] when it is not a version.
static func parse(text: String) -> Array:
	var re := RegEx.create_from_string("^v?(\\d{1,6})\\.(\\d{1,6})\\.(\\d{1,6})(?:-([0-9A-Za-z.]+))?$")
	var m := re.search(text)
	return [] if m == null else [int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3)), m.get_string(4)]


## Is version `a` newer than `b`? False when either is not a version. A pre-release comes before its release.
static func newer(a: String, b: String) -> bool:
	var x := parse(a)
	var y := parse(b)
	if x.is_empty() or y.is_empty():
		return false
	for i in 3:
		if x[i] != y[i]:
			return x[i] > y[i]
	if x[3] == y[3]:
		return false
	if x[3] == "" or y[3] == "":
		return x[3] == ""
	return str(x[3]).naturalnocasecmp_to(str(y[3])) > 0
