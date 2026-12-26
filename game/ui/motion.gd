class_name Motion
extends RefCounted
## The menus' motion (UI plan C 3.3 and C8): a screen, sheet, tab page or dialog that appears fades in over
## ScenicTheme.FADE_S (0.15 s) while it rises SLIDE units into place. Options > Display > Reduce motion (UserOptions
## reduce_motion) turns it off: things appear at once. Godot does not report the system's own "reduce motion" setting, so
## the option is the only switch. One tween per control at a time; a new one replaces it. Nothing runs per frame when idle.

const SLIDE := 8.0  # UI units


static func reduced() -> bool:
	return bool(UserOptions.get_v("reduce_motion"))


## Fade `c` in (and let it rise into place). Returns the tween, or null when motion is reduced or `c` is not in the tree.
static func appear(c: CanvasItem, slide := true) -> Tween:
	if c == null or not c.is_inside_tree() or reduced():
		if c != null:
			c.modulate.a = 1.0
		return null
	var old: Tween = c.get_meta("motion_tween") if c.has_meta("motion_tween") else null
	if old != null and old.is_valid():
		old.kill()
	var t := c.create_tween()
	t.set_ignore_time_scale(true)  # fast time (core/sim_rate.gd) does not hurry the menus
	t.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	c.modulate.a = 0.0
	t.tween_property(c, "modulate:a", 1.0, ScenicTheme.FADE_S)
	if slide and c is Control and not (c.get_parent() is Container):  # a container would put it back at once
		var ctl := c as Control
		var end := ctl.position
		ctl.position = end + Vector2(0.0, SLIDE)
		t.parallel().tween_property(ctl, "position", end, ScenicTheme.FADE_S)
	c.set_meta("motion_tween", t)
	return t
