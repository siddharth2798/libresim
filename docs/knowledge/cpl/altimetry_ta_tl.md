# Altimetry, altimeter setting, transition altitude and level (India)

Syllabus: DGCA-SYL App A §6 (altimeter), App B §1.1 (altimetry), App C §1.6 (altimeter setting procedures, Doc 7030).

## Definitions (D4444 Ch 1; AIP-ENR1.7 §2)

- **Altitude**: vertical distance of a level, point or object measured from mean sea level.
  An altimeter set to QNH reads altitude.
- **Height**: vertical distance measured from a specified datum.
  An altimeter set to QFE reads height above the aerodrome (or above the threshold, D4444 4.10.1.2).
- **Flight level (FL)**: surface of constant pressure related to 1013.2 hPa (29.92 inHg).
  - FL 0 is at the 1013.2 hPa level (AIP-ENR1.7 §2.1.3).
  - Consecutive FLs are 500 ft (152.4 m) apart in the standard atmosphere (§2.1.4).
- **Transition altitude (TA)**: the altitude at or below which vertical position is given as altitude.
- **Transition level (TL)**: "The lowest flight level available for use above the transition altitude" (D4444 Ch 1, verbatim).
- **Transition layer**: "The airspace between the transition altitude and the transition level" (D4444 Ch 1, verbatim).

Vertical position (D4444 4.10.1.1; AIP-ENR1.7 §2.1.2):
- Expressed as altitude at or below the TA, and as flight level at or above the TL.
- Passing through the transition layer: flight levels when climbing, altitudes when descending.

## India rules

Source: AIP-ENR1.7 unless marked.

| Rule | Paragraph |
|---|---|
| Procedures generally conform to Doc 4444. | 1.1 |
| A TA is specified for each aerodrome and published in the ENR 1.7 table and on instrument approach charts. | 1.2 |
| No TA is less than 4000 ft. | 2.1.1 |
| QNH values are given rounded down to the lower whole hPa. | 1.3 |
| QNH is given in the taxi clearance before take-off. Same in D4444 4.10.4.5. | 2.2.1 |
| On approach, QNH is given in the routine approach and landing instructions, and the pilot shall read it back. | 2.4.1 |
| Climb: altitude until reaching the TA, then flight levels. | 2.2.2 |
| Approach: flight levels until reaching the TL, then altitude. | 2.4.2 |
| En route vertical separation is always expressed in flight levels, except near an aerodrome at or below the TA. | 2.3.1 |
| The flight plan level is a flight level at or above the TL, or an altitude near an aerodrome at or below the TA. | 3.1.1 |
| In IMC and at night, do not descend below the minimum safe en-route altitude until over a known aid at the aerodrome, unless position is established by radio or radar within the initial approach area. | 3.2.1 |
| The PIC reads back the level clearance. | 5.1 |
| Begin a level change no later than 1 minute after the specified time. | 5.3 |
| Report leaving a level, passing specified levels, and reaching the assigned level. | 5.4 |

**Transition level** is set by the ATS unit from QNH (D4444 4.10.2.1). It is the lowest FL above the TA (4.10.2.2).
- It is passed "in due time prior to reaching it during descent", by voice, ATIS or data link (4.10.4.3).
- It goes in approach clearances when the authority prescribes it or the pilot asks (4.10.4.4).
- A fixed TL for the sim's aerodromes: **not found** in the AD 2 pages read (VABB, VAPO, VILH, VOBL). India publishes TA only; TL varies with QNH.

### Transition altitudes for the sim regions

Source: AIP-ENR1.7 §7 table. The rows checked against AD 2.2 "Transition altitude" are marked ✓.

| Aerodrome | ICAO | TA (ft) |
|---|---|---|
| Mumbai CSI | VABB | 6000 ✓ |
| Navi Mumbai | VANM | 6000 |
| Juhu | VAJJ | 6000 |
| Pune | VAPO | 7000 ✓ |
| Shirdi | VASD | 7000 |
| Kolhapur | VAKP | 6000 |
| Ratnagiri | VARG | 6000 (table row is ambiguous, see note) |
| Sindhudurg | VOSR | 6000 |
| Goa (Dabolim) | VOGO | 6000 ✓ |
| Mopa (Goa) | VOGA | 6000 |
| Belagavi | VOBM | 6000 |
| Hubballi | VOHB | 6000 |
| Bengaluru Kempegowda | VOBL | 7000 ✓ |
| Bengaluru HAL | VOBG | 7000 |
| Mysuru | VOMY | 6000 |
| Mangalore | VOML | 9000 |
| Kannur | VOKN | 10000 |
| Calicut | VOCL | 10000 |
| Cochin International | VOCI | 11000 ✓ |
| Thiruvananthapuram | VOTV | 9000 |
| Leh | VILH | 24000 ✓ |

