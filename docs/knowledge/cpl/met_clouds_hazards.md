# Meteorology 2: clouds, fog, precipitation, air masses, hazards

Syllabus: DGCA-SYL App B §1.4 (clouds and fog), §1.5 (precipitation), §1.6 (air masses, fronts), §1.7 (pressure systems, tropical revolving storms), §1.9 (hazards).

Sources:
- AWH (FAA-H-8083-28, 2022), Ch 12–20, K.
- PHAK Ch 12, K.
- AIM 7-1 (windshear, microburst, icing and turbulence reporting), K.
- WMO International Cloud Atlas, K.

## Clouds

**Formation**: air is cooled to its dew point by:
- convection;
- orographic lift (Western Ghats, Himalaya);
- frontal or convergence lift;
- turbulent mixing;
- radiation (fog and stratus).

**Ten genera** (WMO, K):

| Family | Height (tropics, K) | Genera |
|---|---|---|
| High | about 6–18 km | Ci, Cc, Cs |
| Middle | about 2–8 km | Ac, As, Ns (Ns often spans levels) |
| Low | below 2 km | Sc, St |
| Vertical | — | Cu, **Cb** (with TCu) |

Reporting and icing points:
- METAR reports only CB and TCU by type (A3, K).
- Icing potential: highest in Cu/Cb and Ns with supercooled water; light in St and Sc; ice crystals in high clouds.

## Fog and visibility reducers

- **Fog** means visibility below 1000 m from suspended water droplets. Mist (BR) is 1000–5000 m with RH high (A3, K).
- **Radiation fog**: clear sky, light wind (2–8 kt), moist air, long nights.
  - India: Indo-Gangetic plains in December–January (Delhi, Lucknow, Kolkata, K).
  - Rare at the coastal sim airports. Inland Deccan winter mornings can have shallow fog or mist (K).
- **Advection fog**: warm moist air over a cold surface. Coastal and sea fog.
- **Steaming (sea smoke)**: cold air over warm water.
- **Frontal fog** forms in the rain ahead of a warm front.
- **Orographic (hill) fog**: the Western Ghats in the monsoon.
- **Haze (HZ), smoke (FU), dust (DU), sand (SA), duststorm and sandstorm (DS, SS)**: dry reducers.
  - Winter haze and smog in north India.
  - Dust in pre-monsoon north-west India.

## Precipitation (App B §1.5)

- **Processes**:
  - Bergeron (ice crystal) process in mixed-phase cloud.
  - Coalescence in warm tropical cloud: the monsoon gets heavy rain from warm cloud.
- **Types**:
  - drizzle (DZ): small drops from St;
  - rain (RA): from Ns or As;
  - showers (SH): from Cu/Cb;
  - snow (SN): Ladakh in winter;
  - hail (GR) or small hail (GS): from Cb;
  - freezing rain and drizzle (FZRA, FZDZ): rain falling into a sub-zero layer. They cause severe clear ice.
- **Which cloud gives what**: showers from convective cloud, continuous rain from layered cloud.

## Air masses and fronts (App B §1.6)

- **Air masses**: maritime or continental, and tropical, polar or equatorial.
  - India sees maritime tropical/equatorial air in the monsoon and continental air in winter.
- **Fronts**: warm, cold, occluded and stationary.
  - Classic mid-latitude fronts do not cross peninsular India.
  - Western Disturbances bring frontal-type weather to north-west India and the Himalaya in winter (met_india_climatology.md).
- Cold front: narrow band of Cb and squall line; the wind veers on passage. Warm front: wide band of layered cloud.

## Pressure systems and tropical revolving storms (App B §1.7)

- Lows, highs, troughs, ridges, cols. The **monsoon trough** is India's ITCZ.
- **Tropical cyclone**: needs warm sea (≥26.5 °C), Coriolis (more than about 5° from the equator), and low shear.
  - The eye has light winds. The eyewall has the most severe weather.
  - Over the north Indian Ocean the IMD names and classifies them (met_india_climatology.md).

## Thunderstorms (App B §1.9)

- **Needs**: moisture, an unstable lapse rate, and a trigger (heating, orography, convergence, front).
- **Stages**:
  1. Cumulus: updrafts only.
  2. **Mature**: updrafts and downdrafts, precipitation at the surface, gust front. Most severe.
  3. Dissipating: downdrafts.
  - A single cell lasts about 20–30 minutes each stage (AWH, K).
- **Hazards**:
  - severe turbulence;
  - icing above the freezing level;
  - hail, which can fall outside the cloud, under the anvil;
  - lightning;
  - static;
  - downbursts and microbursts;
  - gust-front windshear;
  - heavy rain;
  - low visibility;
  - altimeter errors from pressure jumps;
  - tornadoes (rare in India).
- **Avoidance**:
  - Avoid severe or Cb echoes by at least **20 NM** (AIM 7-1, K).
  - Do not fly under the anvil.
  - Do not take off or land with a thunderstorm approaching.
  - Use weather radar; attenuation hides cells behind heavy rain.
