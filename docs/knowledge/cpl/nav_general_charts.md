# General navigation: the earth, time, units, charts

Syllabus: DGCA-SYL App A §1(a) (basics) and §1(c) (charts).
Sources are K (standard texts: PHAK Ch 16, AFH, IFH Ch 7) unless tagged.

## The earth

- The earth is an oblate spheroid; aviation uses **WGS-84** (AIP-GEN2.1 §3.1.1).
  - Polar diameter is about 43 km shorter than the equatorial one.
- **Great circle**: a circle on the surface whose plane passes through the centre. It is the shortest route between two points.
  - Meridians and the equator are great circles.
- **Small circle**: any other circle. Parallels of latitude, other than the equator, are small circles.
- **Rhumb line**: a line crossing all meridians at the same angle (constant true track). It is longer than the great circle except along a meridian or the equator.
- **Convergency**: the angle between two meridians at a given latitude.
  - Formula: convergency = Δlong × sin(mean lat).
  - Over short legs, great circle and rhumb line differ in direction by the **conversion angle** = ½ convergency.
- **Latitude**: angle N/S of the equator, 0–90°. **Longitude**: angle E/W of the Greenwich meridian, 0–180°.
- **Departure** (east-west distance) = Δlong (minutes) × cos(lat) in nautical miles.
- 1 nautical mile (NM) = 1852 m, by international definition. It is about one minute of latitude.
- 1 statute mile = 1609.344 m. 1 ft = 0.3048 m. 1 kt = 1 NM/h.

## Units used in India (AIP-GEN2.1 §1.1)

| Quantity | Unit |
|---|---|
| Navigation distance (generally more than 2 NM) | NM and tenths |
| Short distances (runway length) | metres |
| Altitude, elevation, height | feet |
| Horizontal speed, wind speed | knots |
| Vertical speed | ft/min |
| Wind direction for take-off and landing | **degrees magnetic** |
| Visibility, RVR | km or m |
| Altimeter setting | hPa |
| Temperature | °C |
| Weight | tonne or kg |
| Time | UTC, 24-hour hhmm |

## Time (DGCA-SYL App A §1(a))

- **UTC**: the time standard used in all AIS products.
  - India: local time = UTC + 05:30 (IST), with no daylight saving (AIP-GEN2.1 §2.1–2.2).
  - Times are reported to the nearest minute (12:04:35 is reported as 1205).
- **LMT (local mean time)**: differs from UTC by longitude ÷ 15° per hour, i.e. 4 min per degree.
  - Example: at 73.4°E, LMT = UTC + 4 h 53.6 min. At Leh, 77.55°E, LMT = UTC + 5 h 10.2 min. Derived.
- **Apparent (solar) time** differs from mean time by the equation of time (up to about ±16 min).
- **Standard time**: the legal time of a zone. **Date line**: crossing eastbound subtracts a day; westbound adds one.
- Sunrise and sunset matter in India because VFR is day-only unless exempted. VFR ends 20 min after sunset and starts 20 min before sunrise (AIP-ENR1.2 §3).
- Civil twilight runs until the sun is 6° below the horizon (K).

## Charts (DGCA-SYL App A §1(c))

| Projection | Properties | Typical use |
|---|---|---|
| **Mercator** (normal, cylindrical) | Conformal; rhumb lines straight; great circles curve toward the pole; scale grows as sec(lat) | plotting, some en-route charts at low latitude |
| **Transverse Mercator** | Cylinder touches a central meridian; conformal; scale exact on the central meridian, grows with distance from it | topographic maps, UTM. India publishes coordinates in WGS-84 with UTM for grids (AIP-GEN2.1 §3.2). |
| **Oblique Mercator** | Cylinder tangent along a chosen great circle | route strips |
| **Lambert conformal conic** (two standard parallels) | Conformal; scale nearly constant between the parallels; a straight line ≈ great circle; convergence = Δlong × sin(parallel of origin) | ICAO 1:500,000 and 1:1,000,000 aeronautical charts, en-route charts |
| **Polar stereographic** | Conformal; straight line ≈ great circle near the pole | polar navigation |

More chart terms:
- **Scale**: representative fraction (1:500,000) or a graduated line. Chart length = earth distance × scale.
- **Relief**: contours, layer tints and spot heights; the highest point in each grid square is given (maximum elevation figure).
- **Aeronautical symbols**: per ICAO Annex 4 (K).
- **Grid navigation**: headings referenced to the grid lines.
  - Grid convergence (GC) relates grid north to true north.
  - With the TM projection used in the sim, γ ≈ Δλ·sin φ about the central meridian (derived).

## In the sim

- The world is one local TM projection centred at 18.75N 73.40E (tools/common.py:15-22), used for every region. Headings in the FDM and in the runway and ILS data (tools/09_runways.py:123, tools/14_ils.py:37) are grid headings.
- Grid convergence at the sim airports (derived):

  | Airport | γ |
  |---|---|
  | Mumbai | −0.17° |
  | Pune | +0.17° |
  | Goa | +0.11° |
  | Bengaluru | +0.98° |
  | Kochi | +0.53° |
  | Leh | +2.33° |

- The code comment "grid north == true north here" holds near the origin only. See FINDINGS.md F-05.
- TM scale error at Leh, about 0.18 % of distances (earlier derived figure), is negligible for flying.
- Time of day: the sim has time_h and sun elevation. Whether night VFR is restricted in lessons was not checked.
