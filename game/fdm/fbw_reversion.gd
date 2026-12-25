class_name FbwReversion
extends RefCounted
## Which flight control law is active, from failures and configuration (simplified A320 reversion logic).
##   NORMAL    everything: load factor / roll rate laws, auto-trim, protections, yaw damper, turn coordination
##   ALTERNATE load factor law and auto-trim stay, protections lost (stall warning only), roll is direct
##   DIRECT    stick to surface, gearing only; the trim wheel moves the THS
## Triggers (Props "failures/<id>" flags, set by the failure manager or the systems):
##   adr_1..3 (or adr)    two or three air data references lost (AirDataSource) -> ALTERNATE; one: NORMAL
##   adirs                inertial reference lost                    -> ALTERNATE
##   elac (or elac_1 and elac_2)  both ELACs lost                    -> ALTERNATE (with sec: DIRECT)
##   hyd_G, hyd_B, hyd_Y  GREEN + BLUE or GREEN + YELLOW lost -> ALTERNATE, all three -> DIRECT; BLUE + YELLOW stays
##                        NORMAL (GREEN still feeds an elevator and the ailerons; sources: docs/knowledge/aircraft/a320_fbw.md)
##   fac                  no yaw damper, no rudder travel limit (the law itself is unchanged)
## and configuration: ALTERNATE with the landing gear down (gear_pos > 0.5) becomes DIRECT.
## `fcs/law_force` (Props, 0..2, absent = automatic) forces at least that law (tests, debugging).

enum {NORMAL, ALTERNATE, DIRECT}
const NAMES := ["NORMAL", "ALTERNATE", "DIRECT"]


## Letters of the lost hydraulic systems, in the order G, B, Y.
static func hyd_lost() -> Array:
	return ["G", "B", "Y"].filter(func(c: String) -> bool: return Props.get_b("failures/hyd_" + c))


## Returns [law, reason] ("" when NORMAL).
static func evaluate(gear_pos: float) -> Array:
	var law := NORMAL
	var why := ""
	var adr := AirDataSource.lost()
	if adr.size() >= 2:
		law = ALTERNATE
		why = "ADR " + "+".join(adr)
	elif Props.get_b("failures/adirs"):
		law = ALTERNATE
		why = "ADIRS"
	var hyd := hyd_lost()
	if hyd.size() >= 2 and "G" in hyd and law < ALTERNATE:
		law = ALTERNATE
		why = "HYD " + "+".join(hyd)
	var elac := Props.get_b("failures/elac") or (Props.get_b("failures/elac_1") and Props.get_b("failures/elac_2"))
	if elac and law < ALTERNATE:
		law = ALTERNATE
		why = "ELAC"
	if (elac and Props.get_b("failures/sec")) or hyd.size() == 3:
		law = DIRECT
		why = "ELAC+SEC" if elac else "HYD " + "+".join(hyd)
	if law == ALTERNATE and gear_pos > 0.5:
		law = DIRECT
		why += " + GEAR DOWN"
	var forced: int = int(Props.get_v("fcs/law_force", -1))
	if forced > law:
		law = forced
		why = "FORCED"
	return [law, why]
