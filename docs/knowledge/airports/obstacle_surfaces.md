# Obstacle limitation surfaces: old OLS, the new OFS/OES, OFZ, permitted-height formulas

Scope: the imaginary surfaces that limit object heights around a runway. Covers the current Annex 14 Chapter 4 (OLS, applicable until 20 Nov 2030), the new Chapter 4 (obstacle free and obstacle evaluation surfaces, from 21 Nov 2030), the OFZ, and how to compute a permitted height at a point.
Not covered: India's own height rules (india_height_rules.md), PAPI OPS (navaids_siting.md), obstacle marking and lighting.
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14 Vol I, 9th ed. July 2022, consolidated with Amendment 18 (adopted 28 Mar 2025). Chapter 4 exists in two versions: "applicable until 20 November 2030" (A14 pp. 4-1 to 4-11) and "applicable as of 21 November 2030" (A14 pp. 4-12 to 4-40). https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[CAR-D25]** DGCA India, draft amendment to CAR Sec 4 Ser B Pt I, Oct 2025 (secondary host): https://avantiscdnprodstorage.blob.core.windows.net/legalupdatedocs/47640/DGCA-issued-a-Draft-amendment-in-CAR-Section-4-Series-B-Part-I-Aerodrome-Design---Operations-October062025.pdf. It reproduces old Table 4-1 unchanged (CAR Chapter 4 "applicable until 20 November 2030") and adds the new Chapter 4 "applicable as of 21 November 2030". This confirms that the CAR follows A14 for Chapter 4.
- **[9137-6]** ICAO Doc 9137 Part 6, *Control of Obstacles*: https://www.bazl.admin.ch/dam/en/sd-web/Y4yWyrbQmZzX/icao_doc_9137_airportsevicesmanual-part6_en.pdf. A scanned PDF with no text layer; **not read**. Its guidance on the inner horizontal shape, the elevation datum and shielding is therefore **not found**.

## 1. Obstacle free zone (OFZ)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Definition | airspace above the inner approach, inner transitional and balked landing surfaces and the part of the strip bounded by them, penetrated only by low-mass, frangibly mounted objects needed for air navigation | precision approach runways | A14 §1.1 "Obstacle free zone" |
| Fixed objects | none above the inner approach, inner transitional or balked landing surface, except frangible objects that must be on the strip | | A14 §4.2.18 (old); §4.4.1–4.4.2 (new) |
| Mobile objects | none above those surfaces while the runway is used for landing | | A14 §4.2.18 (old); §4.4.3 (new) |
| Code 3–4 dimensions (CAT I/II/III) | inner approach 120 m wide, from 60 m before the threshold, 900 m long, 2 %; inner transitional 33.3 %; balked landing inner edge 120 m, 1800 m after the threshold (or the runway end if nearer), 10 % divergence, 3.33 %; all up to the inner horizontal surface (45 m) | old Table 4-1 | A14 Table 4-1 |
| OFZ lateral edge along the runway | inner transitional lower edge = the long sides of the inner approach surface extended, so ±60 m from the centreline for code 3–4 (±45 m for code 1–2 CAT I, inner approach 90 m wide) | derived from §4.1.18 and the inner approach width | A14 §4.1.18, Table 4-1 |
| Code F footnote e | inner approach and balked landing inner edge 140 m unless the aeroplane has digital go-around steering | | A14 Table 4-1 note e |

## 2. Old OLS (A14 Chapter 4, applicable until 20 Nov 2030; CAR the same)

Which surfaces apply: non-instrument and non-precision runways: conical, inner horizontal, approach, transitional (A14 §4.2.1, §4.2.7). CAT I: the same, plus recommended inner approach, inner transitional, balked landing (§4.2.13–4.2.14). CAT II/III: all seven (§4.2.15). Take-off runways: take-off climb (§4.2.22).

### Table 4-1, approach runways (A14 Table 4-1; CAR-D25 Table 4-1 identical)

