class_name CockpitKnob
extends RefCounted
## A rotary knob on the cockpit panel (aircraft.json cockpit.levers "kind": "knob"; CockpitPick hands it the drag and
## the click). Item fields:
##   step       value per detent (default 1);  step_px  pointer pixels per detent (default 6, pointer up = more)
##   step_alt   {"prop": bool property, "step": detent while it is set} (the FCU ALT 100 / 1000 selector); a big
##              detent first lands on a whole multiple of itself
##   range      [lo, hi]: clamped, or with "wrap": true wrapped (heading 0..359)
##   values     [a, b, ...]: detents are these values instead (ND range and mode)
##   fallback   property read while the drive was never set (BARO: the weather QNH)
##   default    value read while neither the drive nor the fallback is set (a G1000 standby frequency: what the bar shows)
##   digit      "mhz" or "khz": a radio's dual knob (C208 G1000 bezel). Outer "mhz" steps whole MHz within "range" [lo, hi]
##              and keeps the kHz; inner "khz" steps `step` and wraps inside the MHz (as the real knob, no carry)
##   when_on    {"prop": bool property, "set": {fields}}: while the property is set the knob works on these fields instead (the FCU
##              SPD knob turns the Mach window, drive controls/fcu/mach_sel, while SPD/MACH is on); see active()
##   push       {prop: value, ...} written on a click; pull: the same on Shift+click (FCU managed / selected,
##              BARO QNH / STD). A knob with `values` and no push / pull steps to the next / previous value instead.
##   push_pulse / pull_pulse   an int counter a push (pull) adds 1 to (the C208 HDG knob: controls/afcs/hdg_sync)
##   id         the knob's cockpit.levers key (hdg_sel, baro_cpt): a push / pull also bumps the counter motion_path(id, pull),
##              which CockpitLevers watches to spring the 3D knob. Only pilot input bumps it (a click, the key, the 2D FCU
##              card), so the autoflight withdrawing a mode (HDG pushed with no route) does not pop the knob back out.


## The counter a push (or pull) of knob `id` bumps.
static func motion_path(id: String, pull: bool) -> String:
	return "cockpit/knob/%s/%s" % [id, "pull" if pull else "push"]


static func bump(id: String, pull: bool) -> void:
	var p := motion_path(id, pull)
	Props.set_v(p, int(Props.get_v(p, 0)) + 1)


static func turn(item: Dictionary, drag_dy: float) -> void:
	var acc := float(item.get("acc", 0.0)) - drag_dy / maxf(float(item.get("step_px", 6.0)), 1.0)
	var n := int(acc)  # whole detents, toward zero
	item["acc"] = acc - n
	if n != 0:
		var a := active(item)
		Props.set_v(str(a.drive), value_after(a, current(a), n))


## A click (push) or Shift+click (pull).
static func click(item: Dictionary, pull: bool) -> void:
	item = active(item)
	var spec: Variant = item.get("pull" if pull else "push")
	var pulse := str(item.get("pull_pulse" if pull else "push_pulse", ""))
	if pulse != "":
		Props.set_v(pulse, int(Props.get_v(pulse, 0)) + 1)
	if spec is Dictionary:
		for p in spec:
			Props.set_v(str(p), spec[p])
	elif item.get("values") is Array and pulse == "":
		Props.set_v(str(item.drive), value_after(item, current(item), -1 if pull else 1, true))
	if (spec is Dictionary or pulse != "") and str(item.get("id", "")) != "":
		bump(str(item.id), pull)


## The item as it works now: `item` with its "when_on" fields applied while that property is set.
static func active(item: Dictionary) -> Dictionary:
	var w: Variant = item.get("when_on")
	if w is Dictionary and Props.get_b(str(w.get("prop", ""))):
		var a := item.duplicate()
		a.merge(w.get("set", {}), true)
		return a
	return item


## The drive now: the property, else the fallback property, else the bottom of the range (or the first value).
static func current(item: Dictionary) -> float:
	var drive := str(item.get("drive", ""))
	if Props.has(drive):
		return Props.get_f(drive)
	var fb := str(item.get("fallback", ""))
	if fb != "" and Props.has(fb):
		return Props.get_f(fb)
	if item.has("default"):
		return float(item.default)
	var vals: Variant = item.get("values")
	if vals is Array and not (vals as Array).is_empty():
		return float(vals[0])
	var r: Array = item.get("range", [0.0, 0.0])
	return float(r[0])


## The value `n` detents on from `v`. `cycle` wraps a list of values (a click); a drag stops at the ends.
static func value_after(item: Dictionary, v: float, n: int, cycle := false) -> float:
	var vals: Variant = item.get("values")
	if vals is Array and not (vals as Array).is_empty():
		var list: Array = vals
		var i := 0
		for k in list.size():
			if absf(float(list[k]) - v) < absf(float(list[i]) - v):
				i = k
		i = posmod(i + n, list.size()) if cycle else clampi(i + n, 0, list.size() - 1)
		return float(list[i])
	if item.has("digit"):
		return digit_after(item, v, n)
	var st := step_of(item)
	var out := v
	var off_grid := absf(v / st - roundf(v / st)) > 1.0e-4
	if st > float(item.get("step", 1.0)) + 1.0e-6 and off_grid:  # the first big detent lands on the next multiple
		out = (ceilf(v / st) if n > 0 else floorf(v / st)) * st
		n -= signi(n)
	out += n * st
	var r: Array = item.get("range", [])
	if r.size() == 2:
		var lo := float(r[0])
		var hi := float(r[1])
		if item.get("wrap", false):
			return wrapf(out, lo, hi + float(item.get("step", 1.0)))
		return clampf(out, lo, hi)
	return out


## A radio frequency `n` detents of the outer (whole MHz, wraps within "range") or inner (kHz, wraps inside the MHz) knob.
static func digit_after(item: Dictionary, v: float, n: int) -> float:
	var r: Array = item.get("range", [0.0, 0.0])
	var lo := float(r[0])
	var hi := floorf(float(r[1]))
	var mhz := floorf(v + 1.0e-6)
	var khz := v - mhz
	if str(item.digit) == "mhz":
		mhz = wrapf(mhz + n, lo, hi + 1.0)
	else:
		var st := float(item.get("step", 0.025))
		khz = posmod(roundi(khz / st) + n, roundi(1.0 / st)) * st  # whole channels: no float creep into the next MHz
		mhz = clampf(mhz, lo, hi)
	return snappedf(mhz + khz, 0.001)


static func step_of(item: Dictionary) -> float:
	var alt: Variant = item.get("step_alt")
	if alt is Dictionary and Props.get_b(str(alt.get("prop", ""))):
		return float(alt.get("step", 1.0))
	return float(item.get("step", 1.0))
