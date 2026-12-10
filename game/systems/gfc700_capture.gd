class_name Gfc700Capture
extends RefCounted
## The GFC 700's automatic mode transitions (static, on a Gfc700Modes `m`, pure logic):
## lateral: a tracked source lost or the CDI moved (back to ROL, the new source armed, flashing), an armed course captured
## (Gfc700Lateral.capture), GA / TO lateral ends once airborne with another vertical mode;
## vertical: ALTS armed in PIT / VS / FLC / GA / TO while the selection is 50 ft or more away, captured within the band the
## vertical speed needs (|vs| / K_CAP), ALT within 20 ft, a selection moved while capturing reverts to PIT; GS captured from
## LOC when the path is within a lead of the aircraft (below it, or up to 40 m above), lost GS reverts to PIT.

static func kind_of(mode: String) -> String:
	return {"VAPP": "VOR", "BC": "LOC"}.get(mode, mode)


static func lateral(m: Gfc700Modes, i: Gfc700Inputs) -> void:
	if m.lat_mode in Gfc700Modes.NAV and (i.nav.is_empty() or i.nav.kind != kind_of(m.lat_mode)):  # signal lost or CDI moved
		var re := "" if i.nav.is_empty() else (str(i.nav.kind) if m.lat_mode != "VAPP" else "VAPP")
		m._lateral(i, "ROL")
		m.lat_armed = re
		m.gs_armed = false
		m.lat_flash = Gfc700Modes.FLASH_S
	if m.lat_armed != "" and (i.nav.is_empty() or i.nav.kind != kind_of(m.lat_armed)):
		m.lat_armed = ""
		m.gs_armed = false
	if m.lat_armed != "" and Gfc700Lateral.capture(i, m.lat_armed):
		m.lat_mode = m.lat_armed
		m.lat_armed = ""
		m.lat.bank_cmd = i.roll
		m.lat_flash = Gfc700Modes.FLASH_S
	if m.lat_mode in ["TO", "GA"] and not i.wow and m.vert_mode != "GA" and m.vert_mode != "TO":
		m.lat_mode = "ROL"


static func vertical(m: Gfc700Modes, i: Gfc700Inputs) -> void:
	var to_sel := i.alt_sel - i.alt
	if m.vert_mode in ["PIT", "VS", "FLC", "GA", "TO"]:
		m.alts_armed = absf(to_sel) > Gfc700Modes.ALTS_ARM_M
		var closing := to_sel * i.vs > 0.0
		var band := absf(i.vs) / Gfc700Vertical.K_CAP + 3.0
		if m.alts_armed and closing and absf(to_sel) <= band and not (m.vert_mode == "TO" and i.wow):
			m.vert_mode = "ALTS"
			m.vert.sync(i)
			m.vert.vs_cap = i.vs
			m.vert.alt_ref = i.alt_sel
			m.sel_seen = i.alt_sel
			m.alts_armed = false
			m.vert_flash = Gfc700Modes.FLASH_S
	elif m.vert_mode == "ALTS":
		if absf(i.alt_sel - m.sel_seen) > Gfc700Modes.ALTS_CANCEL_M:  # the pilot moved the selection while capturing
			m._vertical(i, "PIT")
			m.vert_flash = Gfc700Modes.FLASH_S
		elif absf(to_sel) < Gfc700Modes.ALTS_DONE_M:
			m.vert_mode = "ALT"
			m.vert.alt_ref = i.alt_sel
	if m.gs_armed and m.lat_mode == "LOC" and i.nav.get("gs_valid", false) and i.nav.has("gs_err"):
		var nominal: float = -i.gs_mps * tan(float(i.nav.gs_rad))
		var lead := 12.0 + absf(nominal - i.vs) * 4.0
		var e: float = i.nav.gs_err
		if e >= -lead and e <= 40.0:
			m.gs_armed = false
			m.alts_armed = false
			m.vert.sync(i)
			m.vert_mode = "GS"
			m.vert_flash = Gfc700Modes.FLASH_S
	if m.vert_mode == "GS" and (m.lat_mode != "LOC" or not i.nav.get("gs_valid", false)):
		m._vertical(i, "PIT")
		m.vert_flash = Gfc700Modes.FLASH_S