| Surface / dimension | NI c1 | NI c2 | NI c3 | NI c4 | NPA c1,2 | NPA c3 | NPA c4 | CAT I c1,2 | CAT I c3,4 | CAT II/III c3,4 |
|---|---|---|---|---|---|---|---|---|---|---|
| Conical slope | 5 % | 5 % | 5 % | 5 % | 5 % | 5 % | 5 % | 5 % | 5 % | 5 % |
| Conical height (above inner horizontal) | 35 m | 55 m | 75 m | 100 m | 60 m | 75 m | 100 m | 60 m | 100 m | 100 m |
| Inner horizontal height | 45 m | 45 m | 45 m | 45 m | 45 m | 45 m | 45 m | 45 m | 45 m | 45 m |
| **Inner horizontal radius** | **2000 m** | **2500 m** | **4000 m** | **4000 m** | **3500 m** | **4000 m** | **4000 m** | **3500 m** | **4000 m** | **4000 m** |
| Inner approach width | – | – | – | – | – | – | – | 90 m | 120 m (e) | 120 m (e) |
| Inner approach: distance from threshold / length / slope | – | – | – | – | – | – | – | 60 m / 900 m / 2.5 % | 60 m / 900 m / 2 % | 60 m / 900 m / 2 % |
| Approach inner edge | 60 m | 80 m | 150 m | 150 m | 140 m | 280 m | 280 m | 140 m | 280 m | 280 m |
| Distance from threshold | 30 m | 60 m | 60 m | 60 m | 60 m | 60 m | 60 m | 60 m | 60 m | 60 m |
| Divergence (each side) | 10 % | 10 % | 10 % | 10 % | 15 % | 15 % | 15 % | 15 % | 15 % | 15 % |
| First section length / slope | 1600 m / 5 % | 2500 m / 4 % | 3000 m / 3.33 % | 3000 m / 2.5 % | 2500 m / 3.33 % | 3000 m / 2 % | 3000 m / 2 % | 3000 m / 2.5 % | 3000 m / 2 % | 3000 m / 2 % |
| Second section length / slope | – | – | – | – | – | 3600 m (b) / 2.5 % | 3600 m (b) / 2.5 % | 12 000 m / 3 % | 3600 m (b) / 2.5 % | 3600 m (b) / 2.5 % |
| Horizontal section / total length | – | – | – | – | – | 8400 m (b) / 15 000 m | 8400 m (b) / 15 000 m | – / 15 000 m | 8400 m (b) / 15 000 m | 8400 m (b) / 15 000 m |
| Transitional slope | 20 % | 20 % | 14.3 % | 14.3 % | 20 % | 14.3 % | 14.3 % | 14.3 % | 14.3 % | 14.3 % |
| Inner transitional slope | – | – | – | – | – | – | – | 40 % | 33.3 % | 33.3 % |
| Balked landing inner edge | – | – | – | – | – | – | – | 90 m | 120 m (e) | 120 m (e) |
| Balked landing distance from threshold | – | – | – | – | – | – | – | (c) end of strip | 1800 m (d) | 1800 m (d) |
| Balked landing divergence / slope | – | – | – | – | – | – | – | 10 % / 4 % | 10 % / 3.33 % | 10 % / 3.33 % |

Notes: (b) variable length, see §4.2.9 / 4.2.17 below. (c) distance to the end of the strip. (d) or the end of the runway, whichever is less. (e) 140 m for code F without digital go-around steering. All dimensions are horizontal unless stated.

### Table 4-2, take-off runways (A14 Table 4-2)

| Dimension | Code 1 | Code 2 | Code 3 or 4 |
|---|---|---|---|
| Inner edge length | 60 m | 80 m | 180 m |
| Distance from runway end (or clearway end, if the clearway is longer) | 30 m | 60 m | 60 m |
| Divergence (each side) | 10 % | 10 % | 12.5 % |
| Final width | 380 m | 580 m | 1200 m (1800 m if the track turns > 15° in IMC or at night) |
| Length | 1600 m | 2500 m | 15 000 m |
| Slope | 5 % | 4 % | 2 % |

| Rule | Value | Source ref |
|---|---|---|
| Approach horizontal beyond | where the 2.5 % slope meets 150 m above the threshold, or the top of the object governing OCA/H, whichever is higher | A14 §4.2.9 (NPA), §4.2.17 (precision) |
| Take-off climb slope reduction | keep protection up to 300 m height if a reduced slope is used | A14 §4.2.24 |
| If nothing reaches 2 % | preserve the existing free surface down to 1.6 % (1:62.5) | A14 §4.2.26 |
| New objects above approach or transitional | not permitted unless shielded by an existing immovable object | A14 §4.2.3, §4.2.19; NPA: approach within 3000 m of the inner edge, §4.2.10 |
| New objects above conical or inner horizontal | not permitted (Recommendation), unless shielded or an aeronautical study shows no safety effect | A14 §4.2.4, §4.2.11, §4.2.20 |
| Outside all surfaces | objects ≥ **150 m** above ground are obstacles unless a study shows otherwise | A14 §4.3.2 (old) |
| Inside inner horizontal and conical | anything the authority finds hazardous after study is an obstacle | A14 §4.4.2 (old) |

