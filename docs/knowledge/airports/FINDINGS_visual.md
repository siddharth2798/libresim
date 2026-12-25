# Airport audit (part 2): lights, markings, objects, obstacles and trees

Part 1 (FINDINGS.md) has the severity scale, the ranking and runway geometry. Real values: eAIP AD 2.14/2.15/2.10 of
AIRAC 29-10-2026 (eaip_*.md); rules: the topic files named per entry. The sim derives its visual aids from two facts
only, ILS present and runway length (game/world/airport_lights.gd:42), not from the AIP; most entries below follow
from that. Since 2026-12-21 the AD 2.14/2.15 facts in tools/ref/aerodromes_aip.json drive them (each entry's
**Fixed** note); the two-fact rule remains only for runways without AIP facts.

## V1. Approach lighting type and length — Noticeable at night

- Where (read): game/world/approach_lights.gd:4–6, 10–12: every ILS end gets a 900 m system with red side-row
  barrettes over the inner 270 m (:45, a CAT II/III pattern, A14 §5.3.4.22) and sequenced flashers; every other end
  of a runway ≥1200 m gets a 420 m simple system; shorter runways none.
- Real (AD 2.14) vs sim, per end. Correct: VABB 27 CAT II 900, VABB 32 SALS 420, VANM 08/26 CAT II 900, VAKP 07
  SALS 420, VAPO 10 SALS 420, VOBM 08 SALS 420, VOGA 10 SALS 420, VOML 06 SALS 420.
  Length wrong: VABB 14 CAT I 740 m (sim 900), VABB 09 CAT I 540 m (900), VAPO 28 CAT II 750 m (900), VAKP 25 SALS
  300 m (420), VOKN 07 SALS 300 m (420), VOKN 25 SALS 420 m (900 precision), VOSR 09 SALS 420 m (900), VOBM 26
  abridged 180 m (900), VOCL 10 and 28 abridged SALS 150 m (900), VOGO 08 CAT II 330 m and 26 CAT I 300 m (900),
  VOSH both NIL (900, simulated ILS), VILH both NIL (sim 420 on both ends of both long runways), VAJJ NIL (none: ok).
  Pattern wrong (CAT I system drawn with CAT II red side rows): VABB 14 and 09, VOCI 09 and 27, VOGA 28, VOSR 27,
  VOML 24 (AIP text "SALS CAT I 420 914 M" is ambiguous), and the ends above.
- Rule: A14 §5.3.4.10 CAT I 900 m "where possible", crossbar at 300 m, no side rows; side rows only CAT II/III
  (approach_lighting_papi.md §2–3).
- Test: per eAIP end, approach-light length within 30 m of AD 2.14 and side rows only on ends the AIP calls CAT II.
- **Fixed 2026-12-21**: AD 2.14 `approach` (cat2, cat1, sals, none) and `approach_m` per end in
  tools/ref/aerodromes_aip.json, through runways.json to ApproachLights.kind; side rows and the 150 m crossbar only on
  CAT II; flashers from the system's end to 330 m; a closing barrette at the system's end. VOML 24 read as CAT I 900.
  Ends without facts keep the old rule (ILS: CAT I 900 m, ≥1200 m: SALS 420 m). Tests: test_aip_lights.gd
  test_approach_type_and_length, test_aip_runway_data.gd test_lights_and_aerodrome_facts_match_the_eaip.

## V2. PAPI side, angle and distance — Noticeable

- Where (read): game/world/papi.gd:10–12 (angles, 9 m spacing, 15 m gap: correct), :47 distance = glide path antenna
  distance from the paved end, else min(300 m, L/4); :50 always on the LEFT; every runway ≥800 m (:41) gets one at
  3.0°.
