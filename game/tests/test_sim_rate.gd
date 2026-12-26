extends Node
## Time acceleration (core/sim_rate.gd, sim_rate_guard.gd, sim_rate_control.gd). The button: test_sim_rate_button.gd.

const TOUCHED := ["sim/rate_step", "sim/rate", "sim/hold", "fdm/wow", "fdm/agl_m", "fdm/stall_warning", "damage/crashed", "damage/events",
	"failures/engine", "failures/vacuum_pump", "ap/disconnect_warning", "atc/stamp", "atc/last_tx", "atc/log", "avionics/fms/to_tod_nm", "replay/active"]

var _was := {}
var _training := ""


## A flight in the cruise, high up, with nothing going on.
func _cruise() -> SimRateControl:
	if _was.is_empty():
		_training = Session.training
		for p in TOUCHED:
			_was[p] = Props.get_v(p) if Props.has(p) else null
	for p in TOUCHED:
		Props.erase(p)
	Session.training = ""
	Props.set_v("fdm/agl_m", 2000.0)
	Props.set_v("avionics/fms/to_tod_nm", 40.0)
	var c := SimRateControl.new()
	add_child(c)
	c.set_process(false)
	return c


func teardown() -> void:
	for c in get_children():
		c.free()
	SimRate.apply(1)
	for p in _was:
		if _was[p] == null:
			Props.erase(p)
		else:
			Props.set_v(p, _was[p])
	if not _was.is_empty():
		Session.training = _training
	_was = {}


func test_sim_rate_keeps_the_physics_step() -> String:
	if int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) != SimRate.BASE_HZ:
		return "BASE_HZ is not the project's tick rate"
	if int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame")) != SimRate.BASE_CAP:
		return "BASE_CAP is not the project's step cap"
	if SimRate.STEPS != ([1, 2, 3, 5] as Array[int]):
		return "steps are %s" % [SimRate.STEPS]
	for r in SimRate.STEPS:
		SimRate.apply(r)
		if not is_equal_approx(Engine.time_scale / Engine.physics_ticks_per_second, 1.0 / 120.0):
			return "%dx: a physics step is %f s" % [r, Engine.time_scale / Engine.physics_ticks_per_second]
		if Engine.max_physics_steps_per_frame < 120 * r / 30 or Engine.max_physics_steps_per_frame > 24:
			return "%dx: %d steps a frame (30 fps needs %d)" % [r, Engine.max_physics_steps_per_frame, 120 * r / 30]
		if not is_equal_approx(SimRate.real(Engine.time_scale / 60.0), 1.0 / 60.0):
			return "%dx: real() is not the player's time" % r
	SimRate.apply(1)
	if Engine.time_scale != 1.0 or Engine.physics_ticks_per_second != 120 or Engine.max_physics_steps_per_frame != 8:
		return "1x does not restore the engine"
	Engine.time_scale = 0.5  # a debug scene's own scale
	SimRate.apply(1)
	var kept := Engine.time_scale == 0.5
	Engine.time_scale = 1.0
	return "" if kept else "apply(1) at 1x wrote over another time scale"


func test_sim_rate_keys_step_and_stop_at_the_ends() -> String:
	var c := _cruise()
	for want in [2, 3, 5, 5]:
		ControlSteps.press("time_faster")
		c._process(0.016)
		if SimRate.current() != want or int(Props.get_v("sim/rate")) != want:
			return "faster gave %d, want %d" % [SimRate.current(), want]
	ControlSteps.press("time_slower")
	c._process(0.016)
	if SimRate.current() != 3:
		return "slower gave %d" % SimRate.current()
	ControlSteps.press("time_normal")
	c._process(0.016)
	if SimRate.current() != 1:
		return "normal gave %d" % SimRate.current()
	for a in ["time_faster", "time_slower", "time_normal"]:
		if not a in KeyBindings.PRESS or not KeyBindings.LABELS.has(a) or not a in InputBindings.BUTTONS or not InputBindings.LABELS.has(a):
			return "%s cannot be bound" % a
		if (KeyBindings.defaults()[a] as Array).is_empty() or ControlActions.group_of(a) != "":
			return "%s has no key or not every aircraft offers it" % a
	return "" if int(ControlActions.INT_STEPS.time_faster[3]) == SimRate.STEPS.size() - 1 else "the keys do not reach the last step"