### Geometry rules needed to build the surfaces

| Surface | Rule | Source ref |
|---|---|---|
| Conical | lower edge = periphery of the inner horizontal; upper edge at the conical height above the inner horizontal; slope measured perpendicular to the periphery | A14 §4.1.1–4.1.3 |
| Inner horizontal | radius measured from "a reference point or points"; shape need not be circular; height above an elevation datum "established for such purpose" | A14 §4.1.4–4.1.6 (guidance in 9137-6: **not read**) |
| Approach | inner edge at the threshold-midpoint elevation; slope measured in the vertical plane containing the centreline | A14 §4.1.8–4.1.10 |
| Transitional | lower edge runs down the side of the approach surface to its inner edge, then along the strip parallel to the centreline; elevation along the strip = elevation of the nearest point on the centreline; upper edge in the inner horizontal plane; slope measured at right angles to the centreline | A14 §4.1.13–4.1.16 |
| Inner transitional | lower edge from the outer end of the inner approach, down its side, along the strip parallel to the centreline to the balked landing inner edge, then up the balked landing side to the inner horizontal | A14 §4.1.17–4.1.20 |
| Balked landing | inner edge at the runway centreline elevation at that point | A14 §4.1.21–4.1.24 |
| Take-off climb | inner edge elevation = highest point on the extended centreline between the runway end and the inner edge (or the clearway ground) | A14 §4.1.25–4.1.28 |

## 3. Permitted height = f(position), old OLS

Notation: x = distance along the extended centreline measured outward from the surface's inner edge (m); y = perpendicular distance from the (extended) centreline (m); z_thr = threshold-midpoint elevation; z_cl = elevation of the nearest centreline point; z_dat = inner horizontal datum (its definition is **not found**: 9137-6 not read). Heights are above mean sea level. The permitted height at a point is the **lowest** of all surfaces that lie over it. These formulas are derived from the A14 definitions and Table 4-1/4-2 values; the arithmetic is ours.

| Surface | Formula | Valid where | Worked example: code 4 precision CAT I |
|---|---|---|---|
| Approach | h = z_thr + s1·x (x ≤ L1); h = z_thr + s1·L1 + s2·(x − L1) (second section); then flat at the §4.2.17 height | \|y\| ≤ W0/2 + div·x | W0 = 280 m, div 15 %, s1 2 %, L1 3000 m → 60 m at x = 3000 m; s2 2.5 % → 150 m at x = 6600 m; flat to x = 15 000 m; half-width at the end 140 + 0.15 × 15 000 = 2390 m |
| Transitional, beside the strip | h = z_cl + t·(\|y\| − y0), up to z_dat + 45 m | y0 = half the approach inner-edge length; the lower edge continues from the inner-edge corner "along the length of the strip parallel to the centreline" (§4.1.14). For most Table 4-1 columns y0 equals the strip half-width (e.g. 280/2 = 140 m). Non-instrument code 3 is the exception since Amdt 18: 150/2 = 75 m, but the strip is 55 m | t = 14.3 %, y0 = 140 m → 45 m above the runway reached at \|y\| ≈ 140 + 45/0.143 ≈ 455 m |
| Transitional, beside the approach | h = approach height at the edge point + t·(lateral distance outward from the approach edge) | outside the approach sides | — |
| Inner horizontal | h = z_dat + 45 m | within R of the reference point(s) | R = 4000 m |
| Conical | h = z_dat + 45 m + 0.05·r, up to z_dat + 45 m + Hc | r = distance outward from the inner horizontal periphery | Hc = 100 m → outer edge 145 m above datum at r = 2000 m, i.e. 6000 m from the reference point(s) |
| Inner approach (OFZ) | h = z_thr + s·x | \|y\| ≤ 60 m, 0 ≤ x ≤ 900 m from 60 m before the threshold | s = 2 % → 18 m at the outer end |
| Inner transitional (OFZ) | h = z_cl + 0.333·(\|y\| − 60 m), up to z_dat + 45 m | beside the runway between the threshold area and the balked landing inner edge | 45 m reached at \|y\| ≈ 60 + 135 = 195 m |
| Balked landing (OFZ) | h = z_cl(at the inner edge) + 0.0333·x | \|y\| ≤ 60 + 0.10·x; x from 1800 m after the threshold (or the runway end) | — |
| Take-off climb, code 3–4 | h = z_te + 0.02·x | \|y\| ≤ 90 + 0.125·x up to 600 m (reached at x = 4080 m); x from 60 m beyond the runway or clearway end, to 15 000 m | 300 m at x = 15 000 m |

