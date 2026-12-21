# Airspace and air traffic services (Annex 11, Doc 4444, India)

Syllabus: DGCA-SYL App C §1.7 (ATS: classes, FIR/CTA/CTR, services, separation, clearances, comm failure, approach and aerodrome control, radar), §1.8 (AIS).

## Airspace structure (A11 Ch 2, K; AIP-ENR1.4, R)

- **FIR**: airspace with flight information and alerting service.
  - India has the **Chennai, Delhi, Guwahati, Kolkata and Mumbai FIRs** (AIP-ENR1.6 §13; AIP-ENR1.7 §1.1).
  - The sim regions lie in Mumbai FIR (Mumbai, Pune, Goa) and Chennai FIR (Karnataka, Kerala). Leh is in Delhi FIR.
  - Assignment to FIRs is K from ENR 2.1; not re-read.
- **CTA / TMA**: controlled airspace above a set lower limit. A TMA sits at the meeting of ATS routes near major aerodromes.
- **CTR (control zone)**: controlled airspace from the surface to a set upper limit. Examples:
  - VOCI CTR is a 15 NM circle around the ARP (AIP-AD2 VOCI).
  - VOBL CTR is bounded by a 30 NM arc (AIP-AD2 VOBL).
- **ATZ**: aerodrome traffic zone around an aerodrome.
- **Restricted, prohibited and danger areas**: VA/VO/VI-P, R, D. Details in ENR 5.1 (K).
- **ADIZ**: air defence identification zones; entry needs an ADC number (ENR 5.2, K; see sar_interception_signals.md).

## Classes in India (AIP-ENR1.4, R)

| Class | Flights | Separation | Service | Speed limit | Radio | Clearance |
|---|---|---|---|---|---|---|
| A* | IFR only | all | ATC | — | continuous | yes |
| B* | IFR, VFR | all | ATC | — | continuous | yes |
| C | IFR | IFR–IFR, IFR–VFR | ATC | — | continuous | yes |
| C | VFR | VFR from IFR | ATC for separation from IFR; VFR/VFR traffic info (and avoidance advice on request) | 250 kt IAS below 10,000 ft AMSL | continuous | yes |
| D | IFR | IFR–IFR | ATC; traffic info on VFR | 250 kt below 10,000 ft | continuous | yes |
| D | VFR | none | IFR/VFR and VFR/VFR traffic info | 250 kt below 10,000 ft | continuous | yes |
| E | IFR | IFR–IFR | ATC; traffic info as far as practical | 250 kt below 10,000 ft | continuous | yes |
| E | VFR | none | traffic info as far as practical | 250 kt below 10,000 ft | no | no |
| F | IFR | IFR–IFR as far as practical | advisory and FIS | 250 kt below 10,000 ft | continuous | no |
| F | VFR | none | FIS | 250 kt below 10,000 ft | no | no |
| G | IFR | none | FIS | 250 kt below 10,000 ft | continuous | no |
| G | VFR | none | FIS | 250 kt below 10,000 ft | no | no |

Notes:
- \* Classes A and B: "implementation under consideration".
- Where the TA is below 10,000 ft, FL100 replaces 10,000 ft.
- India's use of the classes:
  - Class C and D: designated controlled airspace.
  - Class E: ATS route segments outside controlled airspace; never a CTR.
  - Class F: designated route segments outside controlled airspace.
  - Class G: everything else.
- Class C procedures:
  - VFR needs a pre-departure clearance.
  - SID/STAR speed limits apply.
  - The **VFR pilot keeps terrain clearance responsibility**.
  - If unable to follow a clearance, get an alternative (AIP-ENR1.4 §1.3).
- Where airspace classes adjoin vertically, a flight at the common level follows the **less** restrictive class (AIP-ENR1.4 §1.4 note).

## Air traffic services (A11 Ch 2; K)

- **ATC service**:
  - area control (ACC);
  - approach control (APP);
  - aerodrome control (TWR, with ground and delivery).
- **FIS**: flight information service. In India, all VFR flights, and IFR flights outside controlled airspace, keep watch on the FIS frequency and report position (AIP-ENR1.1, R).
- **Alerting service**: see SAR phases in sar_interception_signals.md.
- **Advisory service**: Class F.
- **Entering a CTR or ATZ**: request a clearance and keep continuous watch. In Class C/D, VHF two-way radio and a radio compass are required (AIP-ENR1.1, R).
- **Language**: only direct controller-pilot communication in controlled airspace; no interpreter (AIP-ENR1.1, R).

