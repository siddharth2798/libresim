class_name SimRateControl
extends Node
## Runs the time acceleration of a flight (world/flight.tscn): takes the wanted step (SimRate.STEP), refuses it on the ground, in
## a lesson, a challenge or a replay, holds normal speed while paused, goes back to 1x when something needs the pilot
## (core/sim_rate_guard.gd) and one step down when the computer cannot keep up. Every change that the pilot did not make
## says why on a card. At 1x it reads one property a frame.

var guard := SimRateGuard.new()
var _step := 0
var _last_us := 0


func _ready() -> void:
	Props.set_v(SimRate.STEP, 0)
	Props.set_v(SimRate.RATE, 1)


func _exit_tree() -> void:
	SimRate.stop()
	SimRate.apply(1)  # the menus and the next flight start at normal speed


func _process(dt: float) -> void:
	var want := clampi(int(Props.get_v(SimRate.STEP, 0)), 0, SimRate.STEPS.size() - 1)
	if want == 0:
		_step = 0
		SimRate.apply(1)
		return
	var why := SimRateGuard.blocked()
	if why != "":
		_end(why, "Normal speed" if _step > 0 else "Fast time")
		return
	if _step == 0:
		guard.rebase()
	elif want != _step:
		guard.reset_window()
	_step = want
	var now := Time.get_ticks_usec()
	var wall := float(now - _last_us) / 1.0e6
	_last_us = now
	if SimHold.active():
		SimRate.apply(1)
		guard.reset_window()
		return
	why = guard.event()
	if why != "":
		_end(why, "Normal speed")
		return
	var rate := SimRate.STEPS[_step]
	why = guard.too_much(dt, wall, rate) if SimRate.current() == rate else ""
	if why != "":
		_step -= 1
		Props.set_v(SimRate.STEP, _step)
		guard.reset_window()
		_say("Fast time %d×" % SimRate.STEPS[_step] if _step > 0 else "Normal speed", why)
	SimRate.apply(SimRate.STEPS[_step])


func _end(why: String, title: String) -> void:
	_step = 0
	SimRate.stop()
	SimRate.apply(1)
	if why != "-":
		_say(title, why)


func _say(title: String, detail: String) -> void:
	var n := get_tree().get_first_node_in_group("notifications") as Notifications if is_inside_tree() else null
	if n != null:
		n.post(title, detail, Notifications.INFO, "sim_rate")
