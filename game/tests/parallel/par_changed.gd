extends RefCounted
## --changed: the run before a commit. Every quick suite, and of the slow ones (slow_suites.gd) only those that a changed
## file can affect. The full run on the merged code stays the gate before a merge (CLAUDE.md "Tests").
## --changed compares the working tree with the last commit, --changed=origin/main with where the branch left main.

const Slow := preload("res://tests/parallel/slow_suites.gd")


## Git gives its hooks and `git rebase -x` these, and they win over -C: a test's own small repository would then be the
## user's. The launcher drops them for itself and its workers.
static func forget_hook() -> void:
	for v in ["GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_INDEX_FILE", "GIT_PREFIX", "GIT_OBJECT_DIRECTORY"]:
		OS.unset_environment(v)


## The lines git printed; [] when it failed. quiet: [""] for a command that worked and printed nothing.
static func git(root: String, args: Array, quiet := false) -> Array:
	var out := []
	if OS.execute("git", ["-C", root, "-c", "core.quotepath=off"] + args, out) != 0:
		return []
	var lines := Array("".join(out).split("\n", false))
	return [""] if quiet and lines.is_empty() else lines


## Repo-relative paths that differ from base (new files too), or null when git cannot tell.
static func files(root: String, base: String) -> Variant:
	var from := git(root, ["merge-base", base, "HEAD"])
	if from.is_empty():
		return null
	var differ := git(root, ["diff", "--name-only", "--no-renames", from[0]], true)  # a rename counts as both its names
	var fresh := git(root, ["ls-files", "-o", "--exclude-standard"], true)
	if differ.is_empty() or fresh.is_empty():
		return null
	return (differ + fresh).filter(func(p): return p != "")


## The slow suites that none of these files can affect.
static func untouched(changed: Array) -> Array:
	return Slow.SUITES.keys().filter(func(suite): return not changed.any(func(p): return affects(str(p), suite)))


## The patterns count in any order: one that matches brings the file in, a "!" one that matches takes it out.
static func affects(path: String, suite: String) -> bool:
	if path == suite.replace("res://", "game/"):
		return true
	var on := false
	for g in Slow.SUITES[suite]:
		if str(g).begins_with("!"):
			if path.match(str(g).substr(1)):
				return false
		elif path.match(g):
			on = true
	return on
