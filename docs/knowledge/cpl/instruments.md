# Flight instruments and displays

Syllabus: DGCA-SYL App A §6 (instrumentation: pitot-static, altimeter, ASI, VSI, gyros, DI, AI, turn and bank, turn coordinator, compass, radio altimeter, engine gauges, EFIS/EICAS/ECAM/FMS).

Sources: PHAK Ch 8, IFH Ch 5, and AFH (all K). The aircraft-specific values are in docs/knowledge/aircraft/.

## Pitot-static system

- **Pitot**: total pressure. **Static**: ambient pressure.
- **Pitot heat** prevents icing.
- **Alternate static**: in an unpressurised cabin the source is cabin air, which is lower pressure. The altimeter and ASI read **high**, and the VSI shows a momentary climb (PHAK, K).

**Blockages** (PHAK/IFH, K):

| Blocked | ASI | Altimeter | VSI |
|---|---|---|---|
| Pitot (ram and drain), static open | acts as an altimeter: over-reads in climb, under-reads in descent | normal | normal |
| Pitot ram only, drain open | falls to zero | normal | normal |
| Static | under-reads in climb, over-reads in descent | frozen | zero |

## Altimeter

- Aneroid capsules; Kollsman subscale.
- **Errors**: see altimetry_ta_tl.md (instrument, position, pressure, temperature, lag).
- **Tolerance on ground check**: within ±75 ft of field elevation with QNH set (US practice, IFH, K). The Indian tolerance was not found.
- Encoding altimeter: Mode C is always referenced to 1013.25 hPa.

## Airspeed indicator

**Markings** (PHAK, K):

| Marking | Meaning |
|---|---|
| White arc | VS0 to VFE (flap operating range) |
| Green arc | VS1 to VNO (normal) |
| Yellow arc | VNO to VNE (caution: smooth air only) |
| Red line | VNE |
| Blue line | VYSE (twins) |
| Red radial | VMCA (twins) |

- **VA** is not marked; it falls with weight.
- **Jet**: barber pole VMO / MMO.
- Speeds: IAS → CAS → EAS → TAS (dead_reckoning.md).

## VSI / IVSI

- A metered leak gives a rate of pressure change, with a lag of about 6–9 s (IFH, K).
- The IVSI adds accelerometer dashpots to remove the lag.
- Reverses briefly in steep turns or when pitch changes abruptly.

## Gyroscopic instruments

- **Principles**:
  - **Rigidity** in space.
  - **Precession**: a force acts 90° later in the direction of rotation.
  - **Drift**: apparent drift from earth rotation is 15°/h × sin(lat); real drift is mechanical.
  - Ring-laser gyros (RLG) and fibre-optic gyros: no moving parts; used in IRS / AHRS.
- **Attitude indicator**:
  - Vacuum or electric.
  - The erection mechanism limits the errors to small turn and acceleration errors.
  - Tumble limits on older types.
- **Heading indicator (DI)**: re-align with the compass every 15 min (magnetism_compasses.md).
- **Turn and slip / turn coordinator**:
  - Rate gyro. The turn coordinator is canted about 30° so it also senses roll rate.
  - **Rate-one (standard rate) turn** = 3°/s (2 min for 360°).
  - Bank angle for rate one ≈ TAS/10 + 7 (TAS in kt; IFH, K).
  - The inclinometer ball shows slip (ball toward the inside of the turn) or skid (ball toward the outside). "Step on the ball."
- **Radio (radar) altimeter**: height above the surface from 4.2–4.4 GHz FM-CW. Typically 0–2500 ft. Used for DH in CAT II/III.

## Magnetic compass

See magnetism_compasses.md.

## Engine instruments (DGCA-SYL App A §6)

| Group | Instruments |
|---|---|
| Piston | Tachometer (RPM); manifold pressure (constant-speed props); oil temperature and pressure; CHT; EGT (mixture leaning); fuel flow; fuel quantity; ammeter / loadmeter; suction gauge |
| Turbine | N1, N2 / Ng, Np; torque (turboprop); ITT / EGT / TGT; fuel flow; oil; vibration |

Temperature probes measure total air temperature: TAT = SAT + ram rise, with a recovery factor.

## Glass cockpit and automation

| System | What it is |
|---|---|
| EFIS | PFD (attitude, speed, altitude, VS, heading, FMA) and ND/MFD |
| EICAS (Boeing) / ECAM (Airbus) | engine indication, crew alerting with warning / caution / advisory levels |
| AHRS / ADC (ADAHRS) | attitude and heading sensors (AHRS) and air data computer (ADC) |
| IRS / ADIRS | inertial reference system; on the Airbus, combined air data and inertial reference |
| FMS | navigation database, lateral and vertical navigation, performance; MCDU interface |
| Autopilot / flight director | modes and mode awareness (human_performance.md, automation) |

## In the sim

**Checked and correct (read)**:
- game/systems/pitot_static.gd:
  - position error from the POH table;
  - alternate static −0.1 inHg (the altimeter and ASI read higher; correct direction);
  - pitot block freezes total pressure, making the ASI an altimeter;
  - static block freezes static;
  - OAT ram rise with recovery factor 0.8.
- game/instruments/air_data_instruments.gd:
  - compressible CAS;
  - altimeter with Kollsman (default 29.92) and 0.3 s lag;
  - VSI with a 2 s time constant, clamped ±2000 fpm (the C172 VSI scale).
- game/instruments/gyro_instruments.gd:
  - AI erection 3°/min with specific-force reference, so it shows turn and acceleration errors;
  - DI drift about 4° per 15 min with wander on low vacuum;
  - turn coordinator canted 30°.
- game/instruments/magnetic_compass.gd: pendulous model, giving turning and acceleration errors. Field constants: F-04.

**Not modelled**:
- compass deviation card;
- DI apparent drift by latitude (sin lat). It is lumped into a fixed random drift. Minor; the value is within the tolerance in the IFH.
