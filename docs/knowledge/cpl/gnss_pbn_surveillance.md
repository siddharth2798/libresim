# GNSS, RNAV / PBN, radar and SSR transponder

Syllabus: DGCA-SYL App A §5(b) (SSR, transponder, modes and codes), App A §5(c) (GPS/GLONASS), App C §1.7 (RNP).

## GNSS (DGCA-SYL App A §5(c); AIM 1-1-17, K; IFH Ch 9, K)

**Constellations**:
- GPS (USA), GLONASS (Russia), Galileo (EU), BeiDou (China).
- India: **NavIC** (regional) and the **GAGAN** SBAS.
  - GAGAN supports APV-1 approaches in India.
  - GAGAN details are in AIP GEN/ENR (K; pages not read in this pass).

**Principle**:
- Pseudo-range from signal travel time.
- At least 4 satellites for a 3-D fix with clock bias.
- More for integrity:
  - RAIM fault detection: 5 satellites (or 4 + baro aiding).
  - Fault exclusion: 6 satellites.

**Errors**:
- ionospheric delay (largest);
- tropospheric delay;
- satellite clock and ephemeris;
- multipath;
- receiver noise;
- geometry, i.e. DOP (dilution of precision);
- jamming and spoofing. Notably near the borders (RFI NOTAMs, K).

**Augmentation**:
- SBAS (GAGAN, WAAS, EGNOS);
- GBAS (GLS);
- ABAS (RAIM).

## RNAV and PBN (DGCA-SYL App C §1.7; ICAO Doc 9613 PBN Manual, K)

- **RNAV**: area navigation along any desired path within navaid or self-contained coverage.
- **RNP**: RNAV with on-board performance monitoring and alerting.
- **Navigation specifications**:
  - RNAV 10, RNAV 5, RNAV 2/1, RNP 4, RNP 2, RNP 1, RNP APCH, RNP AR APCH, A-RNP.
  - The number is the 95 % lateral accuracy in NM.
- **Approach minima types**:
  - LNAV (2-D);
  - LNAV/VNAV (baro-VNAV);
  - LPV (SBAS, i.e. GAGAN in India).
- **CDI sensitivity on GPS** (US TSO-C129/C146 practice, K):
  - en route ±5 NM (C146: ±2 NM);
  - terminal ±1 NM;
  - approach ±0.3 NM, angular toward the FAF.

## Radar (DGCA-SYL App A §5(b))

**Primary radar**:
- Reflected echo; no aircraft equipment needed.
- Range = c·t/2.
- Shows weather and clutter.

**Secondary surveillance radar (SSR)**:
- The ground interrogates on 1030 MHz; the transponder replies on 1090 MHz.
- **Mode A** gives the 4096 codes (octal 0000–7777).
- **Mode C** gives pressure altitude in 100 ft steps, always referenced to 1013.25 hPa, whatever the altimeter setting.
- **Mode S** adds a 24-bit address, aircraft identification, selective interrogation, and data link (ELS / EHS).
- **ADS-B** uses 1090 MHz extended squitter.
- India flight plan field 10b: E or L for Mode S with ADS-B (AIP-ENR1.6 §13 Note).

### SSR codes and use in India (AIP-ENR1.6 §13)

| Item | India rule |
|---|---|
| Carriage | Any aircraft with a serviceable transponder operates it at all times in flight in the Chennai, Delhi, Guwahati, Kolkata and Mumbai FIRs, inside or outside SSR coverage (§13, carriage paragraph before 13.2) |
| Departure | Aircraft departing from an Indian aerodrome "shall be assigned an appropriate SSR code on departure" and keep it unless told otherwise (13.2.1 i) |
| Domestic | Operate on the last assigned code (13.2.1 iii) |
| No code assigned | Mode A **2000** before entering an Indian FIR, kept until instructed (13.7.1 i) |
| Mode S | Set aircraft identification = flight plan item 7, or registration if no flight plan (13.2.1 iv) |
| Emergency | Code **7700** (or keep the assigned code until advised) (13.3.1–13.3.2) |
| Radio failure | **7600** (13.4.1; ENR 1.1 RCF) |
| Unlawful interference | **7500**. If ATC asks to confirm, confirm or do not reply; no reply is taken as confirmation (13.5.1–13.5.2) |
| Interception | **7700** unless ATS instructs otherwise (AIP-ENR1.12 §4 iv) |
| Mode C check | Report level on first contact with a radar unit. If the readout is wrong after checking QNH and level, ATC may say "STOP SQUAWK CHARLIE WRONG INDICATION" (13.6.1–13.6.3; D4444 12.4.3.13) |
| ADS-B emergency | Indian ATC systems show a general emergency only, so tell ATC the nature on R/T (ENR 1.6) |

- **VFR conspicuity code**: no India VFR code like 7000 (Europe) or 1200 (USA) was **found** in AIP-ENR1.6. India assigns a discrete code on departure.
- D4444 12.4.3 lists the phraseology: "SQUAWK (code)", "SQUAWK IDENT", "SQUAWK STANDBY", "SQUAWK CHARLIE", "SQUAWK MAYDAY [CODE SEVEN-SEVEN-ZERO-ZERO]", "STOP SQUAWK".
  - It has **no "SQUAWK VFR"**. That is a UK/European usage.
- Code 2000 is reserved for aircraft with no ATC instruction (A10 Vol IV, K; secondary sources place it at 2.1.4.x, not verified). An ATC unit should not assign it as a discrete code.

### ACAS / TCAS (DGCA-SYL App C §1.6 ACAS; A6/A10 Vol IV, K)

- **TA** (traffic advisory) and **RA** (resolution advisory).
- Follow an RA promptly even against an ATC instruction.
- Report "TCAS RA" and "CLEAR OF CONFLICT, RETURNING TO (level)" (D4444 phraseology, K).

## Surveillance services (AIP-ENR1.6; D4444 Ch 8, K)

- **Identification**: by position report, a turn, IDENT, or a code change.
- **Vectoring**: when ATC vectors a VFR flight, the pilot keeps terrain clearance responsibility (AIP-ENR1.6 line "When ATC provides surveillance vectors to a VFR flight, the pilot retains responsibility for terrain clearance").
- **"Radar contact"** means the aircraft has been identified. It does not imply terrain clearance or separation from VFR traffic.

## In the sim

**Transponder**:
- Defaults to code 7000, mode 3 (game/avionics/nav_radios.gd:33).
- The ATC departure phrase is "frequency change approved, squawk VFR" (phraseology.json depart_vfr).
- India has no published VFR conspicuity code, and "squawk VFR" is not a Doc 4444 phrase. **F-12.**

**ATC squawk generation**:
- The first digit is 2–6, then three digits 0–7 (atc_controller.gd:39).
- It can produce 2000, the reserved code for aircraft not yet given a code. Cosmetic. **F-12.**

**Emergency phraseology**:
- "Squawk 7600" is offered for COM failure.
- There are no MAYDAY/PAN or 7700/7500 exchanges. **F-13.**

**GPS** (game/avionics/gps.gd):
- No errors, RAIM or sensitivity scaling.
- Magnetic courses use the fixed −0.3° variation (F-04).