func test_sim_rate_is_refused_where_it_does_not_belong() -> String:
	var c := _cruise()
	for w in [["fdm/wow", true], ["damage/crashed", true], ["replay/active", true]]:
		Props.set_v(w[0], w[1])
		Props.set_v("sim/rate_step", 2)
		c._process(0.016)
		if SimRate.current() != 1 or int(Props.get_v("sim/rate_step")) != 0:
			return "runs fast with %s" % w[0]
		Props.erase(w[0])
	Session.training = "landing"
	Props.set_v("sim/rate_step", 2)
	c._process(0.016)
	if SimRate.current() != 1:
		return "runs fast in a lesson"
	return ""


func test_sim_rate_holds_while_paused_and_ends_with_the_flight() -> String:
	var c := _cruise()
	Props.set_v("sim/rate_step", 3)
	c._process(0.016)
	Props.set_v("sim/hold", true)
	c._process(0.016)
	if SimRate.current() != 1:
		return "the pause screen runs at %dx" % SimRate.current()
	Props.set_v("sim/hold", false)
	c._process(0.016)
	if SimRate.current() != 5:
		return "after the pause: %dx, want 5x again" % SimRate.current()
	remove_child(c)
	c.free()
	if SimRate.current() != 1 or Engine.time_scale != 1.0 or int(Props.get_v("sim/rate_step")) != 0:
		return "leaving the flight kept the fast time"
	var kc := KeyboardControls.new()
	Props.set_v("sim/rate_step", 3)
	kc.reset_flight()
	kc.free()
	return "" if int(Props.get_v("sim/rate_step")) == 0 else "a restart (F5) kept the fast time"


func test_sim_rate_drops_when_the_pilot_is_needed() -> String:
	var c := _cruise()
	for e in [["fdm/stall_warning", true], ["fdm/agl_m", 290.0], ["damage/events", ["Flap damaged"]], ["failures/vacuum_pump", true],
			["ap/disconnect_warning", true], ["avionics/fms/to_tod_nm", 1.5]]:
		var before: Variant = Props.get_v(e[0]) if Props.has(e[0]) else null
		Props.set_v("sim/rate_step", 3)
		c._process(0.016)
		c._process(0.016)
		if SimRate.current() != 5:
			return "before %s: %dx" % [e[0], SimRate.current()]
		Props.set_v(e[0], e[1])
		c._process(0.016)
		if SimRate.current() != 1 or int(Props.get_v("sim/rate_step")) != 0:
			return "%s did not bring normal speed" % e[0]
		Props.set_v("sim/rate_step", 1)  # the pilot has seen it and speeds up again
		c._process(0.016)
		c._process(0.016)
		if SimRate.current() != 2:
			return "%s: the pilot cannot speed up again" % e[0]
		Props.set_v("sim/rate_step", 0)
		c._process(0.016)
		if before == null:
			Props.erase(e[0])
		else:
			Props.set_v(e[0], before)
	return ""


func test_sim_rate_drops_for_every_failure_the_pilot_is_told_of() -> String:
	_cruise()
	var m := FailureManager.new()  # the F9 page's own way to break something
	var was: bool = Session.setup.get("notify", true)
	var out := ""
	for tell in [true, false]:
		Session.setup.notify = tell
		Props.erase("failures/engine")
		var g := SimRateGuard.new()
		g.rebase()
		m.fail_now("engine")
		if (g.event() != "") != tell:
			out = "failure from F9, announced %s: drop should be %s" % [tell, tell]
	Session.setup.notify = was
	m.free()
	return out


func test_sim_rate_low_call_does_not_repeat_over_rough_ground() -> String:
	_cruise()
	var g := SimRateGuard.new()
	g.rebase()
	var n := 0
	for ft in [1500.0, 990.0, 1010.0, 980.0, 1200.0, 950.0]:
		Props.set_v("fdm/agl_m", Units.ft_to_m(ft))
		n += int(g.event() != "")
	if n != 1:
		return "%d calls, want 1" % n
	Props.set_v("fdm/agl_m", Units.ft_to_m(1200.0))
	g.rebase()  # fast time started at 1,200 ft, going down
	Props.set_v("fdm/agl_m", Units.ft_to_m(990.0))
	if g.event() == "":
		return "no call when fast time was started at 1,200 ft"
	Props.set_v("fdm/agl_m", Units.ft_to_m(1400.0))
	g.event()
	Props.set_v("fdm/agl_m", Units.ft_to_m(900.0))
	return "" if g.event() != "" else "the next descent is not called"


