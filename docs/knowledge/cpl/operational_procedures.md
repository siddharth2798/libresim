# Operational procedures (Annex 6, CAR Section 8, special procedures)

Syllabus: DGCA-SYL App C §3 (Annex 6 Parts I–III; CAR-OPS: AOC, operational control, take-off minima, ETOPS, RVSM, LVO, VFR minima, equipment, oxygen, ELT, FTL, MNPS; special procedures).

Sources:
- A6 (K).
- DGCA CAR Section 8 (K; not read in this pass).
- D8168 Vol I (noise abatement, K).
- AIM 7-1/7-4 (K).
- AIP pages as tagged (R).

## Annex 6 structure (K)

- **Part I**: international commercial air transport, aeroplanes. Covers:
  - AOC (air operator certificate);
  - operations manual;
  - **operational control** and flight dispatch;
  - aerodrome operating minima;
  - fuel (flight_planning_performance.md);
  - performance;
  - instruments and equipment;
  - MEL;
  - crew;
  - fatigue (FTL);
  - security.
- **Part II**: international general aviation, aeroplanes. Pilot responsibility, simpler requirements.
- **Part III**: helicopters.

## Operator and flight items (A6, K; India CAR Section 8, K)

- **Aerodrome operating minima**:
  - Take-off minima: RVR or visibility, and ceiling if needed.
  - Approach minima: DA/H for precision and APV approaches; MDA/H plus visibility for non-precision approaches; circling minima.
  - Do not continue an approach below 1000 ft above the aerodrome, or into the final approach segment, if the reported RVR or visibility is below minima (the approach-ban concept, A6 4.4.1, K).
- **Low-visibility operations (LVO)**: CAT II/III; LVP at the aerodrome, including ILS critical-area protection.
- **ETOPS / EDTO**: twin-engine aircraft more than a set time from an adequate aerodrome.
- **RVSM**: FL290–FL410 with 1000 ft separation. Needs approved aircraft and crews.
  - Altimetry system error limits.
  - Two independent altimeters, an altitude alerter, and an autopilot with altitude hold (K).
  - India applies RVSM (K).
- **PBN approvals**: gnss_pbn_surveillance.md.
- **MNPS** (now NAT HLA): North Atlantic. Historical in the syllabus.
- **Equipment**: by flight type and conditions. VFR day and night, IFR, overwater, high altitude (oxygen), ELT.
  - In India, Class C/D flights need two-way VHF radio and a radio compass (AIP-ENR1.1, R).
- **Flight time and duty limits**: DGCA CAR Section 7 Series J Part III (K; values not verified).

## Special procedures and hazards (DGCA-SYL App C §3)

- **MEL / CDL**:
  - The MMEL comes from the manufacturer or regulator; the operator's MEL is no less restrictive.
  - Dispatch with inoperative items under stated (M) maintenance and (O) operational procedures.
- **Ground de-icing and anti-icing**:
  - Clean-aircraft concept: no frost, ice or snow on critical surfaces.
  - Type I fluid de-ices; Types II and IV anti-ice. **Holdover time** tables.
  - Relevant at Leh in winter.
- **Bird strike**:
  - Avoid low-level high-speed flight.
  - Report bird strikes (DGCA requires reporting, K).
  - Indian airports have bird and wildlife hazard programmes (see docs/knowledge/airports/).
- **Noise abatement** (D8168 Vol I Part I Sec 7, K):
  - NADP 1: close-in.
  - NADP 2: distant.
  - Preferential runways.
  - VILH: AD 2.21 "NIL" (AIP-AD2 VILH, R).
- **Fire and smoke**:
  - Engine fire on start: the checklist.
  - Electrical fire: master off, then isolate.
  - Cabin smoke: oxygen masks, ventilation, land as soon as possible.
- **Decompression**: oxygen masks first, then emergency descent, squawk 7700, MAYDAY.
- **Windshear and microburst**: met_clouds_hazards.md.
- **Wake turbulence**: technical_principles_of_flight.md and airspace_ats_india.md (categories, "HEAVY").
- **Security**: unlawful interference. Squawk 7500 and the related procedures (gnss_pbn_surveillance.md). Annex 17 / BCAS.
- **Emergency and precautionary landings, ditching**:
  - Choose the field, brief, fuel and electrics off before touchdown.
  - Land into wind; minimum speed with full flap.
  - Ditching: along the swell, into wind if moderate.
- **Fuel jettison**: transport aircraft. Advise ATC; above about 6000 ft AGL where possible (K).
- **Dangerous goods**: Annex 18, ICAO Technical Instructions, Aircraft (Carriage of Dangerous Goods) Rules 2003.
  - Classes 1–9.
  - The PIC receives a NOTOC (notification to the captain).
- **Contaminated runways**:
  - Runway condition reports (GRF / RCAM, from November 2021).
  - Braking action reports: good, good-to-medium, medium, medium-to-poor, poor, less than poor (GRF terms, K).
  - Aquaplaning (technical_systems_engines.md).
  - The monsoon at the west coast airports.

## Aerodrome-specific rules met in the sim regions

Read: AIP-AD2.

- **Leh (VILH)**:
  - Controlling authority is the Indian Air Force.
  - **All landings on Runway 07 and all take-offs from Runway 25** (AD 2.20 item 1).
  - **Within 25 NM, descend below 24,000 ft only in visual contact with terrain** (AD 2.20 item 2).
  - Standard departure from Runway 25:
    - turn right to point NIMU;
    - in a climbing left turn, join W39;
    - if weather prevents this, climb straight ahead to at least 12,000 ft (QNH) with visual clearance, turn left after Gompa Hill to intercept W39;
    - stay in visual contact with terrain until passing FL250, then convert to IFR (AD 2.23 item 5).
  - Afternoon gales (AD 2.23 item 9).
  - R/T range limited to 40 NM (VHF) and 25 NM (UHF); DVOR limited to 58 NM.
  - No aerial photography of IAF assets.
- **Others**: one-way or preferential procedures at other sim aerodromes were not read in this pass. AD 2.20–2.23 of each AD page should be checked; the airport agent may cover this.

## In the sim

- **ATC runway choice** is purely the best headwind (game/atc/atc_world.gd:113-120, GroundChoice.runway_score).
  - It has no per-aerodrome rules, so at Leh it will clear landings on 25 or take-offs from 07 whenever the wind favours them.
  - This contradicts VILH AD 2.20. **F-15.**
- No MEL, de-icing, bird strike, noise or emergency-procedure logic was audited for CPL here. Aircraft failures are in game/systems/failure_catalog.gd (aircraft agent's scope).
