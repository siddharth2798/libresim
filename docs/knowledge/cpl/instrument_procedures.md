# Instrument procedures (PANS-OPS, Doc 8168 Vol I)

Syllabus: DGCA-SYL App C §1.6 (R: departure, approach, circling, holding, altimeter setting and SSR/ACAS procedures; "except tables").

Sources:
- D8168 Vol I (6th ed.), K. Not re-read in this pass; figures are the long-standing PANS-OPS values.
- Doc 8168 Vol II (design) is not in the syllabus.
- Altimeter setting: altimetry_ta_tl.md. SSR and ACAS: gnss_pbn_surveillance.md.

## Aircraft categories (D8168 Vol I, K)

Category by **Vat**: 1.3 × VS0, or 1.23 × VSR0, at maximum certificated landing mass.

| Category | Vat (kt) | Sim aircraft |
|---|---|---|
| A | < 91 | C172S (Vat ≈ 1.3 × 48 KCAS = 62 kt; VS0 from the POH stall table at 2550 lb, K; derived) |
| B | 91–120 | — |
| C | 121–140 | A320 (commonly published as Cat C, K; check against Vat in docs/knowledge/aircraft/) |
| D | 141–165 | — |
| E | 166–210 | — |

The C208 Vat is not derived here; see docs/knowledge/aircraft/.

## Departures (K)

- **Instrument departure** design assumes:
  - the aircraft crosses the departure end of the runway (DER) at 16 ft (5 m) or more;
  - climbs on the runway heading to 394 ft (120 m) above the DER before turning, unless the procedure says otherwise;
  - a **procedure design gradient (PDG)** of 3.3 %.
- **Obstacle identification surface**: 2.5 %.
  - The 0.8 % difference is the minimum obstacle clearance margin: MOC is 0.8 % of the distance flown from the DER.
- **Published**: SIDs, omnidirectional departures, and any higher gradient with the altitude to which it applies.
- **Pilot responsibility**: meet the published gradient with one engine inoperative if multi-engine, per the operating rules.

## Arrival and approach segments (K)

| Segment | Purpose | MOC |
|---|---|---|
| Arrival (STAR) | Route to the IAF | 300 m (984 ft), as for en-route |
| Initial | IAF to IF: lose height and align | 300 m (984 ft) |
| Intermediate | IF to FAF: configure, stabilise speed | 150 m (492 ft) |
| Final, non-precision with FAF | FAF to MAPt | 75 m (246 ft) |
| Final, precision (ILS) | Obstacle assessment surfaces (no fixed MOC) | DA/H from OCA/H |
| Missed approach | Initial, intermediate (30 m MOC), final (50 m MOC) | Climb gradient 2.5 % nominal |

- **Optimum final descent gradient**: 5.2 % (3.0°). The maximum for non-precision is 6.5 % (K).
- **Fix tolerance**: intersection-fix accuracy depends on the VOR (±4.5°), NDB (±6.2°) and DME (0.25 NM + 1.25 % of distance) tolerances (K).
- **Minima**:
  - Precision and APV approaches: DA/H.
  - Non-precision approaches: MDA/H.
  - Never below the OCA/H.
- **Stabilised approach**: the continuous-descent final approach (CDFA) technique is recommended for non-precision approaches (K).

## Visual manoeuvring (circling) (K)

- **Used when** the runway is not aligned within 30° of the final approach track, or the descent gradient is too high for a straight-in approach.
- **Circling area**: radii drawn from each threshold, by category (table not required by the syllabus).
- **MOC in the circling area**:

  | Category | MOC |
  |---|---|
  | A, B | 90 m (295 ft) |
  | C, D | 120 m (394 ft) |
  | E | 150 m (492 ft) |

- **Requirements**:
  - Keep the runway environment in sight.
  - Do not descend below the circling MDA/H until the final descent to land.
- **Missed approach whilst circling**: make an initial climbing turn toward the landing runway, overhead the aerodrome, then fly the published missed approach.

## Holding (K)

- **Standard pattern**:
  - right turns;
  - outbound leg 1 min at or below 14,000 ft, 1.5 min above.
- **Entry sectors**, relative to the inbound track; the boundary is 70° from the inbound track on the holding side:

  | Sector | Entry |
  |---|---|
  | 1 | Parallel: outbound on the non-holding side, then turn back to the fix |
  | 2 | Offset (teardrop): 30° to the inbound track on the holding side |
  | 3 | Direct |

  - A ±5° flexibility applies at the sector boundaries.
- **Maximum holding speeds** (ICAO; India publishes per procedure):

  | Level | Normal | Turbulence |
  |---|---|---|
  | Up to FL140 | 230 kt | 280 kt (Cat A/B: 170 kt) |
  | FL140–FL200 | 240 kt | 280 kt or M0.8, whichever is less |
  | FL200–FL340 | 265 kt | M0.8 |
  | Above FL340 | M0.83 | M0.83 |

- **Bank**: 25° or rate one (3°/s), whichever needs less bank.
- **Wind**: correct outbound heading and timing for wind. Use triple the inbound drift outbound (rule of thumb, K).
- **Obstacle clearance**: 300 m (984 ft) above obstacles in the holding area and buffer.

## ACAS and SSR procedures (App C §1.6 g)

Covered in gnss_pbn_surveillance.md:
- follow an RA even against an ATC instruction;
- report "TCAS RA";
- squawk procedures (AIP-ENR1.6).

## In the sim

- Procedures come from tools/31_procedures.py (SID/STAR/approach from the AIP).
- Holding, circling and approach-category logic were **not audited**: the generated data is in data/, which may not be read into context.
- The ATC "climb straight ahead {alt} feet" go-around uses a fixed 3000 ft (F-02), not the published missed approach.