## 4. New Chapter 4 (Amendment 18): OFS and OES, applicable from 21 Nov 2030

| Item | Value | Source ref |
|---|---|---|
| Concept | OLS = obstacle free surfaces (OFS, must be kept clear) + obstacle evaluation surfaces (OES, a penetration needs an aeronautical study) | A14 Ch 4 (new) Note 1; §4.4.8 |
| Obstacle-growth process | States shall establish one, for fixed and mobile obstacles | A14 §4.1.1 (new) |
| Classification | by ADG (I, IIA, IIB, IIC, III, IV, V; see runways_strips.md §1), not by code number | A14 §1.8, Tables 4-1 to 4-15 (new) |
| OFS required, NI or NPA runway | approach, transitional, inner approach, inner transitional | A14 §4.5.1.1 |
| OFS required, precision runway | the same + balked landing | A14 §4.5.1.2 |
| OES required | horizontal (circling or visual circuits); straight-in instrument approach surface; precision approach surface; instrument departure surface; take-off climb surface; or a specific OES for each operation | A14 §4.5.2.1 |
| New objects above approach or transitional OFS | not permitted; existing ones need an aeronautical study | A14 §4.4.4–4.4.7 (new) |
| Outside all surfaces | objects ≥ **100 m** above ground are obstacles unless a study shows otherwise | A14 §4.6.1 (new) |
| Approach slope adjustment | raise for approach angles > 3°; must lower for angles < 3° or to match a lower PAPI OPS; change the length to reach the same height | A14 §4.2.1.6–4.2.1.10 |
| OCH > 150 m | approach length ≥ table value or long enough to reach the OCH | A14 §4.2.1.11 |

### New approach OFS (A14 new Tables 4-1, 4-2)

| Dimension | ADG I | IIA–IIB | IIC | III | IV | V |
|---|---|---|---|---|---|---|
| Non-instrument: distance from threshold | 30 m | 60 m | 60 m | 60 m | 60 m | 60 m |
| Non-instrument: inner edge | 60 m (80 m if runway 23–30 m wide; 100 m if > 30 m) | 80 m (100 m if 30–45 m; 110 m if > 45 m) | 100 m (110 m if > 45 m) | 125 m | 135 m | 150 m |
| Non-instrument: divergence / length / slope | 10 % / 1600 m / 5 % | 10 % / 2500 m / 4 % | 10 % / 2500 m / 3.33 % | 10 % / 2500 m / 3.33 % | same | same |
| Instrument: distance / divergence / length / slope | 60 m / 10 % / 4500 m / 3.33 % (all ADGs) | | | | | |
| Instrument: inner edge | 110 m (125 m if runway > 30 m) | 125 m (140 m if > 30 m) | 155 m (140 m if ≤ 30 m) | 175 m | 185 m | 200 m |

### New transitional, inner approach, inner transitional, balked landing (A14 new §4.2.2–4.2.5, Tables 4-3 to 4-9)

| Item | ADG I | IIA–IIB | IIC | III | IV | V |
|---|---|---|---|---|---|---|
| Transitional | lower edge along the approach sides, then parallel to the centreline at "a specified distance" to the strip end; upper edge 60 m above the highest threshold; slope ≤ 20 %, measured perpendicular (§4.2.2.2–4.2.2.5). **The specified lateral distance is not tabulated (not found)** | | | | | |
| Inner approach, non-instrument: width / length | 60 m / 900 m | 80 m / 1125 m | 100 m / 1350 m | 110 m / 1350 m | 120 m / 1350 m | 120 m (a) / 1350 m |
| Inner approach, NPA: width / length | 80 / 1350 m | 80 / 1350 m | 120 / 1350 m | 120 / 1350 m | 120 / 1350 m | 120 / 1350 m |
| Inner approach, precision: width / length | 90 / 1350 m | 90 / 1350 m | 120 / 1350 m | 120 / 1350 m | 120 / 1350 m | 120 / 1350 m |
| Inner approach slope | = approach slope; lengthen to protect 45 m if the slope is reduced (§4.2.3.7) | | | | | |
| Inner transitional NI: vertical part height | 6 m | 6 m | 8.4 m | 10 m | 5 m | 5 m |
| Inner transitional NPA: vertical part height | 6 m | 6 m | 5 m | 5 m | 5 m | 5 m |
| Inner transitional slope (inclined part; precision) | 40 % | 40 % | 33.3 % | 33.3 % | 33.3 % | 33.3 % |
| Balked landing: start | end of strip | end of strip | 1800 m or runway end | same | same | same |
| Balked landing: inner edge / divergence / slope / top | 90 m / 10 % / 5 % / 60 m | 90 m / 10 % / 4 % / 60 m | 120 m / 10 % / 3.33 % / 60 m | 120 m / same | 120 m / same | 120 m (c) / same |

