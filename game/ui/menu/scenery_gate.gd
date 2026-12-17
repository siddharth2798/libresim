class_name SceneryGate
extends Node
## The start screen's side of scenery regions (start_screen.gd owns one). Before anything flies it asks what the flight needs:
##   the start's region is missing   "Get the Kerala scenery?" (SceneryGetCard); the flight cannot start there without it
##   the planned route crosses one   "Part of this route is simple land": download, fly anyway or go back
## A download never starts a new flight by itself: the card closes and the player presses Fly. When a region comes in or goes,
## the maps read the land again. In a source checkout every region is there and none of this ever shows.

var host: Control  # start_screen.gd: modal_open()
var card: SceneryGetCard
var question: ConfirmCard
var fly_over: Array = []  # regions the player said to fly over as simple land, while this start screen lives


static func attach(host_: Control) -> SceneryGate:
	var g := SceneryGate.new()
	g.host = host_
	host_.add_child(g)
	Scenery.arrived.connect(g._land_changed)
	Scenery.removed.connect(g._land_changed)
	return g


## The gate of the start screen a control is on, null elsewhere (the pause screen, a page alone in a test).
static func near(n: Node) -> SceneryGate:
	while n != null:
		if "scenery_gate" in n:
			return n.scenery_gate
		n = n.get_parent()
	return null


func busy() -> bool:
	return card != null or question != null


## True when a flight with this setup must wait: a card is open now. `go` flies it after "Fly anyway".
func stops(setup: Dictionary, go: Callable) -> bool:
	if not SceneryStore.managed():
		return false
	var all := SceneryRegions.of_setup(setup)
	if all.is_empty():
		return false
	if not SceneryStore.has(str(all[0])):
		get_for_airport(str(setup.get("airport", "")))
		return true
	var over := SceneryStore.lacking(all).filter(func(r): return not r in fly_over)
	if over.is_empty():
		return false
	_ask_route(over, go)
	return true


## A lesson or a challenge that was just written into the setup: when it starts in a missing region it waits, and the
## free-flight setup comes back.
func stops_lesson() -> bool:
	var r := RegionMark.lacks(str(Session.setup.get("airport", "")))
	if r == "":
		return false
	var what := "challenge" if Session.mode == "challenge" else "lesson"
	Session.end_lesson()
	get_for([r], "This %s starts there." % what)
	return true


## A saved flight at this place (metres from the origin). It goes on (`go`) once the scenery is in, if the player waited
## for it with the card open.
func stops_at(e: float, n: float, go: Callable) -> bool:
	var r := SceneryRegions.at(e, n)
	if SceneryStore.has(r):
		return false
	get_for([r], "This saved flight is over it. The flight continues once the scenery is in.", "Back", go)
	return true


func get_for_airport(icao: String) -> void:
	var r := RegionMark.lacks(icao)
	if r != "":
		get_for([r], "%s is in this region. Your flight setup is kept, and you can use the menus while it downloads." % icao, "Choose another airport")


## Open the download card for these regions. `go`: what happens when they are in while the card is open.
func get_for(regions: Array, why := "", back := "Back", go := Callable()) -> void:
	if busy() or host.modal_open():
		return
	card = SceneryGetCard.make(regions, why, back)
	card.continues = go.is_valid()
	card.closed.connect(_close_card)
	card.all_in.connect(func():
		_close_card()
		if go.is_valid():
			go.call())
	host.add_child(card)


func _close_card() -> void:
	if card != null:
		card.queue_free()
		card = null


func _ask_route(over: Array, go: Callable) -> void:
	var lines: Array[String] = []
	for r in over:
		lines.append("%s, %s" % [SceneryRegions.label(str(r)), UpdateFeed.size_text(SceneryStore.download_bytes(str(r)))])
	var one := over.size() == 1
	question = ConfirmCard.ask("Part of this route is simple land", "You fly over %s not installed. There the land has no buildings and little detail." % ("a region that is" if one else "%d regions that are" % over.size()),
		"Fly anyway", ScenicTheme.WARN, lines, "land")
	question.name = "RouteOverMissing"
	question.extra_text = "Download %s, %s" % ["it" if one else "both" if over.size() == 2 else "all %d" % over.size(), UpdateFeed.size_text(SceneryStep.bytes_of(over))]
	question.extra.connect(func():
		_close_question()
		get_for(over, "Your planned route flies over %s." % ("it" if over.size() == 1 else "them")))
	question.confirmed.connect(func():
		fly_over.append_array(over)
		_close_question()
		go.call())
	question.cancelled.connect(_close_question)
	host.add_child(question)


func _close_question() -> void:
	if question != null:
		question.queue_free()
		question = null


func _land_changed(_region: String) -> void:
	MapTiles.reload()
