# Meteorology 1: atmosphere, ISA, pressure, temperature, stability, humidity, wind

Syllabus: DGCA-SYL App B §1.1 (atmosphere), §1.2 (wind), §1.3 (humidity).

Sources:
- D7488 (K) for ISA constants. The sim's constants were compared directly.
- AWH, FAA-H-8083-28 (2022), Ch 2–9 (K).
- PHAK Ch 12 (K).

## Composition and layers

- **Dry air**: N₂ 78 %, O₂ 21 %, Ar 0.93 %, CO₂ about 0.04 %. Water vapour 0–4 % by volume.
- **Troposphere**: temperature falls with height. It holds nearly all the weather.
  - **Tropopause** about 16–18 km over the tropics, about 8–9 km over the poles. Over India it is near 16–17 km in summer (K).
- **Stratosphere**: isothermal, then warming (ozone).
- **Jet streams** lie near the tropopause breaks:
  - the subtropical westerly jet over north India in winter;
  - the tropical easterly jet over the south in the monsoon (K).

## International Standard Atmosphere (D7488, K)

| Quantity | Value |
|---|---|
| MSL pressure | 1013.25 hPa (29.92 inHg) |
| MSL temperature | +15 °C (288.15 K) |
| MSL density | 1.225 kg/m³ |
| Lapse rate | 6.5 °C/km (1.98 °C/1000 ft) up to 11 km (36,090 ft) |
| Above 11 km to 20 km | −56.5 °C, isothermal |
| Gas constant (dry air) | R = 287.05 J/(kg·K) |
| Gravity | g₀ = 9.80665 m/s² |

Derived pressure heights:
- About 500 hPa ≈ 18,000 ft (FL180).
- 300 hPa ≈ FL300.
- 200 hPa ≈ FL390.

ISA deviation (ISA ±x) is the actual temperature minus the ISA temperature at that pressure altitude.

**Sim**: game/fdm/atmosphere_isa.gd uses T0 288.15, P0 101325, L 0.0065, R 287.053, g 9.80665, exponent 5.2559. All match ISA.
- The pressure profile ignores the ISA deviation (see altimetry_ta_tl.md and FINDINGS F-03).

## Pressure

- **Isobars**: lines of equal MSL pressure (QFF) on surface charts.
- **Contours**: heights of a pressure surface on upper-air charts (e.g. the 700 hPa chart).
- **QFF**: MSL pressure reduced using the actual temperature (synoptic).
- **QNH**: reduced using ISA, so that the altimeter reads elevation on the ground.
- **QFE**: pressure at aerodrome level.
  - India gives QNH to pilots; QNH is rounded down to whole hPa (AIP-ENR1.7 §1.3).
- **Systems**:
  - **Low (depression)**: convergence and rising air, cloud. Anticlockwise flow in the northern hemisphere.
  - **High (anticyclone)**: subsidence, inversions, haze. Clockwise flow.
  - **Trough, ridge, col.**
- **Diurnal variation**: the semidiurnal pressure wave is about 2–3 hPa in the tropics, with peaks near 10:00 and 22:00 local and lows near 04:00 and 16:00 (AWH, K).
  - This matters for altimeter setting changes in India.

## Temperature, stability, inversions

- **Lapse rates**:
  - Dry adiabatic (DALR): 3 °C/1000 ft (9.8 °C/km).
  - Saturated adiabatic (SALR): about 1.5 °C/1000 ft near the surface in warm air. It is larger in cold air.
  - Environmental (ELR): what is actually measured.
- **Stability**:
  - ELR < SALR: absolutely stable.
  - ELR > DALR: absolutely unstable.
  - Between them: **conditionally unstable**. Typical of the monsoon, giving convection once the air is lifted to saturation.
- **Inversion**: temperature rises with height.
  - Radiation inversions form on clear nights.
  - Subsidence inversions form in highs.
  - Frontal inversions also occur.
  - Effects: they trap haze and pollution (Indo-Gangetic winter haze) and cause windshear at their top.