## Doc 4444 points used most

- **Clearances**: contents are aircraft identification, clearance limit, route, levels, and any other instructions.
  - Read back safety-related parts: clearances, levels, headings, speeds, runway, SSR code, altimeter setting (D4444 4.5.7.5, K).
  - QNH is part of the taxi clearance (D4444 4.10.4.5, R; AIP-ENR1.7 §2.2.1, R).
- **Altimeter setting and TL**: see altimetry_ta_tl.md (D4444 4.10, R).
- **Surface wind** given to pilots by ATS units is in **degrees magnetic**. The met office's reports (METAR) use degrees true (D4444 11.4.3.2.3 Note, R; AIP-GEN2.1 item 6, R).
- **Wake turbulence categories** (D4444 4.9, K):
  - L ≤ 7000 kg;
  - M 7000–136,000 kg;
  - H ≥ 136,000 kg;
  - J = A380.
  - India: aircraft of 136,000 kg MTOW or more say "HEAVY" on first contact with TWR, APP and ACC (AIP-ENR1.1, R).
  - RECAT is in later amendments (K).
- **Vertical separation**:
  - 1000 ft up to FL290;
  - 1000 ft FL290–FL410 in RVSM airspace (India RVSM, K);
  - 2000 ft above FL410 (D4444 5.3, K).
- **Radio communication failure** (AIP-ENR1.1 RCF, R; D4444 15.3, K):
  - Squawk 7600 and keep listening.
  - In **VMC**: continue in VMC, land at the nearest suitable aerodrome, report arrival.
  - In **IMC** under ATS surveillance: keep the last assigned speed and level, or the minimum flight altitude if higher, for **7 min**. The clock starts at whichever is later:
    - reaching that level;
    - setting 7600;
    - missing a compulsory report.
  - Then follow the flight plan.
  - Where procedural separation applies, the wait is **20 min** after failing to report at a compulsory reporting point.
  - Rejoin the flight-plan route by the next significant point.
- **Approach control**:
  - expected approach time (EAT);
  - holding;
  - visual approach (pilot has the aerodrome or preceding traffic in sight).
- **Aerodrome control**:
  - **Runway in use**: chosen for the best headwind component. A tailwind up to 5 kt may be accepted for operational reasons (D4444 7.2, K).
  - Order of priority.
  - Circuit positions and reports (D4444 12.3.4.14–15, R):
    - "DOWNWIND", "BASE", "FINAL", "LONG FINAL".
    - **"LONG FINAL" is reported when turning onto final more than 4 NM (7 km) from touchdown, or at 8 NM (15 km) on a straight-in approach. "FINAL" is reported at 4 NM (7 km).**
- **Speed control**: 250 kt below FL100 in C–G (AIP-ENR1.4). ATC cancels restrictions with "NO SPEED RESTRICTIONS" (AIP-ENR1.1, R).

## ATIS (A11 4.3.6–4.3.7, K; D4444 4.10.4.3, R)

Contents:
- aerodrome name, designator (letter), and observation time;
- approach type, runway(s) in use;
- significant runway surface conditions;
- holding delay;
- **transition level**;
- other operational information;
- surface wind (**magnetic**), visibility or RVR, present weather, cloud, temperature, dew point, **QNH**;
- significant recent weather, windshear, trend;
- "acknowledge information X on first contact".

## AIS (A15, K)

**AIP India**:
- Part GEN: general.
- Part ENR: en route.
- Part AD: aerodromes.

Other products:
- AIRAC 28-day cycle.
- NOTAM.
- AIC.
- Pre-flight information bulletins (PIB).

The sim's eAIP fetcher (tools/aai_eaip.py) uses AIRAC dates every 28 days from 23-01-2025.

## In the sim

Details in FINDINGS.md.
- **ATC model**: a VFR state machine (docs/ATC.md). Class-based services, TA/TL, SID/STAR, speed instructions, wake separation and sequencing are not modelled (docs/ATC.md says so).
- **Tower and ATIS wind**: the true weather wind (atc_slots.gd:18 via atc_world.gd:50). It should be magnetic (F-06).
- **ATIS**:
  - temperature is the sea-level setting, not the aerodrome's (F-07);
  - cloud base is AMSL, not height above the aerodrome (F-08);
  - no observation time and no TL (F-11).
- **"Report final"** is asked at 5.5 NM (atc_monitor.gd:248). "Final" is 4 NM in D4444 (F-10).
