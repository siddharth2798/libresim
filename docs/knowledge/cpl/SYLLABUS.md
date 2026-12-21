# DGCA CPL syllabus → knowledge-base files

**Checklist**: DGCA CAR Section 7, Series B, Part IV, Issue III, 16 June 2011, "Syllabus for Examination for Issue of Commercial Pilot's Licence and Instrument Rating (Aeroplanes)". Read in full; tag DGCA-SYL in SOURCES.md.

The headings and numbers below are the CAR's own.

**Status**:
- **Covered**: the file covers the item, with sources.
- **Partly**: the main points are covered and some sub-items are missing (named).
- **Elsewhere**: covered by another agent's folder.

## Paper structure (DGCA-SYL §2.1)

| § | Paper | File(s) |
|---|---|---|
| 2.1.1 | Air Navigation (App A) | see App A below |
| 2.1.2 | Aviation Meteorology (App B) | see App B |
| 2.1.3 | Air Regulation (App C) | see App C |
| 2.1.4 | Aircraft & Engines (App D) | see App D |
| 2.1.5 | Technical specific (type) paper | Elsewhere: docs/knowledge/aircraft/ (C172, C208, A320) |
| 2.1.6 | Technical performance paper (MTOW > 5700 kg) | Partly: flight_planning_performance.md (principles); type data in docs/knowledge/aircraft/ |
| 2.1.7 | Radio Telephony: procedures, phraseology, communication failure, signals | radiotelephony.md, sar_interception_signals.md (light and ground signals) |

## Appendix A: Air Navigation

| Item | Topic | File | Status |
|---|---|---|---|
| 1 a | Basics: solar system, earth, great/small circle, rhumb line, convergency, conversion angle, lat/long, time (LMT, UTC, standard, date line), directions, distance units | nav_general_charts.md | Covered |
| 1 b | Magnetism and compasses: H and Z components, dip, variation, aircraft magnetism (hard and soft iron), deviation, turning and acceleration errors, remote-reading compasses, compass swing | magnetism_compasses.md | Covered |
| 1 c | Charts: Mercator, Lambert, polar stereographic, TM, oblique Mercator; plotting, scale, relief | nav_general_charts.md | Covered |
| 1 d | Dead reckoning: triangle of velocities, computer, DR position, lost procedure, Mach, max range, radius of action, PSR, PET | dead_reckoning.md | Covered |
| 1 e | In-flight navigation: climb and descent navigation, revisions, flight log | dead_reckoning.md, flight_planning_performance.md | Covered |
| 2 | Mass and balance | flight_planning_performance.md; type data in docs/knowledge/aircraft/ | Covered (principles) |
| 3 a | Single-engine performance: take-off and landing factors, climb, cruise, endurance, range | flight_planning_performance.md, technical_principles_of_flight.md | Covered |
| 3 b | Multi-engine performance: terms, payload/range, ceilings | flight_planning_performance.md | Partly: no graph-reading worked examples |
| 4 a | Cross-country flight plans: navigation plan, fuel plan, monitoring, re-planning | flight_planning_performance.md | Covered; the India GA fuel reserve is "not verified" |
| 4 b | ICAO ATC flight plan: types, completion, filing, adherence | flight_planning_performance.md (AIP-ENR1.10, R) | Covered |
| 4 c | Practical planning: charts, nav and fuel plans, radio planning | flight_planning_performance.md | Partly: no worked example |
| 5 a | Radio aids: D/F, ADF/NDB, VOR, DME, ILS, MLS | radio_navigation.md | Covered |
| 5 b | Basic radar principles: primary, SSR, Mode S, weather radar | gnss_pbn_surveillance.md | Covered |
| 5 c | Self-contained and external-referenced systems: INS/IRS, GNSS, RNAV/PBN | gnss_pbn_surveillance.md | Covered |
| 6.1 | Flight instruments: pitot-static, ASI, altimeter, VSI, gyros, compass, radio altimeter, EFIS | instruments.md, altimetry_ta_tl.md, magnetism_compasses.md | Covered |
| 6.2 | Power plant and system monitoring instruments | instruments.md, technical_systems_engines.md | Covered |
| (A §6) | Radio propagation | radio_navigation.md | Covered |

## Appendix B: Aviation Meteorology

| Item | Topic | File | Status |
|---|---|---|---|
| 1.1 | The atmosphere: composition, layers, ISA, pressure, temperature, density | met_atmosphere_wind.md | Covered |
| 1.2 | Wind: geostrophic, gradient, surface, local winds, jet streams, mountain waves | met_atmosphere_wind.md | Covered |
| 1.3 | Thermodynamics: humidity, lapse rates, stability | met_atmosphere_wind.md | Covered |
| 1.4 | Clouds and fog | met_clouds_hazards.md | Covered |
| 1.5 | Precipitation | met_clouds_hazards.md | Covered |
| 1.6 | Air masses and fronts | met_clouds_hazards.md | Covered |
| 1.7 | Pressure systems, tropical revolving storms | met_clouds_hazards.md, met_india_climatology.md | Covered |
| 1.8 | Climatology: monsoons, Western Disturbances, Nor'westers, seasons | met_india_climatology.md | Covered. The IMD dates are K, not re-read. |
| 1.9 | Flight hazards: icing, turbulence, windshear, thunderstorms, mountain hazards, visibility | met_clouds_hazards.md | Covered |
| 1.10 | Met information: observations, RVR, charts, METAR, TAF, SIGMET, VOLMET, ATIS, briefing | met_reports_decoding.md | Covered. The VOLMET India list (GEN 3.5) was not read. |

