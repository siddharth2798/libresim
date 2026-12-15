class_name UpdateUi
extends Node
## The start screen's side of updates (start_screen.gd owns one): the one-time internet question on the home screen, and
## the card behind the top bar's pill. Only one question is open at a time (start_screen.modal_open), so the Captain Pack
## offer waits for this one. Outside an interactive run (tests, probes, --shot) nothing opens by itself (`auto`).

var host: Control  # start_screen.gd: cur, modal_open(), top_bar, captain_watch
var auto := true
var offer: InternetOffer
var card: UpdateCard


static func attach(host_: Control) -> UpdateUi:
	var u := UpdateUi.new()
	u.host = host_
	u.auto = Session.interactive()
	host_.add_child(u)
	host_.top_bar.update_pill.pressed.connect(u.open_card)
	return u


func busy() -> bool:
	return offer != null or card != null


## A screen is shown: on the home screen ask, if this build can update and the player has not answered yet.
func shown() -> void:
	if auto:
		ask.call_deferred()


func ask() -> bool:
	if host.cur != "home" or host.modal_open() or not Updates.enabled() or not Internet.unanswered():
		return false
	offer = InternetOffer.new()
	offer.chosen.connect(_answered)
	host.add_child(offer)
	return true


func _answered(on: bool) -> void:
	offer.queue_free()
	offer = null
	_focus_home()
	if on:
		Updates.check()
	if auto and host.captain_watch != null:
		host.captain_watch.check()  # its own question waited for this one


func open_card() -> void:
	if busy() or host.modal_open():
		return
	card = UpdateCard.new()
	card.closed.connect(_close_card)
	host.add_child(card)


func _close_card() -> void:
	if card != null:
		card.queue_free()
		card = null
		_focus_home()


func _focus_home() -> void:
	var h = host.screen("home")
	if h != null and h.is_visible_in_tree():
		h.enter()
