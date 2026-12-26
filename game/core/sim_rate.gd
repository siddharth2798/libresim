class_name SimRate
extends RefCounted
## Time acceleration (1x 2x 3x 5x; docs/USAGE.md "Fast time"). The pilot's choice is the Prop STEP (an index into STEPS: keys,
## joystick, ui/sim_rate_button.gd); core/sim_rate_control.gd decides whether it may run and calls apply().
## The flight model's step never changes: Engine.time_scale alone would stretch the 1/120 s physics step to 1/24 s at 5x, so the
## tick rate goes up with it (dt = time_scale / ticks per second = 1/120 s at every rate) and the model, the autopilot and the
## systems do the same sums as at 1x, only sooner. The price is that many times the physics work per frame. More steps are allowed per frame, but only as many as the rate
## needs down to about 20-25 fps (steps_cap); below that the governor lowers the rate instead (core/sim_rate_guard.gd).
## Sound is not scaled by the engine. What belongs to the player and not to the world (keys, camera, cards) uses real(dt).

const STEPS: Array[int] = [1, 2, 3, 5]
const BASE_HZ := 120  # project.godot physics/common/physics_ticks_per_second
const BASE_CAP := 8  # Godot's default max_physics_steps_per_frame, kept at 1x
const STEP := "sim/rate_step"  # int, wanted: index into STEPS
const RATE := "sim/rate"  # int, running: 1 while paused or refused

static var _applied := 1


## The rate the engine runs at now.
static func current() -> int:
	return _applied


## The wanted rate.
static func wanted() -> int:
	return STEPS[clampi(int(Props.get_v(STEP, 0)), 0, STEPS.size() - 1)]


## Physics steps allowed in one frame at this rate.
static func steps_cap(rate: int) -> int:
	return maxi(BASE_CAP, 4 * rate + 4)


## Run the engine at `rate`. Nothing is written while it does not change, so a debug scene that sets
## Engine.time_scale itself keeps its value.
static func apply(rate: int) -> void:
	if rate == _applied:
		return
	_applied = rate
	Engine.time_scale = float(rate)
	Engine.physics_ticks_per_second = BASE_HZ * rate
	Engine.max_physics_steps_per_frame = steps_cap(rate)
	Props.set_v(RATE, rate)


## Back to normal speed (a restart, a loaded flight): the control node applies it.
static func stop() -> void:
	if int(Props.get_v(STEP, 0)) != 0:
		Props.set_v(STEP, 0)
	Props.set_v(RATE, _applied)  # a loaded flight may have brought the rate it was saved at


## Seconds on the player's clock for a frame time `dt` the engine has scaled.
static func real(dt: float) -> float:
	return dt / float(_applied)
