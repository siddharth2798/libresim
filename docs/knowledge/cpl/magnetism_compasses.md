# Magnetism and compasses

Syllabus: DGCA-SYL App A §1(a) "Directions", §1(b) "Magnetism and compasses", §6.2 (gyro / slaved compass).

## Terms (PHAK Ch 8, IFH Ch 5; K)

- **True north (TN)**: direction of the geographic pole along a meridian.
- **Magnetic north (MN)**: direction a freely suspended magnet's horizontal component points.
- **Variation (declination)**: angle between TN and MN at a place.
  - East variation means MN lies east of TN.
  - Isogonals are lines of equal variation; the agonic line has zero variation.
  - Variation changes slowly with time (secular change). The AIP gives the epoch and annual change.
- **Deviation**: angle between MN and compass north, caused by the aircraft's own magnetic fields. It differs on every heading and is recorded on the compass deviation card.
  - **Hard iron**: permanent magnetism; gives deviation that varies with heading as sin/cos of heading.
  - **Soft iron**: induced magnetism; also changes with latitude through the vertical field.
  - Compensation (compass swing) uses the corrector magnets.
- **Conversions**: True ± variation = Magnetic, and Magnetic ± deviation = Compass.
  - Memory aid: "Variation West, Magnetic Best; Variation East, Magnetic Least".
  - So with West variation, magnetic = true + W; with East variation, magnetic = true − E.
- **Grid north**: north of a chart grid. Grid convergence is the angle between grid north and true north, and depends on the projection (see nav_general_charts.md).
- **Dip (inclination)**: angle of the field below the horizontal.
  - Zero at the magnetic equator; 90° at the magnetic poles.
  - The horizontal component (directive force H = F·cos dip) sets how strongly the needle seeks north.
- **Z** is the vertical component (F·sin dip).

## Direct-reading (standby) compass errors (PHAK Ch 8; IFH Ch 5; K)

The card is pendulous and its centre of gravity sits off the pivot, so the vertical field and accelerations tilt it.

| Error | Northern hemisphere behaviour | Grows with |
|---|---|---|
| Acceleration | On E or W headings: accelerating shows an apparent turn toward **N**; decelerating shows a turn toward **S** ("ANDS": Accelerate North, Decelerate South). None on N or S headings. | dip |
| Turning | Turning through **N**: the compass lags (undershoot the rollout). Turning through **S**: it leads (overshoot / roll out early). Largest near N and S; none on E/W (UNOS: Undershoot North, Overshoot South). Rules of thumb for how far to lead or lag the rollout differ between texts: some use "≈ latitude", others "15° + half the bank". Neither was verified in this pass. | dip / latitude |
| Oscillation | card swings in turbulence | — |
| Magnetic dip | the card tilts with the vertical field | dip |
| Deviation | per the deviation card; electrical loads, avionics | aircraft |
| Variation | not an error of the instrument; apply it | place and date |

Near the magnetic equator (dip ≈ 0) the turning and acceleration errors almost vanish. In Kerala (dip about 4–8°) they are very small. At Leh (dip about 53.5°) they are large: see the table below.

Remote-indicating (slaved) compass:
- A flux valve senses the field and slaves a directional gyro.
- This removes most turning and acceleration error.
- It needs a slaving / free-gyro mode (IFH Ch 5, K).

## Gyro heading indicator (DGCA-SYL App A §6.2; IFH Ch 5; K)

- Rigidity in space gives a stable heading.
- **Apparent drift** from earth rotation is 15°/h × sin(latitude). Real drift comes from bearing friction.
- Realign it with the magnetic compass about every 15 minutes, in straight and level, unaccelerated flight.
- Typical tolerance is about 3° per 15 min. The PHAK/IFH figure is K; check it.

## Field values for the sim regions

Source: WMM 2025, BGS web service, date 2026-12-20, altitude 0.

| Place | Declination (+E) | Dip (inclination) | AIP-AD2 MAG VAR (epoch / annual change) |
|---|---|---|---|
| Mumbai VABB | −0.01° (≈0) | 28.4° | 0.75° W (2010) / 0.0333° E per year → ≈0.22° W in 2026 |
| Pune VAPO | −0.13° (0.1° W) | 27.3° | 0.59° W (2015) / 0.3333° E per year (as printed; probably a typo for 0.0333) |
| Sim origin 18.75N 73.40E | −0.08° | 27.7° | — |
| Goa VOGO | −0.62° | 20.4° | 1.50° W (2010) / 0.0333° E per year → ≈0.97° W |
| Mopa VOGA | −0.57° | 21.2° | not read |
| Bengaluru VOBL | −1.04° | 15.2° | 1.83° W (2010) / 0.033° E per year → ≈1.30° W |
| Kochi VOCI | −1.48° | 8.0° | 2.12° W (2010) / 0.0583° E per year → ≈1.19° W |
| Thiruvananthapuram VOTV | −1.74° | 3.9° | not read |
| Leh VILH | **+2.45° (E)** | **53.5°** | 2.00° E / NIL |

How the WMM and AIP values compare:
- The AIP MAG VAR is the value used to align runways and navaids (station declination). Charts and runway designators follow it.
- The WMM gives today's field.
- They differ by up to 0.5°.

## In the sim

Details in FINDINGS.md F-04 and F-05.

- Variation is one constant, **−0.3°** (0.3° W) in every region. It is used by:
  - game/instruments/magnetic_compass.gd:9
  - game/avionics/gps.gd:12, game/avionics/ils_autotune.gd:18, game/instruments/adirs.gd:9
  - game/systems/gfc700_inputs.gd:13, game/systems/autoflight_inputs.gd:14, game/ui/gauges/g1000_data.gd:11
  - the VOR default (game/avionics/nav_database.gd:28)
- The compass dip is a constant **26°** (magnetic_compass.gd:10).
- The sign convention is right: "mag = true − VAR" with VAR = −0.3 for West.
- Headings in the sim are grid headings of one Transverse Mercator projection centred at 73.40E. The 0.3° constant therefore applies to grid, not true, north.
- Real magnetic minus sim magnetic, derived as (γ − dec) − 0.3:

  | Place | Error |
  |---|---|
  | Mumbai | −0.5° |
  | Pune | 0.0° |
  | Goa | +0.4° |
  | Bengaluru | +1.7° |
  | Kochi | +1.7° |
  | Thiruvananthapuram | +2.0° |
  | Leh | −0.4° |

  - At Leh, convergence (+2.33°) almost cancels the east declination (+2.45°) by coincidence.
- The dip is 26° in Kerala (real 4–8°), where compass turning errors should be nearly absent. It is also 26° at Leh, where they should be about twice as large.