func test_sim_rate_drops_for_the_controller_only() -> String:
	_cruise()
	var g := SimRateGuard.new()
	g.rebase()
	var c := AtcController.new()  # the real radio, so the test knows what it publishes
	for r in [["pilot", false], ["advisory", false], ["atc", true]]:
		c.say_raw(r[0], "x", "text " + r[0], "", 0.0)
		c.update(1.0)
		_publish(c)
		if (g.event() != "") != r[1]:
			c.dispose()
			return "a transmission of kind %s: drop should be %s" % r
	c.rev += 1  # the state moved (a new frequency), nothing was said
	_publish(c)
	c.dispose()
	return "" if g.event() == "" else "dropped without a transmission"


## As AtcSession.publish.
func _publish(c: AtcController) -> void:
	var d := c.export()
	for k in ["atc/last_tx", "atc/log"]:
		Props.set_v(k, d[k])
	Props.set_v("atc/stamp", "1:%d" % c.rev)


func test_sim_rate_steps_down_when_the_computer_cannot_hold_it() -> String:
	var g := SimRateGuard.new()
	for i in 1200:  # 20 s at 60 fps, 5x reached
		if g.too_much(5.0 / 60.0, 1.0 / 60.0, 5) != "":
			return "a computer that holds 5x was slowed"
	var t := 0.0
	while t < 20.0 and g.too_much(24.0 / 120.0, 0.1, 5) == "":  # 10 fps: 24 steps a frame, 2x reached
		t += 0.1
	if t < 4.0 or t > 7.0:
		return "5x at 10 fps ended after %.1f s, want about 5" % t
	g.reset_window()
	for i in 40:
		if g.too_much(0.2, 1.0, 5) != "":
			return "loading hitches count as a slow computer"
	return ""


## Seconds until the guard asks for a slower rate, at `fps` with the rate reached; 20 = it does not.
func _until_slower(g: SimRateGuard, fps: float, rate: int) -> float:
	var t := 0.0
	while t < 20.0 and g.too_much(rate / fps, 1.0 / fps, rate) == "":
		t += 1.0 / fps
	return t


func test_sim_rate_steps_down_when_it_makes_the_picture_jerky() -> String:
	var g := SimRateGuard.new()
	g.base_fps = 60.0
	var t := _until_slower(g, 26.0, 5)
	if t < 4.0 or t > 7.0:
		return "5x held at 26 fps (60 at 1x) ended after %.1f s, want about 5" % t
	if _until_slower(g, 40.0, 3) < 20.0:
		return "3x at 40 fps was slowed too"
	for c in [[60.0, 35.0, "35 fps is enough"], [25.0, 22.0, "it was below 30 fps at 1x already"], [30.0, 29.5, "a 30 fps screen"]]:
		g = SimRateGuard.new()
		g.base_fps = c[0]
		if _until_slower(g, c[1], 5) < 20.0:
			return "slowed although " + c[2]
	g = SimRateGuard.new()
	g.base_fps = 60.0
	_until_slower(g, 25.0, 5)
	g.reset_window()
	return "" if _until_slower(g, 26.0, 3) >= 20.0 else "went on slowing down although the slower rate did not help"


func test_sim_rate_player_timers_run_in_real_time() -> String:
	var kc := KeyboardControls.new()
	add_child(kc)
	kc.set_process(false)
	SimRate.apply(5)
	kc.yaw = 1.0
	kc._process(0.5)  # 0.1 s for the player: SPRING takes 0.25 off, not all of it
	if not is_equal_approx(kc.yaw, 1.0 - KeyboardControls.SPRING * 0.1):
		return "at 5x the keys move the controls 5 times as fast (yaw %.2f)" % kc.yaw
	var n := Notifications.new()
	add_child(n)
	n.set_process(false)
	n.post("Card", "", Notifications.INFO)
	n._process(Notifications.LIFE[0] * 2.0)  # 2 s for the player
	return "" if n.has("Card") else "a card is gone after a fifth of its time"