- **Microburst**: a downdraft core under 1 mi (1.6 km) at the cloud base. Downdrafts up to about 6000 fpm. Outflow up to 45 kt each side, so up to about 90 kt shear across it. Lasts 5–15 min (AIM 7-1, K).
- **Squall line**: a line of Cb ahead of a cold front or in the monsoon. Nor'westers in east India.

## Icing (App B §1.9)

- **Conditions**: visible moisture (cloud, rain) and a temperature at or below 0 °C.
  - Supercooled liquid water is most common from 0 to −20 °C.
  - In Cb it can extend down to −40 °C (AWH, K).
- **Types**:
  - **Clear (glaze)**: large drops, 0 to −10 °C. Hard and heavy. Worst in Cb and freezing rain.
  - **Rime**: small drops, −10 to −20 °C. Opaque and brittle.
  - **Mixed**.
  - **Hoar frost**: deposition on a cold airframe in clear moist air.
- **Intensity** (AIM 7-1 icing PIREP table, K):
  - trace;
  - light: occasional anti-ice needed;
  - moderate: diversion may be needed;
  - severe: the de-icing equipment fails to control it; exit immediately.
- **Effects**:
  - lift falls, drag rises, stall speed increases;
  - pitot and static blockage;
  - antenna icing;
  - propeller icing;
  - induction and carburettor icing.
- **Carburettor icing**: can occur from about −10 to +30 °C with high humidity (PHAK, K).
  - It does not apply to the C172S, which is fuel-injected (IO-360-L2A; see docs/knowledge/aircraft/).

## Turbulence (App B §1.9; AIM 7-1 turbulence table, K)

- **Causes**:
  - convective (thermals, Cb);
  - mechanical (wind over obstacles and terrain);
  - frontal;
  - windshear;
  - **CAT** near jet streams;
  - mountain wave;
  - wake turbulence.
- **Intensity** (AIM 7-1, K):
  - **Light**: slight erratic changes.
  - **Moderate**: changes in altitude or attitude, but the aircraft stays in positive control.
  - **Severe**: large abrupt changes; momentary loss of control.
  - **Extreme**: aircraft practically impossible to control; possible structural damage.
- **Penetration**: fly at the turbulence penetration speed, which is at or below VA / VB (aircraft manual). Hold attitude, not altitude.

## Windshear (App B §1.9; AIM 7-1, K)

- **Definition**: a change of wind speed and/or direction over a short distance, vertically or horizontally.
- **Sources**:
  - thunderstorms (microburst, gust front);
  - frontal passage;
  - low-level jets and inversions;
  - sea breeze fronts;
  - terrain;
  - buildings near the runway.
- **Effects**:
  - Headwind increasing: IAS rises and the aircraft goes above the path.
  - Headwind decreasing, or tailwind increasing: IAS falls and the aircraft sinks. Dangerous on final.
- **Recovery** (operator procedure, K): maximum power, pitch to the windshear attitude or stall warning limit, do not change configuration, report.
- **Reporting in India** (AIP-ENR1.1, R): give, in this order:
  1. the time of occurrence;
  2. intensity (light, moderate or severe);
  3. the position and average height of the shear layer.

## Mountain hazards (App B §1.9)

- Mountain waves, rotors and downdrafts (met_atmosphere_wind.md).
- **Valley inversions** and valley fog.
- **Rapid weather changes**.
- **High density altitude**.
- **Visual illusions** (human_performance.md).
- Leh specifics (AIP-AD2 VILH):
  - The range of VHF/UHF R/T is limited (40/25 NM).
  - The DVOR range is limited to 58 NM by terrain.
  - "Wind may vary at touchdown for RWY 07 due to topographical condition."
  - A wind indicator on Gompa Hill.
  - Afternoon gales.

## In the sim

- **Icing**: game/systems/icing_rates.gd.
  - Accretion from +2 down to −20 °C, peaking at −3 to −15 °C.
  - Cumulus 1.0, Cb 1.5 and stratiform 0.4 liquid factors; freezing rain is its own fast source; melt above +5 °C.
  - This matches the source. **Minor**: it cuts off at −20 °C even in Cb, where supercooled water can reach −40 °C (F-16).
- **Storms**: game/world/cloud_storm.gd.
  - Microburst core 10 m/s (about 2000 fpm), outflow 13 m/s (about 25 kt) each side, cells 1–3 km.
  - Plausible, and milder than the AIM maximum (6000 fpm, 45 kt). Checked, acceptable.
  - The Cb top is about 11 km. Indian pre-monsoon and monsoon Cb often top 12–16 km (K). Cosmetic (F-16).
- **Turbulence**: MIL-F-8785C model, 0..1 scale (weather.gd). It is not labelled with ICAO light/moderate/severe categories (not a defect).
- **Fog and haze**: visibility setting, plus the "Winter haze" preset (session.gd:38).