Note on reading the table:
- The ENR 1.7 HTML table holds an inserted row (Dholera). From there on, each row reads "new name, old name | new value, old value".
- The values above take the first name with the first value, and every ✓ row matches its AD 2 page.
- Ratnagiri appears as "129. Ratnagiri Ranchi | 6000" (one value). Treat it as 6000 until checked against the AD 2 page; not verified.

## Cruising levels (AIP-ENR1.7 §4 and §6; A2 App 3)

- The semicircular rule is on **magnetic track**:
  - 000–179°: IFR at odd thousands (FL 10, 30, 50 … 270), VFR at odd thousands + 500 (FL 35, 55 … 285).
  - 180–359°: IFR at even thousands (FL 20, 40 … 280), VFR at even thousands + 500 (FL 45, 65 … 285).
- RVSM band: 290 (000–179), 300 (180–359), then 1000 ft steps alternating up to 410; then 430 and 450 (§6 table).
- VFR flights above 3000 ft above ground or water fly the table levels (§4.1).
- In controlled airspace, an ATC clearance overrides the table (§4.2).
- All flights at or above FL150 are IFR. Exception: Indian military VFR between FL150 and FL285 under stated conditions (§4.3; ENR 1.2 §4.1: no VFR above FL150).

## Pressure settings (D4444 4.10; PHAK Ch 8, K)

| Setting | Reads on the ground at the aerodrome | Use |
|---|---|---|
| QNH | aerodrome elevation | at or below TA; terrain clearance |
| QFE | zero (height above aerodrome or threshold) | some circuits and approaches on request (D4444 4.10.4.6). Not standard in India (ENR 1.7 mentions QNH only). |
| 1013.2 hPa (QNE / standard) | pressure altitude | at or above TL; en route |

- 1 hPa ≈ 27 ft near sea level. Derived: Δh = R·T/(g·p) per Pa = 287.05 × 288.15 / (9.80665 × 101325) m/Pa = 8.32 m/hPa.
- It is about 36 ft per hPa at 10,000 ft. Derived with ISA T and p at 3048 m.

## Altimeter errors (DGCA-SYL App A §6.1; PHAK Ch 8, IFH Ch 5, AIM 7-3; all K)

1. **Instrument / position error**: from the static port location. The POH gives the correction; the sim uses pitot_static.gd.
2. **Pressure (barometric) error**: flying toward lower pressure without resetting makes the altimeter over-read, so the aircraft is lower than indicated.
   - Mnemonic: "high to low, look out below".
   - About 27 ft per hPa of pressure change.
3. **Temperature error**: the altimeter assumes the ISA lapse.
   - In air colder than ISA, pressure levels lie closer together, so the true altitude is **lower** than indicated. Warm air gives the opposite.
   - The error grows with height above the station whose setting is in use.
   - Rule of thumb: about 4 % of height above the station per 10 °C of ISA deviation.
     Derived: Δh/h ≈ ΔT/T. At 1000 m above a station at ISA − 30 °C, T ≈ 230–240 K, so the error is about 125 m (410 ft).
   - Corrections to minimum altitudes are in D8168 Vol I Part III, Sec 1, Ch 4 (K) and AIM 7-3 (K, US cold-temperature table).
4. **Mountain / accelerated airflow**: low pressure in the venturi of wind over a ridge makes the altimeter over-read (DGCA-SYL App B §1.1f; AWH, K).
5. **Lag**: shows mostly in rapid climb or descent (IFH, K).

## Density altitude (DGCA-SYL App A §3; PHAK Ch 4/11, K)

- Pressure altitude, corrected for non-standard temperature (and humidity).
- Rule of thumb: about +120 ft per °C above ISA.
  Derived: about 118.8 ft per °C from ρ ∝ p/T at constant p, with the ISA density gradient.
- High density altitude lengthens the take-off run and cuts climb rate.
  - Matters for Pune (elevation 1943 ft, reference temperature 38.2 °C, AIP-AD2 VAPO) and for Leh (elevation 10,839 ft, AIP-AD2 VILH).
  - See docs/knowledge/aircraft/ for C172 performance.

## In the sim (detail and tests: FINDINGS.md)

- AtmosphereISA (game/fdm/atmosphere_isa.gd:26-33) makes static pressure independent of the ISA deviation.
  - The altimeter therefore reads true altitude at every temperature. Measured with the probe: indicated equals true at ΔT −30, 0 and +20 K.
  - The CPL temperature error (item 3) is absent. **F-03.**
- ATIS gives no transition level, and the airline phrases use fixed FL100, 3000 ft and 5000 ft at every airport.
  - At Leh (TA 24000) these are below the field. **F-02, F-11.**
