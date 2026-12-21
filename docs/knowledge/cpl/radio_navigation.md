# Radio navigation aids: NDB/ADF, VOR, DME, ILS, radio propagation

Syllabus: DGCA-SYL App A §5(a) (ground D/F, ADF, VOR, DME, ILS) and App A §6 "Radio propagation".

Sources:
- A10 Vol I (K): coverage and accuracy specifications.
- AIM 1-1 (K), IFH Ch 9 (K), PHAK Ch 16 (K): operation.
- The paragraph numbers for Annex 10 are from the 7th ed. structure and were not re-read.

## Radio propagation (DGCA-SYL App A §6)

| Band | Frequencies | Propagation | Aviation use |
|---|---|---|---|
| LF/MF | 30–300 kHz / 300–3000 kHz | ground wave, plus sky wave at night | NDB (190–1750 kHz per AIM 1-1-2; Indian NDBs are listed in AIP ENR 4.1) |
| HF | 3–30 MHz | sky wave (ionospheric refraction); skip distance and dead space; MUF; changes by day and night | long-range voice, HF VOLMET |
| VHF | 30–300 MHz | space wave, line of sight | VOR 108–117.95 MHz, LOC 108.1–111.95 MHz (odd tenths), COM 118–136.975 MHz |
| UHF | 300–3000 MHz | line of sight | GS 329.15–335 MHz, DME 960–1215 MHz, SSR 1030/1090 MHz, GNSS L1 1575.42 MHz |
| SHF | 3–30 GHz | line of sight | radar altimeter 4.2–4.4 GHz, weather radar (about 9.3 GHz) |

**Line-of-sight range**:
- Range (NM) ≈ 1.23 × (√h_tx + √h_rx), with heights in feet (AIM/PHAK, K).
- Example: aircraft at 5000 ft, station at sea level: about 87 NM (derived).
- Hills block the line regardless.

**Fading** (DGCA-SYL App A §6): interference between ground and sky waves, or between two sky waves.

## NDB / ADF (DGCA-SYL App A §5(a))

- **Principle**: a non-directional beacon; the loop and sense antenna in the aircraft gives the relative bearing (RB).
  - QDM (magnetic bearing to station) = magnetic heading + RB.
  - QDR = QDM ± 180.
  - The RMI shows QDM directly with a slaved card.
- **Rated coverage**: per station in the AIP (ENR 4.1). It depends on transmitter power and is not one fixed value.
- **Errors**:
  1. **Night effect**: sky-wave contamination near dusk and dawn; the needle wanders.
  2. **Coastal refraction**: bending at the land/sea boundary at shallow angles. Use beacons near the coast, or cross the coast at more than 30° (K).
  3. **Thunderstorm effect**: the needle points to cumulonimbus (CB) discharges.
  4. **Mountain effect**: reflections.
  5. **Quadrantal error**: from the airframe; mostly calibrated out.
  6. **Station interference**: co-channel at night.
  7. **Dip error**: in banked turns.
- There is no failure warning beyond the ident: check the Morse ident continuously.

## VOR (DGCA-SYL App A §5(a))

**Principle**:
- VHF omnidirectional range. Two 30 Hz signals: reference and variable.
- The phase difference equals the magnetic radial FROM the station.
- **Doppler VOR (DVOR)** reduces site error.

**Display (CDI / HSI)**:
- Course deviation full scale = **10°**, 2° per dot on a 5-dot display (AIM 1-1-3, K).
- TO/FROM flag.
- Reverse sensing when flying a FROM course with a TO setting.
- **Cone of confusion** overhead: flags and needle swing.

**Service volumes (AIM 1-1-8, K; US standard)**:

| Class | Coverage |
|---|---|
| T (terminal) | 25 NM at 1000–12,000 ft AGL |
| L | 40 NM up to 18,000 ft |
| H | 40 NM up to 14,500 ft; 100 NM to 18,000; 130 NM FL180–FL450; 100 NM above |

