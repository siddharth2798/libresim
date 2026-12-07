class_name TrainingCli
extends RefCounted
## Command-line lessons and challenges (Session._parse_args): --lesson=landing[,full|light|off] and --challenge=ID[ --aircraft=X]
## (X must be eligible for the challenge, ChallengeFit; if not, the reason is printed and nothing starts).
## Live weather stays off so the run repeats (begin_lesson clears it too). Returns true when one was started.


static func apply(cmd: Dictionary) -> bool:
	if not cmd.has("lesson") and not cmd.has("challenge"):
		return false
	Session.setup.live_weather = false
	Session.setup.live_pack = {}
	if cmd.has("challenge"):
		var ch := ChallengeCatalog.find(str(cmd.challenge))
		if ch.is_empty():
			push_warning("unknown challenge: " + str(cmd.challenge))
			return false
		var want := str(cmd.get("aircraft", "")).to_lower()  # --challenge=ID --aircraft=X: X must be eligible, or nothing starts
		var why := ChallengeFit.refusal(ch, want) if want != "" else ""
		if why != "":
			push_warning("--challenge=%s is not started: %s" % [ch.id, why])
			return false
		ChallengeCatalog.begin(ch, want)
		return true
	var parts: PackedStringArray = str(cmd.lesson).split(",")
	var lesson := TrainingLogic.find(parts[0])
	if lesson.is_empty():
		push_warning("unknown lesson: " + parts[0])
		return false
	TrainingLogic.begin(lesson, parts[1] if parts.size() > 1 else "full")
	return true
