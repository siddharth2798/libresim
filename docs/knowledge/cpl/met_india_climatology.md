# Meteorology 3: Indian climatology and the sim regions

Syllabus: DGCA-SYL App B §1.8 (climatology: SE/NE monsoon, pre-monsoon, Nor'westers / Kalbaisakhi, Western Disturbance) and §1.7 (tropical revolving storms).

Sources:
- India Meteorological Department (IMD) publications and the IMD monsoon pages (https://mausam.imd.gov.in), K.
- AWH tropical chapter, K.
- Dates are IMD "normal" dates as widely published. They were not re-read in this pass; check the IMD normal onset/withdrawal map (2020 revision) before quoting exact days.

## Seasons in India (IMD convention, K)

| Season | Months | Character |
|---|---|---|
| Winter | Jan–Feb | Dry NE winds over the peninsula. Western Disturbances in the north. Fog and haze in the Indo-Gangetic plains. |
| Pre-monsoon (hot weather) | Mar–May | Heating; heat lows over the north-west. Thunderstorms: Nor'westers in the east, convection over Kerala and Karnataka. Dust storms in the north-west. Cyclones possible in May. |
| South-west monsoon | Jun–Sep | Monsoon trough; moist SW flow; heavy orographic rain on the west coast and Ghats; embedded Cb; low cloud; poor visibility. |
| Post-monsoon (retreating / NE monsoon) | Oct–Dec | Withdrawal of the SW monsoon. NE monsoon rain over Tamil Nadu, south Andhra and Kerala. Peak cyclone season in the Bay of Bengal (Oct–Nov). |

## South-west monsoon

**Mechanism**:
- Differential heating of land and sea.
- Northward shift of the ITCZ into the **monsoon trough** (Punjab to the Bay of Bengal).
- **Low-level westerly jet** (Somali jet) over the Arabian Sea, about 1–2 km up, often 30–50 kt.
- **Tropical easterly jet** aloft.

**Onset** (IMD normal, K):
- about **1 June** over Kerala;
- about **10–11 June** over Mumbai;
- covers the whole country by about 8 July.

**Withdrawal**: begins from north-west India about mid-September (normal 17 Sep, K).

**Weather on the west coast and Western Ghats** (Mumbai, Pune, Goa, Konkan, coastal Karnataka, Kerala):
- persistent Ns and St;
- cloud base often 500–1500 ft on the coast;
- Ghats in cloud (orographic);
- heavy rain giving visibility of 1–3 km, worse in heavy showers;
- embedded Cb;
- strong low-level westerlies with mechanical turbulence over the Ghats;
- runway contamination and aquaplaning;
- windshear on approach.

**Breaks and active spells**:
- **Offshore troughs and vortices** off the Konkan coast bring extremely heavy rain to Mumbai (K).
- During **monsoon breaks** the trough moves to the Himalayan foothills.

## North-east monsoon (Oct–Dec)

- Northeasterlies after the SW monsoon withdraws.
- Main rain season for Tamil Nadu and south Andhra; also rain in Kerala and south interior Karnataka (K).

## Pre-monsoon thunderstorms

- **Nor'westers / Kalbaisakhi** (April–May; Bengal, Odisha, Assam, Bihar, Jharkhand):
  - severe squall lines moving from the north-west;
  - gusts often above 50 kt;
  - hail.
- **Andhis**: dust storms in north-west India (Rajasthan, Punjab, Delhi).
- **Afternoon Cb** over Kerala and Karnataka in April–May ("mango showers", K). Afternoon and evening Cb over the Deccan, including Pune.

## Western Disturbances (WD)

- **Extratropical lows** from the Mediterranean, carried east by the subtropical westerly jet. Mainly December–March.
- They bring:
  - rain and snow to the western Himalaya, including **Ladakh and Leh**;
  - rain to the north-west plains;
  - fog after they pass (moist air, then clearing and radiation cooling).
- **Leh**:
  - Winter snow and very low temperatures. Nights are often below −15 °C in Jan (K; station climatology not read).
  - Strong afternoon valley winds year-round. AIP warns of "strong surface winds and gale during afternoon" (AIP-AD2 VILH AD 2.23).

## Tropical cyclones, north Indian Ocean (IMD classification, K)

| Category | Max sustained wind (3-min average, kt) |
|---|---|
| Low pressure area | < 17 |
| Depression (D) | 17–27 |
| Deep Depression (DD) | 28–33 |
| Cyclonic Storm (CS) | 34–47 |
| Severe Cyclonic Storm (SCS) | 48–63 |
| Very Severe Cyclonic Storm (VSCS) | 64–89 |
| Extremely Severe Cyclonic Storm (ESCS) | 90–119 |
| Super Cyclonic Storm (SuCS) | ≥ 120 |

- **Seasons**: two peaks, pre-monsoon (May) and post-monsoon (Oct–Nov).
  - The Bay of Bengal has more cyclones than the Arabian Sea.
  - Arabian Sea storms can hit the Gujarat, Konkan and Goa coasts (e.g. Cyclone Tauktae, May 2021, K).
- **RSMC New Delhi (IMD)** issues tropical cyclone advisories for the region (K).
- **SIGMET** for TCs uses the code TC (met_reports_decoding.md).

## Regional summary for the sim's airports

Qualitative, K. Station climatologies were not read in this pass.

| Region | Main aviation weather |
|---|---|
| Mumbai, Navi Mumbai, Juhu | Monsoon low cloud and rain (June–Sep); sea breeze; winter haze and smoke; pre-monsoon and post-monsoon Cb |
| Pune (1943 ft) | Afternoon Cb pre-monsoon and in the monsoon; less monsoon rain than the coast (rain shadow of the Ghats); hot afternoons with high density altitude (reference temperature 38.2 °C, AIP-AD2 VAPO) |
| Goa (Dabolim, Mopa) | Heavy SW monsoon; Cb; Arabian Sea cyclones (May, Oct–Nov) |
| Karnataka (Bengaluru at about 3000 ft) | Pleasant; afternoon thunderstorms in April–May and Sep–Oct; winter morning mist |
| Kerala (Kochi, Thiruvananthapuram, Calicut, Kannur) | First monsoon onset (about 1 June); heavy rain; both monsoons; Calicut and Mangalore have table-top runways (see docs/knowledge/airports/) |
| Ladakh (Leh, 10,839 ft) | Extreme cold, snow from WDs, very high density altitude in summer, strong afternoon winds, mountain wave and rotor, one-way runway use (AIP-AD2 VILH AD 2.20) |

## In the sim

**Presets** (game/core/session.gd:33-39): Clear, Fair, Scattered, Broken, Overcast, Winter haze, Monsoon.
- Monsoon: cloud base 1200 ft, visibility 5 km, storms 0.7. The monsoon idea is sensible.
- The cloud base is **AMSL** and the same for every region:
  - The Monsoon base of 1200 ft AMSL is below Pune's elevation (1943 ft).
  - Every preset base (max 6000 ft) is below Leh (10,839 ft).
  - The conditions menu allows 800–12,000 ft AMSL (ui/menu/weather_choices.gd:13), so at Leh a cloud can be at most 1160 ft above the field. **F-09.**

**Temperature**: the weather temperature is a sea-level value. Default 30 °C (weather.gd:21).
- At Leh the field temperature is derived with the ISA lapse.
- The live-weather clamp of 5–45 °C sea-level (live_apply.gd:9-10) blocks real Leh winter values. **F-15b.**

**Seasonal effects** exist: terrain season colour, snow line, day of year (weather_fx.gd). Not audited here.