India publishes designated operational coverage per station (ENR 4.1, K).

**Accuracy and checks (AIM 1-1-4, K)**:
- VOT ±4°.
- Ground checkpoint ±4°.
- Airborne checkpoint ±6°.
- Dual VOR cross-check 4°.

**Errors**: site and propagation (scalloping, bends), the instrument, and the pilot.

## DME (DGCA-SYL App A §5(a))

- **Principle**: the aircraft interrogates, and the ground transponder replies after a fixed delay.
  - Range = (elapsed time − delay) × c / 2.
  - Paired with a VOR or ILS channel.
- Gives **slant range**. The error is largest close to and above the station: overhead at 6000 ft it reads about 1 NM.
- Slant-range error is negligible when distance in NM ≥ height in thousands of ft (AIM 1-1-7, K).
- Ground speed shown is valid only when flying directly to or from the station.

## ILS (DGCA-SYL App A §5(a))

**Localizer**:
- 108.10–111.95 MHz, odd tenths. Two lobes (90/150 Hz); difference in depth of modulation (DDM).
- **Course sector** is about 700 ft (210 m) wide at the threshold; total width at most 6° (AIM 1-1-9, K; A10 Vol I 3.1.3.7, K).
- Full scale = edge of the half-sector, about 2.5° each side for a typical runway, so 4× as sensitive as a VOR.
- **Coverage** (A10 Vol I 3.1.3.3, K):
  - ±10° of course to 25 NM (46.3 km).
  - 10°–35° to 17 NM (31.5 km).
  - Beyond ±35° to 10 NM where provided.
- **Back course**: reverse sensing on a basic CDI.

**Glide slope**:
- UHF 329.15–335 MHz, paired with the LOC.
- Typically 3°.
- **Coverage**: ±8° of the LOC course to 10 NM, from 0.45θ to 1.75θ (A10 Vol I 3.1.5.3, K).
- Full scale is about ±0.7° (≈ 0.24θ).
- **False glide paths** occur at multiples of θ above the true path, e.g. about 6° and 9°. Intercept from below (IFH, K).

**Markers** (75 MHz): outer (about 4–7 NM, 400 Hz dashes, blue), middle (about 3500 ft, alternate, amber), inner (white, dots). Often replaced by DME.

**Categories**: CAT I DH ≥ 200 ft, RVR ≥ 550 m (or visibility 800 m); CAT II DH 100–200 ft, RVR ≥ 300 m; CAT III below (A6 Part I definitions, K).

**Errors and protection**: reflections from aircraft or vehicles in the ILS critical area (hold short at the ILS holding point in LVP); beam bends; false glide paths.

## Ground D/F (DGCA-SYL App A §5(a))

The ground station measures the bearing of the aircraft's transmission and passes QDM, QDR, QTE or QUJ. Accuracy classes (K):
- Class A: ±2°
- Class B: ±5°
- Class C: ±10°
- Class D: worse than C

## In the sim

Source: game/avionics/nav_radios.gd; details in FINDINGS.md.

Matches the source:
- **VOR**: radial from the station with the station variation; CDI 10° full scale; cone of confusion 300 m.
- **Range**: min(1.23(√h_ac + √h_st), 130 NM) plus a terrain line-of-sight check.
- **DME**: slant range.
- **LOC**: course width atan(105 m / distance from the antenna), clamped to 1.5°–3° per side.
- **GS**: 0.7° full scale; ±8° and 10 NM; radiates only on the approach side.

Differs:
- LOC reception: 18 NM out to ±35°. The front coverage should reach 25 NM within ±10° (F-14).
- No false glide-path lobes and no GS vertical coverage limit (cosmetic).
- NDB: fixed 50 NM for every beacon; none of the NDB errors above (F-14).
- No VOR scalloping or accuracy error (cosmetic).
