# Meteorology 4: METAR, SPECI, TAF, trend, SIGMET, ATIS/VOLMET, briefing

Syllabus: DGCA-SYL App B §1.10 (observations, RVR, charts, METAR/TAF/SPECI/SIGMET, VOLMET, ATIS, briefing, LLWS warnings).

Sources:
- A3 20th ed., App 3 §4.1–4.3, R (pp. APP 3-7 to 3-10); the rest of A3 is K.
- WMO-No. 306 Manual on Codes, FM 15 METAR / FM 51 TAF, K.
- AWH Ch 24–27, K.

## METAR / SPECI groups in order (A3 App 3 and WMO FM 15, K unless marked)

Example: `METAR VABB 201130Z 27012G24KT 240V300 4000 1200S R27/1100U +TSRA BR FEW008 SCT015CB BKN080 29/25 Q1004 RESHRA WS R27 TEMPO 2000 TSRA BECMG NSW`

| Group | Meaning |
|---|---|
| METAR / SPECI | routine (half-hourly in India at major aerodromes, K) / special report |
| VABB | ICAO location indicator |
| 201130Z | day 20, 11:30 UTC |
| `dddffGfmfmKT` | mean wind from (degrees **true**), speed, gust maximum |
| `00000KT` | **calm: wind speed < 1 kt (0.5 m/s)** (A3 App 3 4.1.5.2 d, R) |
| VRB | variable direction. Used when variation ≥ 60° with speed < 3 kt, or when the direction cannot be determined (A3 App 3 4.1.5.2 b, K) |
| `dddVddd` | extremes of direction when variation is 60–180° with speed ≥ 3 kt (A3 App 3 4.1.5.2 b, K) |
| Gust | reported when the max exceeds the mean by **≥ 10 kt** (5 m/s). In local reports with noise abatement it is 5 kt (A3 App 3 4.1.5.2 c, R for the 10 kt item) |
| 4000 | prevailing visibility in metres; 9999 means ≥ 10 km |
| 1200S | minimum visibility and direction (when < 1500 m, or < 50 % of prevailing and < 5000 m) (A3 App 3 4.2.4.4, R) |
| R27/1100U | RVR, runway 27, 1100 m, trend Up / Down / No change. P = above max, M = below min (A3 App 3 4.3.6.3, R) |
| +TSRA BR | present weather. Intensity − / (none) / +, descriptor, phenomenon |
| FEW008 SCT015CB BKN080 | cloud amount and **height of base above aerodrome elevation** in hundreds of ft. CB/TCU named. VV = vertical visibility |
| 29/25 | temperature / dew point, whole °C, M = minus |
| Q1004 | QNH, hPa (rounded **down**; AIP-ENR1.7 §1.3) |
| RESHRA | recent weather |
| WS R27 | windshear on runway 27 |
| TEMPO / BECMG / NOSIG | **trend forecast** for the next 2 hours. Not current conditions. |
| NSW | no significant weather (in a trend) |
| RMK | remarks: national, not decoded internationally |

**Visibility reporting steps** (A3 App 3 4.2.4.1, R):

| Range | Step |
|---|---|
| < 800 m | 50 m |
| 800 m – < 5 km | 100 m |
| 5 km – < 10 km | 1 km |
| ≥ 10 km | "10 km" (or CAVOK) |

- "Any observed value which does not fit the reporting scale in use shall be rounded **down** to the nearest lower step."

**RVR steps** (A3 App 3 4.3.6.1, R):

| Range | Step |
|---|---|
| < 400 m | 25 m |
| 400–800 m | 50 m |
| > 800 m | 100 m |

- Limits are 50 m and 2000 m (4.3.6.2, R).

**CAVOK** is used when all of these hold (A3 2.2, K):
- visibility ≥ 10 km;
- no cloud below 5000 ft or the highest minimum sector altitude, whichever is higher;
- no CB or TCU;
- no significant weather.

**Cloud amounts** (oktas):

| Code | Oktas |
|---|---|
| FEW | 1–2 |
| SCT | 3–4 |
| BKN | 5–7 |
| OVC | 8 |
| NSC | no significant cloud |
| NCD | no cloud detected (automatic) |
| **Ceiling** | lowest BKN or OVC layer (below 20,000 ft in A3 usage, K) |

