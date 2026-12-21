# Flight planning, fuel, mass and balance, performance

Syllabus: DGCA-SYL App A §2 (mass and balance), §3 (performance), §4 (flight planning and monitoring); App C §1.7 (ICAO flight plan).

Sources:
- AIP-ENR1.10 (R).
- ICAO Doc 4444 Appendix 2 (flight plan form, K).
- WBH, PHAK Ch 10–11, AFH (K).
- A6 Part I 4.3.6 (fuel, K).
- Aircraft numbers: docs/knowledge/aircraft/.

## Mass and balance (DGCA-SYL App A §2)

**Terms** (WBH, K):
- **Basic empty mass**: airframe, engines and fixed equipment, plus unusable fuel and full oil, per type definition.
- **Dry operating mass (DOM)**: basic empty plus crew, catering and so on.
- **Zero fuel mass (ZFM)**: DOM + payload. **Maximum ZFM** protects the wing root bending.
- **Take-off mass (TOM)** = ZFM + take-off fuel. Limited by MTOM, runway, climb or obstacle performance.
- **Landing mass (LM)** = TOM − trip fuel ≤ MLM.
- **Ramp (taxi) mass** = TOM + taxi fuel.
- **Traffic load (payload)** = passengers + baggage + cargo.

**Balance**:
- arm (distance from the datum);
- moment = mass × arm;
- CG = Σ moments / Σ mass;
- CG limits fore and aft;
- %MAC = (CG − LEMAC) / MAC × 100.

**Effects**:
- **Forward CG**: more stable, higher stall speed, more elevator needed for the flare (nose-heavy landing), higher drag. Limited by elevator authority.
- **Aft CG**: less stable, lighter stick forces, harder spin recovery, possible loss of pitch control. Limited by stability.
- **Overloading**: longer take-off and landing, slower climb, higher stall speed, reduced structural margins.

**Shifting load**: Δ CG = (mass moved × distance moved) / total mass (WBH, K).

## Performance (DGCA-SYL App A §3)

**Take-off and landing distance factors** (PHAK Ch 11, K):

| Factor | Effect |
|---|---|
| Mass | heavier means longer. Distance ∝ mass² roughly for take-off |
| Density altitude | higher (hot, high, humid) means longer |
| Wind | headwind shortens; tailwind lengthens a lot. POH correction: usually 50 % of headwind and 150 % of tailwind, built into charts |
| Slope | upslope lengthens take-off and shortens landing |
| Surface | grass, wet or contaminated lengthens; braking action matters on landing |
| Flaps | per the POH |

**Climb**:
- **Vx**: best angle, for obstacles.
- **Vy**: best rate.
- Both converge at the absolute ceiling.
- **Service ceiling**: where the rate of climb is 100 fpm.
- Climb performance falls with density altitude and mass.

**Cruise, range, endurance (propeller aircraft)**:
- **Max endurance**: at minimum power, about VMP.
- **Max range**: at the max L/D speed, VMD (the tangent from the origin to the drag curve).
- Wind: add about ¼ of a headwind to the range speed (PHAK/AFH, K).
- Jets differ: max range is at about 1.32 VMD.

**Multi-engine**: VMCA, VYSE, single-engine ceiling, accelerate-stop distance, accelerate-go distance. These are in performance class A/B scheduling (A6, K).

**Obstacle clearance**: the net take-off flight path clears obstacles by margins set by the operating rules (A6 / CAR-OPS, K).

## Fuel planning (DGCA-SYL App A §4; A6 Part I 4.3.6, K)

**Components**:
- taxi fuel;
- **trip fuel**: take-off to landing, including SID/STAR and approach;
- **contingency fuel**: commercial; typically 5 % of trip or a set minimum (A6, K);
- **destination alternate fuel**: missed approach, climb, cruise, descent and approach to the alternate;
- **final reserve fuel**:
  - A6 Part I: 30 min at holding speed at 1500 ft above the alternate for turbine aircraft;
  - 45 min for piston aircraft (K);
- additional fuel, discretionary fuel.

**India's VFR and general aviation reserves**: DGCA CAR Section 8 (K). **Value not verified** in this pass.

**In flight**:
- Check fuel against the plan at each checkpoint.
- Re-plan if consumption is higher.
- Declare "MINIMUM FUEL" when any change could mean landing with less than the final reserve.
- Declare "MAYDAY FUEL" when the expected landing fuel is below the final reserve (D4444 15.5.x Note, R; A6, K).

## Navigation plan (DGCA-SYL App A §4)

- **Route**: airways (ENR 3), VFR routes, the cruising level by magnetic track (altimetry_ta_tl.md).
- **Checkpoints**: prominent features every 10–15 min.
- **Safety altitude**: highest obstacle within a set distance of track, plus margin.
  - For VFR planning, a common rule is 1000 ft above the highest obstacle within 5 NM. The India rule was not found.
  - IFR uses A2 5.1.2 (rules_of_the_air.md).
- Radio frequencies, navaids, NOTAMs, weather (met_reports_decoding.md).
- Daylight: last light 20 min after sunset for VFR in India (AIP-ENR1.2 §3).

## ICAO flight plan (D4444 App 2, K; AIP-ENR1.10, R)

**Items**:

| Item | Content |
|---|---|
| 7 | aircraft identification |
| 8 | flight rules (I, V, Y, Z) and type (S, N, G, M, X) |
| 9 | number, type, wake category |
| 10 | equipment (10a COM/NAV, 10b surveillance: E/L for Mode S ADS-B in India, AIP-ENR1.6) |
| 13 | departure aerodrome and EOBT |
| 15 | cruising speed, level, route |
| 16 | destination, total EET, alternates |
| 18 | other information (PBN/, REG/, DOF/, …) |
| 19 | endurance, persons on board, emergency equipment |

**India**:
- File at least **180 min (3 h) before EOBT**, except for operational reasons.
- File with the ATS reporting office, during flight on the air-ground frequency, or online on the AAI website.
- RPA (drones) file at least 24 h before.
- **Delay of 15 min or more**: notify revised times (DLA).
- **Changes**: CHG for type, speed, level, route.
- **Cancel and refile (CNL + new FPL)** for call sign, departure or destination changes. An earlier EOBT needs a CNL, then a new FPL 5 min later.
- **Landing elsewhere** than the filed destination: notify both the filed destination and the departure aerodrome, or a needless SAR action may start.
- **Flying clubs within the ATZ** may file by fax or phone. Where there is no ATZ, the vicinity is 5 NM / 3000 ft AGL.

(All India items: AIP-ENR1.10, R.)

## In the sim

- Flight plan and routes: game/training/route*, game/ui/menu/route_edit.gd, tools/28_airways.py, tools/31_procedures.py.
  - Courses are shown magnetic with the fixed −0.3° variation (F-04).
  - Cruising levels by the semicircular rule are not enforced or suggested; not checked further.
  - No ICAO flight plan form, fuel plan, or filing time. Not expected in a sim.
- Mass and balance and performance: covered by docs/knowledge/aircraft/.