- **Diurnal range** is large inland and in dry air (Leh, the Deccan), and small over the sea and in the monsoon.
- **Surface heating**: thermals and convection in afternoon cumulus; the land and sea breeze.

## Density

- ρ = p / (R·T). It falls with height, with high temperature and with humidity (virtual temperature).
- Density altitude: see altimetry_ta_tl.md.

**Sim**: density uses the actual temperature plus the humidity virtual-temperature term (atmosphere_isa.gd update(), virtual_extra_k). Correct physics.

## Humidity (DGCA-SYL App B §1.3)

- **Relative humidity**: actual vapour / saturation vapour at that temperature.
- **Dew point**: the temperature to which air must be cooled at constant pressure to saturate.
- **Mixing ratio**: g of water vapour per kg of dry air.
- **Spread (T − Td)** predicts cloud base for cumulus: base ≈ 400 ft per °C of spread, or about 125 m per °C (AWH/PHAK, K).
  - The sim's cloud_cycle.gd:22 uses about 125 m per °C. Matches.
- Processes:
  - evaporation and condensation release or absorb latent heat;
  - sublimation and deposition;
  - supercooled water exists down to about −40 °C (AWH, K).

## Wind (DGCA-SYL App B §1.2)

**Pressure gradient force** acts from high to low.

**Coriolis**:
- Deflects to the right in the northern hemisphere.
- Zero at the equator: geostrophic balance fails close to it, so southern India (8–12°N) has weak Coriolis.

**Winds**:
- **Geostrophic wind**: parallel to straight isobars, above the friction layer. Speed is ∝ gradient / (ρ·sin φ).
- **Gradient wind**: adds curvature. Around a low it is sub-geostrophic, around a high super-geostrophic.
- **Buys Ballot's law**: in the northern hemisphere, stand with your back to the wind and low pressure is on your left.
- **Friction layer** (surface to about 1–2 km, i.e. about 2000–3000 ft):
  - the wind **backs** (turns anticlockwise) and slows near the surface, flowing across the isobars toward low pressure;
  - over land: about 30° backing and about 50 % speed;
  - over sea: about 10° backing and about 70 % speed (K);
  - by day, convective mixing brings stronger wind down;
  - at night the surface wind drops and a low-level jet can form.
  - Climbing out of the friction layer, the wind therefore **veers** and increases.

**General circulation**:
- Hadley cell; ITCZ (the monsoon trough in India);
- subtropical highs;
- trade winds;
- westerlies;
- monsoons (met_india_climatology.md).

**Local winds**:
- **Sea breeze** by day, from about 10:00, up to about 15 kt and 1000–2000 ft deep; **land breeze** at night.
  - Strong on the Konkan and Kerala coasts outside the monsoon (K).
- **Anabatic** (upslope by day) and **katabatic** (downslope at night) winds.
  - Leh valley: afternoon up-valley gale (AIP-AD2 VILH AD 2.23 item 9: "strong surface winds and gale during afternoon").
- **Venturi** through gaps.
- **Föhn** effect.

**Mountain (standing / lee) waves** (App B §1.2, §1.9):
- Form in stable air with wind roughly perpendicular to a ridge, increasing with height, and more than about 15–20 kt at ridge level (AWH, K).
- Signs: lenticular, cap and rotor clouds.
- Hazards: severe turbulence in rotors; strong downdrafts that can exceed climb performance.
- Relevant to Ladakh and the Western Ghats in strong westerlies.

## In the sim

game/world/weather.gd:
- Surface wind follows a log law (z0 0.15 m) and blends to the wind aloft between 50 and 1500 m.
  - This captures the friction-layer speed increase.
  - **It does not model the veer with height** of about 30° over land: it blends between the user's surface and aloft directions. Their defaults are 270/8 and 280/15, a 10° veer.
  - Live weather takes the aloft direction from a model. Whether a veer is present there was not checked. Minor.
- Diurnal pressure tide: not modelled (cosmetic).
- Sea and land breeze, katabatic winds, mountain waves: not checked.
  - weather.gd has terrain flow; the details are covered by the aircraft and airports agents' scope.
