extends Node
## A packaged version whose published scenery (packaging/scenery.json -> need.json) has no pack of a region the game knows:
## an add-on made after that scenery went up (the Ladakh pack is published with the next release). Asking for it must not
## start a download of nothing (`.files` of an empty pack used to stop the script): it is "not out yet".

const DIR := "user://scenery_later_test"

var _fx: SceneryFixture
var _nodes: Array[Node] = []


func _begin() -> void:
	_fx = SceneryFixture.new(DIR, ["mumbai_pune"])
	var old := SceneryFixture.need()
	old.packs = old.packs.filter(func(p): return p.region != "leh")
	SceneryStore.need_path = DIR + "/need_before_ladakh.json"
	SceneryFixture.write(SceneryStore.need_path, JSON.stringify(old))
	SceneryStore.forget()


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if _fx != null:
		_fx.end()
		_fx = null


func _add(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func test_a_region_without_a_pack_is_not_out_and_never_queued() -> String:
	_begin()
	if SceneryStore.out("leh") or not SceneryStore.out("kerala"):
		return "out: leh %s, kerala %s" % [SceneryStore.out("leh"), SceneryStore.out("kerala")]
	var loader: SceneryInstall = _add(SceneryFixture.Loader.new())
	loader.get_regions(["leh", "kerala"])
	return "" if loader.queue == ["kerala"] else "queued: %s (Ladakh has nothing to download)" % [loader.queue]


func test_the_challenge_card_says_not_out_yet_with_only_a_way_back() -> String:
	_begin()
	var loader: SceneryInstall = _add(SceneryFixture.Loader.new())
	var card: SceneryGetCard = _add(SceneryGetCard.make(["leh"], "The Leh challenge needs it.", "Back", loader))
	var texts := "\n".join(card.find_children("*", "Label", true, false).map(func(l): return l.text))
	var buttons: Array = card.find_children("*", "Button", true, false).map(func(b): return b.text)
	if not texts.contains("not out yet") or buttons != ["Back"]:
		return "card: %s | %s" % [texts.replace("\n", " / "), buttons]
	return ""


func test_options_show_it_without_a_size() -> String:
	_begin()
	var t: SceneryTab = _add(SceneryTab.new())
	var texts := "\n".join(t.rows["leh"].find_children("*", "Label", true, false).map(func(l): return l.text))
	return "" if texts.contains("Not out yet") and not texts.contains("MB") else "Ladakh row: %s" % texts.replace("\n", " / ")