**Weather codes** (WMO 4678, K):
- Descriptors: MI, BC, PR, DR, BL, SH, TS, FZ.
- Precipitation: DZ, RA, SN, SG, PL, GR, GS, UP.
- Obscuration: BR, FG, FU, VA, DU, SA, HZ.
- Other: PO, SQ, FC, SS, DS.
- **VC** = in the vicinity: 8–16 km from the aerodrome reference point, not at the aerodrome (A3, K).

## Trend forecasts (A3 App 3 §2.x / App 5 §2.x, K)

- A 2-hour landing forecast appended to METAR or SPECI.
- **BECMG**: a lasting change, with FM, TL or AT times.
- **TEMPO**: temporary fluctuations, each lasting less than 1 h and in total less than half the period.
- **NOSIG**: no significant change expected.
- These groups describe the **future**, not the observation. Pilots must not read TEMPO conditions as current.

## TAF (A3 App 5, K; WMO FM 51)

- Example: `TAF VAPO 201100Z 2012/2112 27010KT 6000 SCT020 BKN100 TEMPO 2012/2016 3000 TSRA SCT020CB BECMG 2102/2104 9999`.
- Validity 9–30 h. Change groups:
  - FM (from);
  - BECMG;
  - TEMPO;
  - PROB30 / PROB40 (optionally with TEMPO).
- Forecast temperature groups: TX and TN.

## SIGMET, AIRMET, special air-reports (A3 Ch 7, App 6, K)

- **SIGMET**: issued by a Meteorological Watch Office (MWO) for the FIR. Valid ≤ 4 h; ≤ 6 h for volcanic ash (VA) and tropical cyclones (TC).
- **Phenomena**:
  - thunderstorms: OBSC TS, EMBD TS, FRQ TS, SQL TS, with or without GR;
  - TC;
  - SEV TURB;
  - SEV ICE (FZRA);
  - SEV MTW (mountain wave);
  - HVY DS / HVY SS;
  - VA;
  - RDOACT CLD.
- **AIRMET**: lower-level phenomena for low-level flights.
- **Special air-reports** by pilots: AIP-ENR1.7 §9.4 lists what triggers one (rules_of_the_air.md).

## Other services and charts

- **ATIS**: contents in airspace_ats_india.md. Wind in ATIS and tower reports is **magnetic** (D4444 11.4.3.2.3 Note, R; AIP-GEN2.1, R).
- **VOLMET**: VHF or HF broadcasts of METAR/TAF/SIGMET for a set of aerodromes. India's VOLMET is in GEN 3.5 (K, not read).
- **Charts**:
  - significant weather charts: SWH above FL250, SWM FL100–250, SWL;
  - surface analysis;
  - upper wind and temperature charts (WAFS);
  - tropopause and jet stream charts.
- **Briefing in India**:
  - IMD aerodrome meteorological offices.
  - The pilot obtains MET briefing before flight (AIP-ENR1.10 mentions ATS, COMM and MET briefing, R).
- **LLWS warning systems**: LLWAS, Doppler weather radar, wind profilers (K).

## In the sim

Measured with the probe game/tests/debug_kb_cpl.gd.

- **METAR parser** (game/world/live/live_metar.gd:48-91) does not stop at TEMPO / BECMG.
  - Probe input: `... FEW040 M05/M15 Q1020 TEMPO 3000 TSRA BKN015CB`.
  - Output: `layers: FEW040 and BKN015 (cb true)`, `wx: "TSRA"`, `cb: true`.
  - The forecast thunderstorm and the BKN015CB layer are applied as present weather. **F-08a.**
- **VC weather** is treated as present: `VCSH` gives `wx: "VCSH"`. VC means 8–16 km away, not at the aerodrome. **F-08a.**
- **Spoken calm wind** (atc_speech.gd wind): "calm" under 2 kt. The probe gives "calm" at 1.5 kt; A3 says calm is < 1 kt. **F-09a, cosmetic.**
- **Spoken gust** is given when gust exceeds mean + 3 kt. The probe gives "10 knots gusting 14"; A3 reports a gust only at ≥ 10 kt above the mean. **F-09a, minor.**
- **Spoken visibility**: 1250 m gives "1300 metres" (probe). It should round down: 1200 m (A3 App 3 4.2.4.1). Below 800 m the step is 100 m; it should be 50 m. **F-09a, cosmetic.**
- QNH and temperature parsing (Q/A groups, M prefix) is correct. CAVOK gives 10 km+ and clear. Correct.
- The cloud base AGL is turned into AMSL with the field elevation (live_map.gd). Correct.
  - The later clamp to 800–12,000 ft AMSL (live_apply.gd:9-10) is wrong for Leh. **F-09.**