- Real (AD 2.14): RIGHT side at VABB 09, VAPO 10 and 28, VOGA 28; BOTH sides at VOGO; VILH 07 "BOTH RIGHT"; NONE at
  VILH 25, VOSH, VAJJ. Angles: VABB 32 3.26°, VOCL 28 3.20°, VOGO 26 3.10°, all others 3.00°. Distance from the
  threshold: VABB 14 410 m, 32 387 m, 09 475 m, 27 408 m (AD 2.14 remarks). Measured: with R1 the sim's VABB 27 PAPI
  stands 183 m BEFORE the real threshold, about 591 m from the real unit.
- Rule: A14 §5.3.5.24 left side unless impracticable; with an ILS the PAPI is placed so its on-slope signal matches
  the ILS glide path (navaids_siting.md, PAPI with ILS, D1).
- Measured (read): on every ILS runway of 2400 m or more the sim paints the aiming point 400 m from the paved end
  (runway_markings.gd:42–45, by length) while its PAPI and glide path antenna stand 300 m from it; A14 §5.2.5.3 starts the
  aiming point at the visual slope indicator's origin (markings.md §5.2), so the two disagree by about 100 m.
- Test: PAPI side, angle and distance from the AIP threshold (±15 m) for the VABB ends; no PAPI where AD 2.14 is NIL;
  aiming point start within 15 m of the PAPI distance.
- **Fixed 2026-12-21**: `papi` side (left, right, both, none), `papi_deg` (unit settings shift with it) and, for the
  VABB ends, `papi_m` from the AD 2.14 remarks (Papi.distance: AIP distance, else the glide path antenna, else
  min(300 m, LDA/4)). The aiming point and the TDZ marking pairs follow the PAPI distance (or the glide path antenna)
  on that end. Tests: test_aip_lights.gd test_papi_side_slope_and_distance and
  test_aiming_point_at_the_papi_and_light_fittings.

## V3. Runways lit that are unlit or partly lit in reality — Noticeable at night

- Where (read): game/world/airport_lights.gd:46–47 lights every non-"IN-" runway ≥600 m.
- Real: VAJJ AD 2.14 NIL for all four ends (the sim lights 08/26 and 16/34 fully and builds a beacon, AD 2.15 has
  none); VOSH AD 2.14 NIL for everything (sim: edge, centreline, TDZ, 900 m approach lights, PAPI); VILH: MAFLS edge
  lights on RWY 07 over the first 2134 m, PAPI on 07, RWY 25 NIL (sim: full lighting on 07R/25L and 07L/25R).
- Test: no runway lights where AD 2.14 is NIL.
- **Fixed 2026-12-21**: VAJJ (all four ends) and VOSH are NIL in tools/ref/aerodromes_aip.json; RunwayInfo.dark
  leaves such runways unlit (no edge, approach, PAPI, TDZ or centreline lights). VAJJ has no beacon (AD 2.15); VOSH
  keeps its tower beacon. The handbook points night practice to VABB or VAPO. Juhu lessons and challenges are all by
  day (09:00 to 10:00). Test: test_aip_lights.gd test_unlit_runway_and_beacons.

## V4. Centreline lights — Minor

- Where (read): runway_light_layout.gd:17 CENTRE_SPACING 15 m; airport_lights.gd:42 centreline on ILS or L≥2000 m.
- Real: 15 m at VABB 14/32, VAPO, VOGO; 30 m at VABB 09/27, VANM, VOCI, VOCL, VOGA, VOKN, VOML (A14 §5.3.12.5 allows
  either); none at VAKP, VOBM, VOSR (the sim adds them at VOBM and VOSR). Colour coding (white, alternate red/white
  900–300 m, red last 300 m): correct (A14 §5.3.12.7, matches AD 2.14 VABB remarks).
- **Fixed 2026-12-21**: `centre_m` (15 or 30) and `centreline: false` per end; the light layout and the runway
  shader's inset fittings (uniform `cl_spacing`) use the same spacing. Test: test_aip_lights.gd
  test_centreline_tdz_wing_bars.

