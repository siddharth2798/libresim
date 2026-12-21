# A320-200 (ceo): weights, dimensions, centre of gravity, fuel, tyres

Scope: Airbus A320-200 "ceo", CFM56-5B engines (the sim's A320 is a CFM56-5B4 aircraft at MTOW 73,500 kg).
Every number carries its source key; the keys are listed at the end. "not found" = no primary source found; nothing here is guessed.
Grades: P = primary (Airbus, EASA, FAA, accident report), A = Airbus document from a third-party host, S = secondary.

## Weight variants (A320-200), kg  [AC 2-1-1] P

| WV | MRW | MTOW | MLW | MZFW |
|---|---|---|---|---|
| 000 | 73,900 | 73,500 | 64,500 | 60,500 |
| 001 | 68,400 | 68,000 | 64,500 | 60,500 |
| 002 | 70,400 | 70,000 | 64,500 | 60,500 |
| 003 | 75,900 | 75,500 | 64,500 | 60,500 |
| 004 | 71,900 | 71,500 | 64,500 | 60,500 |
| 005 | 67,400 | 67,000 | 64,500 | 60,500 |
| 006 | 66,400 | 66,000 | 64,500 | 60,500 |
| 007 | 77,400 | 77,000 | 64,500 | 60,500 |
| 008 | 73,900 | 73,500 | 64,500 | 61,000 |
| 009 | 75,900 | 75,500 | 64,500 | 61,000 |
| 010 | 77,400 | 77,000 | 64,500 | 61,000 |
| 011 | 75,900 | 75,500 | 66,000 | 62,500 |
| 012 | 77,400 | 77,000 | 66,000 | 62,500 |
| 013 | 71,900 | 71,500 | 71,500 | 61,000 |
| 014 | 73,900 | 73,500 | 64,500 | 61,500 |
| 015 | 78,400 | 78,000 | 64,500 | 61,000 |
| 016 | 73,900 | 73,500 | 66,000 | 62,500 |
| 017 | 78,400 | 78,000 | 66,000 | 62,500 |
| 018 | 71,900 | 71,500 | 66,000 | 62,500 |
| 019 | 70,400 | 70,000 | 64,500 | 61,000 |

- MTOW 73,500 kg occurs in WV000, WV008, WV014 and WV016, whose MLW is 64,500 or 66,000 kg and MZFW 60,500 to 62,500 kg [AC 2-1-1] P.
- Highest certified values, A320-214/-232/-233: MTOW 78,000, MLW 66,000, MZFW 62,500 kg; minimum weight 37,230 kg [TCDS III.13 p.47] P.
- A320neo example: WV054 79,400 / 79,000 / 66,300 / 62,800 kg [AC 2-1-1] P (not the sim's type).
- Operating empty weight: the AC ground-clearance case uses OEW 41,244 kg at CG 26.5 % MAC [AC 2-3-0] P. This is an example
  configuration, not a "typical OEW" statement. A typical OEW figure for a CFM A320-200: not found in a primary source.
- Seating: 180 passengers single class (AC example layout) [AC 2-1-1] P.

## Centre of gravity  [TCDS III.15-16] P

- MAC (reference chord) 4.1935 m; datum 2.540 m forward of the fuselage nose.
- AC ground-clearance cases use forward CG 17 % and aft CG 40 % MAC at MRW (WV000) [AC 2-3-0] P. These are the AC's
  chosen cases, not a certified envelope.
- Certified CG envelope (forward / aft limits against weight): not found (it is in the AFM / WBM, which are not public).

## Dimensions  [AC 2-2-0] P

- Overall length 37.57 m.
- Wing span 34.10 m with wing-tip fences; 35.80 m with sharklets.
- Wheelbase 12.64 m (nose gear to main gear).
- Main wheel track 7.59 m (gear centrelines); 8.95 m over the outer tyre edges.
- Horizontal tailplane span 12.45 m.
- Engine centreline 5.75 m from the fuselage centreline.
- Nose to nose gear 5.07 m; nose to CFM engine (inlet) 11.19 m (IAE 11.12 m).
- Fin height above the fuselage 5.87 m.
- Wing reference area: not given in the AC; 122.6 m² is the common figure [S, not verified].
- Ground clearances (MRW WV000 at 17 % / 40 % CG, and OEW 41,244 kg) [AC 2-3-0] P:
  - Forward passenger door (door 1) sill: 3.381 to 3.482 m (3.482 at OEW).
  - Forward cargo door sill: 1.81 to 1.91 m.
  - Top of the vertical tail: 11.80 to 12.08 m.
  - CFM nacelle lowest point: 0.568 to 0.672 m.
  - Wing-tip fence top: 4.70 to 4.86 m.

## Volumes and fuel

- Pressurised volume 330 m³; cabin 139 m³; cockpit 9 m³ [AC 2-1-1] P.
- Cargo: forward hold 13.28 m³, aft 18.26 m³, bulk 5.88 m³ [AC 2-1-1] P.
- Usable fuel, AC (density 0.785 kg/l) [AC 2-1-1] P:
  - Wing tanks: 15,959 l (CFM) / 15,609 l (IAE).
  - Centre tank: 8,250 l.
  - Total (CFM): 24,209 l, which is 19,004 kg at 0.785 kg/l.
- Usable fuel, TCDS (density 0.8 kg/l), A320-211/-212/-214/-215/-216/-231/-232/-233 [TCDS §9 p.42] P:
  - Without Mod 160001: wing 15,609 l (12,487 kg); centre 8,250 l (6,600 kg); total 23,859 l (19,087 kg).
  - With Mod 37331: wing 15,959 l (12,767 kg); total 24,209 l (19,367 kg).
  - Unusable 82.1 l. Each optional ACT 2,992 l.
- The two documents use different densities (0.785 against 0.8 kg/l); report both when converting litres to kilograms.
- Per-tank split (outer / inner) for the ceo: not found in a primary source. For the A320-251N (neo, not the sim's type):
  inner 5,396 kg each, outer 678 kg each, centre 6,474 kg usable [SIA TF-PPA §1] P.
- Refuelling: max 3.45 bar (50 psi), about 1,250 l/min, ISO 45 2.5 in couplings, right wing (left optional) [AC 5-4-6] P.
- Fuels: JET B and JP-4 not allowed with jet pumps (Mod 154327) [TCDS §8] P.

## Tyres  [AC 7-2-0] P

- Nose: 30x8.8R15, 12.3 bar (178 psi) at 73,900 kg (11.4 bar at 68,400 kg).
- Main, at WV000, by tyre option:
  - 46x17R20: 13.8 bar (200 psi)
  - 49x17-20: 11.4 bar (165 psi)
  - 1270x455R22: 11.8 bar (171 psi)
  - 49x19-20: 10.3 bar (149 psi)
- About 94 % of the weight is on the main gear (AC load table) [AC 7-2-0] P.
- Tyre limit speed 195.5 kt ground speed (225 mph) [TCDS III.10 p.45] P.

## Ground manoeuvring  [AC 4-2-0, 4-3-0] P

- Maximum nose-wheel steering angle 75°; effective steering angle 70.2°.
- Turning radii at 75° steering: nose gear 13.6 m; wing tip 22.0 m (fence) / 22.9 m (sharklet); nose 18.3 m; tailplane tip 21.8 m.
- Minimum pavement width for a 180° turn: per the AC 4-3-0 table (example values 11.7 m / 24.3 m depending on the case).
- Towbar shear pins: traction 9,425 daN, torsion 826 m.daN [AC 5-8-0] P.
- Steering beyond 75° while towing (±95°, or 85° in another copy): S only.

## Landing gear (description)  [AC 2-9-0] P

- Tricycle gear: main gear retracts sideways (inboard), nose gear forwards. Gravity (free-fall) extension.
- Carbon multidisc brakes on the four main wheels. Braking modes: normal with anti-skid, alternate with and without
  anti-skid, parking brake. Steering by two hand wheels (tillers).

## Sources

- [AC] Airbus, "A320 Aircraft Characteristics – Airport and Maintenance Planning", Revision 42, May 01/23.
  https://www.airbus.com/sites/default/files/2023-05/Airbus-techdata-AC-A320_0523.pdf
- [TCDS] EASA Type-Certificate Data Sheet EASA.A.064 (A318/A319/A320/A321), Issue 63, 24 Nov 2026.
  https://www.easa.europa.eu/en/downloads/16507/en
- [SIA TF-PPA] Icelandic Transportation Safety Board report 22-042F006, A320-251N TF-PPA, 13 June 2022.
  https://www.rnsa.is/media/5315/tf-ppa-final-report.pdf
