class_name AfcsKeys
extends RefCounted
## Default keys of the GFC 700 AFCS actions (input/control_actions.gd group "afcs", systems/gfc700.gd), added to
## KeyBindings.defaults(): the mode keys on Alt + the key's letter, the HDG / ALT SEL / CRS knobs on Ctrl+Shift + arrows / , .

const ALT_KEYS := {"afcs_ap": KEY_A, "afcs_fd": KEY_F, "afcs_yd": KEY_Q, "afcs_hdg": KEY_H, "afcs_nav": KEY_N, "afcs_apr": KEY_P,
	"afcs_bc": KEY_B, "afcs_alt": KEY_L, "afcs_vs": KEY_V, "afcs_flc": KEY_C, "afcs_ga": KEY_G, "afcs_cws": KEY_S,
	"afcs_disc": KEY_K, "afcs_nose_up": KEY_KP_2, "afcs_nose_dn": KEY_KP_8}  # AP DISC Alt+K: Backspace chords are the A320's


static func add_defaults(t: Dictionary) -> void:
	for a in ALT_KEYS:
		t[a] = [KeyBindings.spec(ALT_KEYS[a], false, false, true)]
	t.afcs_lvl = [KeyBindings.spec(KEY_L, true, false, true)]  # Shift+Alt+L
	t.afcs_vnv = []
	t.afcs_bank = []
	t.afcs_hdg_left = [KeyBindings.spec(KEY_LEFT, true, true)]
	t.afcs_hdg_right = [KeyBindings.spec(KEY_RIGHT, true, true)]
	t.afcs_hdg_sync = [KeyBindings.spec(KEY_H, true, true)]  # Ctrl+Shift+H: push HDG (the bug to the heading)
	t.afcs_alt_up = [KeyBindings.spec(KEY_UP, true, true)]
	t.afcs_alt_down = [KeyBindings.spec(KEY_DOWN, true, true)]
	t.afcs_crs_left = [KeyBindings.spec(KEY_COMMA, true, true)]
	t.afcs_crs_right = [KeyBindings.spec(KEY_PERIOD, true, true)]