## V5. Touchdown-zone lights — Minor

- Where (read): runway_light_layout.gd:108–118 on every ILS end.
- Real TDZ lights: VABB 27, VANM 08/26, VAPO 28, VOCI 27, VOCL 10/28, VOGO 08. Extra in the sim: VABB 09 and 14,
  VOBM 26, VOCI 09, VOGA 28, VOGO 26, VOKN 25, VOML 24, VOSR 09/27, VOSH 08/26.
- Gauge: inner lights at 9 m (:118), 18 m apart, also on VABB 09/27 (60 m wide) where the sim paints the TDZ
  marking 22.5 m apart (runway_markings.gd inner 11.25 m); A14 §5.3.13.2 wants the light gauge equal to the marking
  gauge. Cosmetic.
- **Fixed 2026-12-21**: `tdz` per end from AD 2.14 (lights only where the AIP lists them; the shader's TDZ fittings
  follow); light gauge 11.25 m on runways 55 m wide or more, as the marking. Still open: the TDZ marking rule (A14
  wants it on non-precision code 3–4 runways too; the sim paints it on ILS ends only). **TDZ marking fixed 2026-12-21**:
  paint at every ILS end and on every runway of 1200 m or more (A14 5.2.6.2, `RunwayMarkings.TDZ_CODE3_M`); the lights
  still follow AD 2.14, else the ILS ends. Test: test_ils_real.gd (code 4 without ILS painted, 1000 m bare). Not viewed
  in a window: the paint path is the one ILS ends already use, only more ends get the bits.

## V6. Displaced-threshold lights and markings — Noticeable (part of R1)

- Real: VABB edge lights red over 400/198/140/483 m before THR 14/32/09/27 (AD 2.14 remarks); threshold bars at the
  displaced thresholds. Sim: white edge lights and the threshold bar at the paved end.
- Markings (read, runway_markings.gd): no displaced-threshold arrows or transverse stripe (A14 §5.2.4.8, §5.2.4.6),
  no pre-threshold chevrons (A14 §7.3.1: recommended where >60 m before the threshold is unfit for normal use; e.g.
  VILH 25 367 m stopway, VAPO stopways 267/250 m, VOML 122 m), no red stopway lights (A14 §5.3.16).
- Aiming point and TDZ marking placed by runway length, not LDA (runway_markings.gd): follows R1. TDZ marking only on
  ILS ends; A14 requires it on precision runways code 2–4 and recommends it on non-precision code 3–4 (markings.md).
- **Mostly fixed 2026-12-21 with R1** (FINDINGS.md): edge lights red toward the approach over the displaced part,
  green threshold and wing bars at the displaced threshold, red end bar at the runway extremity; arrows and the
  transverse stripe; yellow chevrons over 60 m or more of stopway (VAPO, VOGO); aiming point and TDZ by LDA; PAPI,
  approach and TDZ lights from the threshold. Still open: red stopway lights (A14 §5.3.16), the TDZ marking rule
  (still ILS ends only). V3 for Leh is done through the AD 2.14 `lights` facts; VAJJ and VOSH NIL would be the same
  few lines of tools/ref/aerodromes_aip.json (not done: Juhu would go dark for night practice).
- **Red stopway lights fixed 2026-12-21**: `stopway: true` on the ends whose AD 2.14 lists stopway lights (VAPO 10
  and 28): red lights along both edges every 60 m or less and a row across the paved end, seen only when rolling
  toward that end (A14 §5.3.16). Test: test_aip_lights.gd test_red_stopway_lights. VAJJ and VOSH are now dark (V3).

## V7. Wing bars — Cosmetic

- Where (read): runway_light_layout.gd:90 first wing-bar light at half-width + 4 m; edge lights at half-width +
  1.5 m (:57). A14 §5.3.10.8: the innermost wing-bar light is in the edge-light line (lighting.md). Wing bars on ILS
  or ≥1800 m runways; real VABB 09 "N/A" wing bars.