## Appendix C: Air Regulation, Human Performance, Operational Procedures

| Item | Topic | File | Status |
|---|---|---|---|
| 1.1 | International agreements and organisations (Chicago, freedoms, Warsaw/Montreal, Tokyo/Hague/Montreal, ICAO, IATA) | air_law_international.md | Covered |
| 1.2 | Annex 8 airworthiness | air_law_international.md | Covered (summary) |
| 1.3 | Annex 7 nationality and registration marks | air_law_international.md | Covered |
| 1.4 | Annex 1 personnel licensing | air_law_international.md, air_law_national.md | Partly: Indian CPL hours "not verified" |
| 1.5 | Rules of the air (Annex 2) | rules_of_the_air.md, sar_interception_signals.md | Covered |
| 1.6 a–e | Doc 8168: departures, approaches, circling, holding | instrument_procedures.md | Covered (K) |
| 1.6 f | Altimeter setting (with Doc 7030) | altimetry_ta_tl.md | Covered (AIP-ENR1.7, R) |
| 1.6 g | SSR, ACAS procedures, phraseology | gnss_pbn_surveillance.md | Covered (AIP-ENR1.6, R) |
| 1.7 | Air traffic services (Annex 11, Doc 4444): airspace, ATC services, separation, flight plans, clearances, ATIS, FIS, alerting | airspace_ats_india.md, rules_of_the_air.md | Covered |
| 1.8 | AIS (Annex 15, AIP India) | airspace_ats_india.md | Covered |
| 1.9 | Aerodromes (Annex 14) | Elsewhere: docs/knowledge/airports/ | Elsewhere |
| 1.10 | Facilitation (Annex 9) | air_law_international.md | Covered (summary) |
| 1.11 | Search and rescue (Annex 12) | sar_interception_signals.md | Covered |
| 1.12 | Security (Annex 17) | air_law_international.md, operational_procedures.md | Covered (summary) |
| 1.13 | Accident investigation (Annex 13) | air_law_international.md | Covered |
| 1.14 | CARs Sections 2, 7, 8 | air_law_national.md | Partly: CAR texts not read (K) |
| 1.15 | National law and differences from ICAO | air_law_national.md | Partly: the differences list (GEN 1.7) was not read |
| 2.1 | Human factors basic concepts | human_performance.md | Covered |
| 2.2 | Aviation physiology and health | human_performance.md | Covered. Indian oxygen and alcohol rules are K. |
| 2.3 | Aviation psychology: error, decision-making, stress, fatigue, CRM, automation | human_performance.md | Covered |
| 3.1 a | Annex 6 Parts I–III | operational_procedures.md | Covered (summary) |
| 3.1 b | CAR-OPS requirements: AOC, operational procedures, all-weather operations, equipment | operational_procedures.md | Partly: CAR Section 8 not read |
| 3.1 c | Special procedures and hazards: MEL, de-icing, bird strike, noise, fire and smoke, decompression, windshear, wake, security, emergency landing, ditching, fuel jettison, dangerous goods, contaminated runways | operational_procedures.md | Covered |
| 3.2 | VFR communications: definitions, Q-codes, message categories, transmission of letters, numbers and time, call signs, readability, read-back, weather terms, RCF, distress and urgency, VHF propagation | radiotelephony.md | Covered |
| 3.3 | IFR communications: as 3.2 plus level reports, PAN medical, Morse code | radiotelephony.md | Covered |

## Appendix D: Aircraft and Engines (Technical General)

| Item | Topic | File | Status |
|---|---|---|---|
| 1.1 | Airframe and systems: structure, gear, brakes, controls, hydraulics, pneumatics, pressurisation, ice protection, fuel | technical_systems_engines.md | Covered |
| 1.2 | Electrics: DC and AC, generators, batteries, buses, protection, logic | technical_systems_engines.md | Covered |
| 1.3 | Power plant: piston, turbine, APU, RAT, propellers | technical_systems_engines.md | Covered |
| 1.4 | Emergency equipment | technical_systems_engines.md | Covered |
| 2.1 | Subsonic aerodynamics | technical_principles_of_flight.md | Covered |
| 2.2 | Transonic aerodynamics | technical_principles_of_flight.md | Covered |
| 2.3 | Stability | technical_principles_of_flight.md | Covered |
| 2.4 | Control; limitations (two items share the number 2.4 in the CAR) | technical_principles_of_flight.md | Covered |
| 2.5 | Propellers | technical_principles_of_flight.md, technical_systems_engines.md | Covered |
| 2.6 | Flight mechanics | technical_principles_of_flight.md | Covered |

## Known gaps

All are written as "not verified" or "not found" in the files.
- Indian CPL experience requirements (hours).
- Indian oxygen, fuel-reserve, alcohol and flight-duty limits: the CAR texts were not read.
- A fixed Indian transition level: none is published; "not found".
- A VFR conspicuity SSR code in India: "not found".
- GEN 1.7 (differences from ICAO) and GEN 3.5 (VOLMET): not read.