(a), (c): 140 m for code F aircraft without digital go-around steering. Source: A14 new Tables 4-3 to 4-9.

### New OES (A14 new §4.3, Tables 4-10 to 4-15)

| Surface | Dimensions | Source ref |
|---|---|---|
| Horizontal | radius 3350 m (ADG I–IIA) / 5350 m (IIB) / 10 750 m (IIC–V); height 45 / 60 / 90 m above **aerodrome elevation**; arcs centred on the thresholds joined by tangents; several heights kept where several ADGs use the runway | §4.3.2, Table 4-10 |
| Straight-in instrument (non-precision) | lower part = the ADG I horizontal at 45 m; upper part at 60 m, a rectangle 7410 m wide with long sides 5350 m from the thresholds | §4.3.3, Table 4-11 |
| Precision: approach component | starts 60 m before the threshold; inner edge 300 m; 3000 m at 15 % divergence and 2 %, then 9600 m at 15 % and 2.5 % | §4.3.4, Table 4-12 |
| Precision: missed approach component | starts 900 m after the threshold; inner edge 300 m; 1800 m at 17.48 % and 2.5 %, then 10 200 m at 25 % and 2.5 % | Table 4-12 |
| Precision: transitional / lower | 14.3 % up to 300 m above the threshold; lower component at threshold elevation | Table 4-12, §4.3.4.9–4.3.4.12 |
| Instrument departure | inner edge 300 m wide at the end of TODA, 5 m above the centreline; 2.5 %; 3500 m at 26.8 % divergence, then 8300 m at 57.8 % | §4.3.5, Table 4-13 |
| Take-off climb, MTOM ≤ 5700 kg (ADG I / IIA–IIB) | 30 / 60 m beyond the runway end; inner edge 60 / 80 m; 10 %; final width 380 / 580 m; length 1600 / 2500 m; slope 5 / 4 % | §4.3.6.6, Table 4-14 |
| Take-off climb, MTOM > 5700 kg (I / IIA–IIB / IIC / III / IV / V) | starts at the end of TODA; inner edge 144 / 156 / 156 / 172 / 180 / 180 m; 12.5 %; final width 1800 m; length 10 000 m; slope 5 / 4 / 2 / 2 / 2 / 2 % (may go down to 1.6 %, §4.3.6.9) | §4.3.6.7, Table 4-15 |

## Disagreements and changes, old vs new

| Item | Old (until 20 Nov 2030) | New (from 21 Nov 2030) |
|---|---|---|
| Basis | code number + approach type | ADG + approach type |
| Height for "obstacle" outside surfaces | 150 m (§4.3.2) | 100 m (§4.6.1) |
| Wide area surface | inner horizontal 45 m, radius ≤ 4000 m, plus conical up to 145 m | horizontal OES 45 / 60 / 90 m, radius up to 10 750 m; no conical |
| Inner approach length | 900 m | 900–1350 m |
| Transitional | up to the inner horizontal (45 m) | up to 60 m above the highest threshold |
| Code 3–4 take-off climb | 180 m inner edge, 1200 m final width, 15 000 m long, 2 % | 144–180 m inner edge, 1800 m final width, 10 000 m long, 2 % |
| Balked landing, ADG I–IIB | 4 % (CAT I code 1–2) | 5 % / 4 % |
| Force | old: approach and transitional limits are Standards; conical and inner horizontal are Recommendations | new: OFS limits are Standards (§4.4.1–4.4.4); OES must be established (§4.3.1.1, §4.5.2.1), their dimensions are Recommendations (e.g. §4.3.2.4), and a penetration is allowed only after an aeronautical study (§4.4.8) |
| India | CAR-D25 carries both versions with the same dates | |
| FAA FAR Part 77 / AC 150/5300-13B | **not checked** | |
