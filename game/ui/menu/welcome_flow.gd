class_name WelcomeFlow
extends Node
## The first launch, for somebody who has never seen the game (pilot_flow.gd owns one): the opening story before "Who's
## flying?", then, for every new pilot once, the tour of the start screen that ends at lesson 1. The story belongs to the
## computer (it shows while there is no pilot yet and no older save), the tour to the pilot (PilotStore "tour": "due" until it
## ended or was skipped), so players from before this never see either. Only one thing is open at a time: while one of them is
## up the start screen counts as having a modal open, so the internet question and the Captain Pack offer wait, and are let
## through when it ends. Options > Training aids plays both again. Outside an interactive run (tests, probes, --shot) nothing
## opens by itself (`auto`).

const GROUP := "welcome_flow"

static var force := -1  # tests: -1 decide, 0 never, 1 always by itself

var host: Control  # start_screen.gd: go(), screen(), cur, update_ui, captain_watch
var auto := true
var story: OpeningStory
var tour: WelcomeTour


static func attach(start_screen: Control) -> WelcomeFlow:
	var w := WelcomeFlow.new()
	w.host = start_screen
	w.auto = Session.interactive() if force < 0 else force == 1
	w.add_to_group(GROUP)
	start_screen.add_child(w)
	return w


func busy() -> bool:
	return story != null or tour != null


## The story now, if this is a first launch, then `after`; else `after` at once.
func first_launch(after: Callable) -> void:
	if auto and Pilots.count() == 0 and not Pilots.store.has_legacy():
		tell(after)
	else:
		after.call()


func tell(after: Callable) -> void:
	if busy():
		return
	story = OpeningStory.new()
	story.done.connect(func():
		story.queue_free()
		story = null
		after.call())
	host.add_child(story)
	_credit_on_top()


## The pictures lie over the licensed map imagery: its credit line stays in view.
func _credit_on_top() -> void:
	var credits := host.get_node_or_null("Credits")
	if credits != null:
		host.move_child(credits, -1)


## A pilot was chosen and Home is up: the tour, if they have not had it.
func pilot_chosen() -> void:
	if auto and str(Pilots.current().get("tour", "")) == "due":
		start_tour()


func start_tour() -> void:
	if busy():
		return
	tour = WelcomeTour.new(host)
	tour.go_requested.connect(_show)
	tour.ended.connect(_tour_ended)
	host.add_child(tour)
	_credit_on_top()


func _show(screen: String) -> void:
	if host.cur != screen:
		host.go(screen)


func _tour_ended(start_lesson: bool) -> void:
	tour.queue_free()
	tour = null
	Pilots.mark_toured()
	var s: Control = host.screen(host.cur)
	if host.cur == "training":
		var cards: Array = s.page.cards()
		if start_lesson:
			s.page._select(0)
			s.on_primary()
			return
		if not cards.is_empty():
			cards[0].grab_focus()
	elif s != null and s.has_method("enter"):
		s.enter()
	host.update_ui.shown()  # the questions that waited
	if host.captain_watch != null:
		host.captain_watch.check.call_deferred()


## Options > Training aids: both again, from any start-screen page.
func replay() -> void:
	tell(func():
		host.go("home")
		start_tour())
