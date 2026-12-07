class_name FlyConfirm
extends ConfirmCard
## "Fly anyway?" of the Free-flight Fly paths (UI plan C, 4.8: the shared ConfirmCard): the problems SetupChecks found
## ("bad" reasons only) as bullets, Go back and Fly anyway. Fly is never blocked; this only asks. Focus starts on Go back,
## Esc = Go back, Enter presses the focused button; while it is open it takes every key, so nothing behind it reacts.
## Use: var m := FlyConfirm.make(SetupChecks.reasons(...)); parent.add_child(m); m.confirmed / m.cancelled.

var reasons: Array[String] = []
var fly_btn: Button  # the action button
var reason_labels: Array[Label] = []  # one per reason


static func make(bad: Array[String]) -> FlyConfirm:
	var m := FlyConfirm.new()
	m.reasons = bad
	var intro := "This setup has %s you will feel in flight. You can still fly: nothing is blocked." % ("problems" if bad.size() > 1 else "a problem")
	m.setup("Fly anyway?", intro, "Fly anyway  ▶", ScenicTheme.WARN, bad)
	return m


func _ready() -> void:
	super()
	name = "FlyConfirm"
	fly_btn = action_btn
	reason_labels = line_labels