- **Fixed 2026-12-21**: innermost wing-bar light in the edge-light line (half-width + 1.5 m), then every 2.5 m out;
  `wing: false` on VABB 09 and VOML 06/24, `wing: true` where the AIP lists them on a short runway (VOGO).

## V8. Aerodrome beacon — Cosmetic

- Where (read): airport_beacon.gd:3, 8: white and green, 24 flashes/min total, 32 m mast, at every lit airport.
- Real (AD 2.15): VABB 20/min on the new ATC tower; VAKP 30; VAPO 24; VOBM one every 2 s (30/min); VOCI 15 rpm;
  VOCL 26; VOGA 24; VOGO 32/min (above the A14 §5.3.3.6 range of 20–30: the airport's value, not a sim error); VOKN
  20–30; VOML 28; VOSR WHITE only, 24/min (A14 §5.3.3.6 allows white only); VILH 24 white/green on the tower; VOSH
  on the ATC tower; VAJJ none (sim builds one, V3).
- **Fixed 2026-12-21**: aerodrome `beacon` {fpm, colours} in tools/ref/aerodromes_aip.json (runways.json
  "aerodromes"); the beacon turns at fpm / 2 (two lamps; per-light rate in the light buffer, shader default 12 rpm);
  white-only at VOSR; none at VAJJ; VOSH's is built although its runway is dark. Test: test_aip_lights.gd
  test_unlit_runway_and_beacons.

## V9. Landing direction indicators and wind direction indicators — Minor

- Real (AD 2.15): a landing T at VAKP, VAPO, VOBM, VOCI (1950 m from THR 09, 100 m north, lit), VOCL, VOGA, VOGO,
  VOKN, VOML, VOSR, VILH, VOSH. Sim: none (grep game/world).
- Wind direction indicators (airport_ops.gd:106–113): 6 m pole, cone 3.6 m long, 0.9 m mouth, orange: matches A14
  §5.1.1 (airport_objects.md). Not lit; real illuminated WDIs at VOCI (09 and 27), VOGA, VOGO, and A14 §5.1.1 wants
  at least one lit at night-use aerodromes. Measured: VOSH, VAAV, VA1M have no windsock in the sim (A14 §5.1.1: every
  aerodrome has at least one).
- **Fixed 2026-12-21**: a landing T (white, 4 m arms, five white outline lights when lit; world/landing_t.gd) where
  AD 2.15 gives its position: VOCI (1950 m from THR 09, 100 m north), VOCL (225 m 315° from the ARP), VAKP (410 m from
  THR 07, 193 m off; the side is a guess). The other AIP Ts have no position and are not drawn. Floodlit windsocks
  at VOCI, VOGA, VOGO (`wdi_lit`). Windsocks added where OSM maps none (tools/airport/windsock_fill.py, 300 m in from
  the longest runway's end, 120 m off on the side away from the taxiways; 50 m off under 1200 m): IN-0404, VA1M,
  VAAV, IN-0224, VOSH. Tests: test_aip_lights.gd test_landing_t, tools/test_windsock_fill.py, and the windsock check in
  test_aip_runway_data.gd.
- **Fixed 2026-12-24 (the Ts without a position)**: all 13 Ts of AD 2.15 now have a site. VOML's position is published after
  all (AD 2.10, "Landing-T Top", 125727.2N 0745321.8E). VAPO, VOBM, VOGA, VOGO, VOKN, VOSR, VOSH, VILH and VANM (its AD 2.15
  lists one too, north of RWY 08/26 between TWY S6 and S8) are ESTIMATED: `at` with `est` in tools/ref/aerodromes_aip.json,
  `est` quoting the AIP's words and saying how they were read. Rule: the side and neighbours the words name (VOGO 340 m
  south of the runway edge abeam the ATC building, VOSR 518 m from the ARP, VOGA between RWY and TWY A at A3/A4), else
  beside the windsock (VILH, VOSH); outside the strip (140 m from the centreline), 40 m or more from taxiway centrelines
  and stands, 10 m from buildings, off the aprons. Weakest: VILH (the sim has no tower position), VOSH (the AIP says only
  "Available"), VOKN (OSM names no taxiway; which link is A4 is inferred). VILH's T is lit ("No LGT" was replaced by
  "Lighted" in AMDT 06-2026). VOSH's stands beside its dark runway. Tests: test_aip_runway_data.gd (every T has a site clear
  of strip, taxiways and stands), test_aip_lights.gd test_obstacle_lights (VOSH), tools/test_aip_obstacles.py.

## V10. Generated buildings pierce the obstacle surfaces — Minor overall, Noticeable for a few in approach paths

- Measured (scan_buildings.py, xcheck.py; old Table 4-1/4-2 surfaces per runway: precision CAT I on ILS ends,
  non-precision on other ICAO runways ≥1200 m, else non-instrument; inner horizontal 45 m above the AD 2.2 elevation
  inside 4000 m of the runway segment; thresholds at the sim's paved ends). Counts exclude buildings standing on
  ground that is itself above the surface.

| Airport | buildings under a surface | piercing (ground below) | by >10 m | by >30 m | >10 m with an AD 2.10 obstacle within 60 m | >10 m with a generated "tower" height |
|---|---|---|---|---|---|---|
| VABB | 47 907 | 2 366 | 1 101 | 144 | 129 | 114 of 972 |
| VAJJ | 11 680 | 476 | 146 | 42 | 51 | 39 of 95 |
| VANM | 24 658 | 179 | 111 | 38 | 19 | 65 of 92 |
| VAPO | 73 468 | 210 | 80 | 23 | 0 | 44 of 80 |
| VOGO | 4 467 | 305 | 71 | 2 | 10 | 0 of 61 (12–14-floor "apartment" heights) |
| VOCI | 22 795 | 27 | 7 | 2 | 0 | 0 of 7 |
| VOCC (no eAIP) | 75 655 | 403 | 90 | 2 | — | not checked |
| VILH | 4 739 | 92 | 19 | 5 | 0 | 0 of 19 (43 m blocks 1.2 km north) |
| VARG, VAKP, VAAV, VOCL, VA1M | — | 33, 11, 4, 7, 2 | 15, 2, 2, 0, 0 | 1, 0, 0, 0, 0 | — | — |
| VOBM, VOGA, VOKN, VOML, VOSH, VOSR | — | 0, 0, 1, 1, 0, 0 | 0 | 0 | — | — |

- Worst cases (sim building top, position, surface, amount): VABB a 112 m block at 19.09133N 72.88312E, 262 m
  outside the 27 end and 270 m off the centreline, 106 m through the transitional surface; VABB 100 m blocks at
  19.10174N 72.85287E, 576 m before the 14 end, 60 m off the centreline, 95 m through the approach surface; VAJJ a
  90 m block at 19.10085N 72.84739E, 953 m before the 26 end, 27 m off the centreline, 68 m through; VANM a 90 m
  block at 18.97711N 73.03062E, 1.9 km before the 08 end; VOCI a 40 m block at 10.14880N 76.38349E, 175 m before the
  09 end, 188 m off, 37 m through the transitional; VOGO a 40 m block at 15.38815N 73.85964E, 1.16 km before the 26
  end, 37 m through the approach.
- Reading: real airports have penetrations too (VABB AD 2.10 lists 1 101 obstacles; Bombay HC 2022: 137 obstacles in
  the 2010 survey, india_height_rules.md), and Pune has real tall towers; so the count alone is not an error. The
  untagged-height buildings whose wall height equals the class rule (tools/building/classes.py:175–205 with
  tools/ref/building_classes.json "tower" 15–38 floors × 3.15 m + 2 m, "apartment" 4–14 floors × 3 m + 1 m) are
  invented heights; inside an approach surface within 3 km, A14 §6.1.1.6 would require them marked and lit, and
  GSR 751 NOCs would not have allowed most of them (india_height_rules.md). Whether the worst cases above carry an
  OSM height tag was not determined (the Overpass server refused the query).
- Test: no building with a class-rule (untagged) height pierces an approach or transitional surface of an eAIP
  runway (cap generated heights by the surface during the build).
- **Fixed 2026-12-21**: tools/10_buildings.py caps class-rule (untagged) wall heights at the runways' approach and
  transitional surfaces less 2 m for the roof, never below 3 m (tools/building/ols.py: code 3–4 instrument numbers
  for runways of 1200 m or more from the AIP landing thresholds, code 2 otherwise; IN-xxxx strips left out; inner
  horizontal not applied, so city towers 4 km out keep their heights). OSM-tagged heights, terminals, landmarks and
  building:part volumes are not changed. Audit before the cap (generated heights through a surface on lower ground):
  VABB 723 (297 by more than 10 m, worst 107 m), VOCC 302, VOGO 199, VAJJ 84, VANM 27, VILH 21, VOCI 16, VAPO 14,
  VAKP 3, VARG 2, VAAV, VA1M, VOML, VOCL 1 each. After: only one-storey stubs on ground within 5 m of the surface (VOCC
  49, VOGO 28, VILH 7, VAPO 7, VABB 3, VARG 1). Test: tools/test_ols.py.

## V11. Real obstacles in AD 2.10 that the sim lacks or makes too low — Minor

- Measured (obstacles.py: AD 2.10 position and top vs the tallest sim building within 20 m, else the sim ground):
  sim ≥10 m too low at VABB 291 of 1 101, VAJJ 88/269, VAKP 57/101, VANM 251/328, VAPO 11/14, VOBM 11/42, VOCL
  45/102, VOGA 7/16, VOGO 41/265, VOKN 19/26, VOML 83/239, VOSR 73/161, VOSH 9/9, VOCI 1/1, VILH 1/1. Sim ≥10 m too
  high: VABB 155, VAJJ 36, VOGO 12.
- Largest: VOCI building 234.8 ft (71.6 m AMSL) at 100706.4N 0762422.5E, sim 29.4 m; VAPO antennas 676 and 669 m
  AMSL, sim about 80 m lower (communication masts are not extracted: tools/04_osm_extract.py:9 lists chimneys, tanks,
  silos, cooling and water towers only); VOKN antennas 515–520 m, sim ground 494 m; VOGO stack 127.7 m, sim 68.4 m;
  VOML stack 302.1 m, sim 154.0 m (structures/*.bin was not read, so a chimney may exist there); natural high points
  45–104 m above the sim terrain at VAKP, VAPO, VILH (3288 vs 3219 m), VOSH (DEM at 30 m smooths peaks).
- Trees in AD 2.10: VABB 384 trees, median 11.3 m above the sim ground (max 26.2 m); VOML 115, median 11.0 m.
- No obstacle lights anywhere in the world (grep game/world: only vehicle beacons), although A14 §6.1.1.6 requires
  them on objects through the approach (first 3 km) and transitional surfaces at night-use runways
  (obstacle_marking_lighting.md).
- Still open (2026-12-21): masts are not extracted and no obstacle lights are built. Next step: place the AD 2.10
  antennas, stacks and buildings with tops from the AIP (a committed extract like aerodromes_aip.json) and give the
  ones through a surface red obstacle lights in the airport's light set.

- 2026-12-21, second look: still open, now as its own task (needs an AD 2.10 extract in tools/ref, a build step, one merged
  mesh and one light set per airport, and visual checks on every preset).
- **Fixed 2026-12-24**: tools/aip_obstacles.py writes the committed extract tools/ref/obstacles_aip.json (AIRAC 29-10-2026,
  3,723 rows at 15 aerodromes; the first count above missed VABB's rows in "FEET"). Trees, natural high points, traffic and
  small fittings are left out and counted there: the sim grows its own trees and the ground is the DEM's. Step 10
  (tools/building/aip_tops.py) puts them into the building tiles, so they add no draw calls and have collision: the building
  under an AIP point takes the published roof, one within 8 m is raised, a missing one of 10 m or more becomes a plain block;
  masts, pylons, poles, stacks and tanks are built (mast_mesh.py). OSM-tagged heights stay, unless the published roof inside
  that outline is 10 m or more higher; landmarks and terminals are never changed. Published: position, top, lit, marked.
  Estimated: block plans (12 to 24 m), mast and pylon widths, a roof under a rod with no roof height (3 m below the top).
- Sim 10 m or more too low (published top against the highest .col volume within 8 m of the point, 20 m where the AIP gives
  whole seconds, else the ground; same script before and after):

| | VABB | VAJJ | VANM | VAPO | VAKP | VOGO | VOGA | VOML | VOCI | VOCL | VOKN | VOBM | VOSR | VOSH |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| obstacles | 2883 | 191 | 218 | 12 | 68 | 125 | 5 | 42 | 1 | 18 | 18 | 18 | 48 | 9 |
| before | 1577 | 85 | 196 | 10 | 48 | 27 | 0 | 14 | 1 | 11 | 17 | 3 | 27 | 9 |
| after | 134 | 3 | 4 | 1 | 1 | 2 | 0 | 2 | 0 | 0 | 1 | 1 | 1 | 0 |

- Left: rods over 30 m above the drawn roof, podium and tower drawn as one footprint, buildings drawn from building:part or
  as landmarks, points at a tile's rim, and places where the DEM is off. The worst are three VABB buildings, 132, 116 and
  99 m too low. 10 m or more too high: VABB 53 before, 30 after.
- Obstacle lights: data/processed/obstacles.json (tools/building/obstacle_lights.py), only where the AIP says lit: VABB 497,
  VOCL 32, VANM 19, VAPO 15, VOBM 15, VOKN 15, VOGO 12, VOSH 8, VAJJ 7, VOSR 6, VAKP 5, VOML 5, VOGA 4, VILH 1 (Gompa Hill).
  The AIP does not say what kind, so the type follows A14 6.2/6.3 by height above the sim ground: steady red below 45 m,
  flashing red from 45 m, with steady ones between on masts and stacks. world/obstacle_lights.gd adds them to the airport's
  stop-bar light set. Tests: tools/test_aip_obstacles.py, test_aip_lights.gd test_obstacle_lights,
  test_aip_runway_data.gd test_obstacle_lights_of_the_aip. Not yet looked at on screen.

## V12. Trees through the transitional surface — Minor

- Where (read): game/world/tree_clear.gd:10–12, 65–67 clears the strip, RESA and approach surface (inner half-width
  150 m, conservative against A14's 140 m; slope 2 %), not the transitional surface.
- Measured (headless probe game/tests/debug_kb_trees.gd, trees placed exactly as TreeSampler does, 1:7 from 140 m
  for runways ≥1200 m, 1:5 from 40/30 m otherwise, up to 45 m): trees piercing on lower ground — VOCI 635 (worst
  +16.9 m), VOML 196 (+17.2), VAAV 182 (+19.1), VABB 155 (+18.4), VOKN 148 (+10.1), VANM 97 (+10.8; another 112 on
  ground already above the surface), VA1M 77 (+12.9), VOCL 28 (+9.5), VAJJ 13 (+7.8), VARG 11 (+12.4), VOSH 3
  (+4.0), VOSR 1; none at VAPO, VAKP, VOGA, VOGO, VOBM, VOCC, VILH.
- Test: the probe's count is 0 for eAIP airports (extend TreeClear to the transitional surface).
- **Fixed 2026-12-21**: TreeClear also cuts the transitional surface (1:7 from the 140 m strip edge for runways of
  1200 m or more, 1:5 from the narrower strip otherwise; beside the strip and beside the approach surface). Probe
  after the change: 0 trees through the surface on lower ground at every airport listed above. The inner horizontal
  surface is not applied. Test: test_tree_clear.gd (four transitional cases).

## V13. Leh building heights — check, source not found

- Measured (hstats.py): 468 of 5 168 sim buildings within 8 km of VILH are ≥20 m (p90 19 m), and 43 m blocks
  (the apartment class maximum) stand 1.2 km north of the runway, 31–41 m through the inner horizontal. No source on
  real Leh building heights was found, so this is flagged for a look, not called wrong.
- 2026-12-21: the V10 cap now holds generated heights under VILH's approach and transitional surfaces (21 through
  before, 7 one-storey stubs after); the blocks 1.2 km north stand under the inner horizontal only, which is not
  applied. Still open: a source for Leh heights.
- **Fixed 2026-12-24, on a draft source**: the draft Unified Ladakh Building Bye-Laws 2022 (UT of Ladakh, Housing and Urban
  Development Department, 27-12-2022, published for objections;
  https://cdnbbsr.s3waas.gov.in/s395192c98732387165bf8e396c0f2dad2/uploads/2022/12/2022122759.pdf, section 7 tables) limit
  residential plots to 15 m (G+3), institutions to 15 m, and commercial buildings to 18 m in the core area and for starred
  hotels. The 2025 draft for rural Ladakh gives G+2 or G+3 by road width
  (https://egazette.ladakh.gov.in/WriteReadData/2025/1609.pdf). The bye-laws in force for the towns (S.O. 121, 20-02-2026)
  were not found in full, so their table is not checked. Applied as data: `height_max` with its source in the ladakh card of
  tools/ref/building_styles.json (apartment, tower, institution 15 m, commercial 18 m), on class-rule heights only; an OSM
  height or levels tag is never changed. It is a legal limit, not a survey: real heights below it are still the class rule's.
- Within 8 km of VILH: 446 of 5,168 volumes were 20 m or higher (highest 43 m); now 1 of 5,167 (26.7 m, not a class-rule
  height). Test: tools/test_building_styles.py test_leh_height_limit_holds_untagged_heights_only.

## Checked and found correct (part 2)

- PAPI angles 3.5/3.1667/2.8333/2.5° (inner to outer), 9 m spacing, 15 m from the edge (A14 §5.3.5.24 ff.).
- Edge lights ≤60 m apart, yellow over the last 600 m or third (A14 §5.3.9; AD 2.14 edge spacing 60 m everywhere).
- Centreline colour coding; threshold lights about 3 m apart across the width; red end lights.
- Threshold stripes by width, 1.8 m stripes from 6 m, 12 m to the 9 m designator; centreline 30 m dash / 50 m
  period; aiming point and TDZ pair counts by length within A14 Table 5-1 (markings.md); TDZ lights from 60 m every
  30 m to 900 m.
- Windsock size and colour; beacon rate within 20–30/min; vehicle rotating beacons amber (low-intensity Type C is
  yellow, A14 Table 6-1).

## Could not be checked (part 2), and why

- Night rendering, light intensity and colour on screen: headless runs use the dummy renderer (no screenshots taken
  in this pass).
- Sequenced flashers: AD 2.14 rarely says whether they exist; not compared.
- Taxiway lights and signs against AD 2.15 and the aerodrome charts (charts not read); red lights on jet bridges
  (A14 §6.2.2.8) not looked for.
- OSM height tags of the worst buildings (Overpass refused); AAI NOCAS zoning maps (not read).
- Probe file added for this audit, not in the suite: game/tests/debug_kb_trees.gd and debug_kb_trees.tscn
  (`~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/debug_kb_trees.tscn`).
