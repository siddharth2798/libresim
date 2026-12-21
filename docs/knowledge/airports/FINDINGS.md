# Airport audit: where the sim differs from the rules and the real airports (part 1)

Audit of December 2026 against the topic files in this folder (Annex 14 and India rules) and the AAI eAIP of AIRAC
29-10-2026 (eaip_*.md here). Part 1: runway geometry, thresholds, ILS, headings, elevations, data. Part 2
(FINDINGS_visual.md): lighting, markings, objects, obstacles and trees. No sim file was changed in this pass.

Severity: **Noticeable** = a pilot or a chart-reader would see it is wrong. **Minor** = measurable, rarely seen.
**Cosmetic** = detail only. "Measured" = computed by a script from data/processed or by a headless probe; "read" =
read from the code. Positions are compared in the sim's own projection (tools/common.py WORLD_PROJ) after projecting
the eAIP coordinates; elevations are EGM08 (the eAIP says so) against the sim's DEM-based heights.

## Ranking (most important first)

1. R1 Displaced thresholds and declared distances are not modelled (VABB, VAJJ, VANM, VOGO, VILH).
2. R2 ILS glide paths cross the real threshold too low where it is displaced (VANM 26 reaches 0 m 299 m before it).
3. R5 Leh has three runways and full night lighting in the sim; the eAIP has one runway, one-way, almost unlit.
4. V1–V3 (part 2) Approach lights, PAPI side/angle/distance and runway lighting come from rules of thumb, not the AIP.
5. R7 Aerodrome elevations from OurAirports are off by up to 48 m (VANM +46 m, VILH −48 m), feeding the GPS.
6. R4 Goa (VOGO) runway sits about 200 m east of the published one; R3 stopways painted as runway (VAPO +333 m).
7. R6 Runway and ILS headings are grid azimuths, 2.3° low at Leh and about 0.5° low in Kerala. (Game side done
   2026-12-21: shown and used as true / magnetic through core/mag_field.gd; the data stays grid by design.)
8. R9 Juhu runways 45 m wide in the sim, 30 m and 20 m in reality.
9. V13–V15 (part 2) Generated buildings and trees pierce the obstacle surfaces far more than the AD 2.10 lists.
10. R8, R10, R11 and the rest of part 2: minor and cosmetic.

---

## R1. Displaced thresholds, declared distances and one-way runways are not modelled — Noticeable

- Where (read): tools/09_runways.py:123–132 writes each runway end at the physical paved end; runways.json has no
  threshold offset; every consumer (runway_markings.gd, runway_light_layout.gd, papi.gd, approach_lights.gd,
  tools/14_ils.py:28–38, ATC, training) treats the paved end as the threshold. airports.json carries OurAirports
  `displaced_m` (tools/05_airports_navaids.py:35) but nothing reads it (grep).
- Real (eAIP AD 2.12/2.13/2.14, eaip_mumbai_pune.md, eaip_goa_mangaluru.md, eaip_leh.md), threshold distance from the
  paved end (measured along the sim runway axis from the eAIP THR coordinates, and confirmed by the AD 2.14 remark
  "pre THR red" edge-light lengths): VABB 14 400 m, 32 198 m, 09 140 m, 27 483 m; VAJJ 08 100 m, 26 487 m; VANM 26
  600 m; VOGO 08 150 m; VILH 25 367 m stopway in front (pre-threshold area usable for departure only).
  LDA (AD 2.13): VABB 14 2471, 32 2673, 09 3048, 27 2965 m against the sim's 2871/2871/3188/3448 m of paved length.
  VILH: RWY 07 "available only for landing", RWY 25 "available only for departure" (AD 2.13 remarks).
- Rule: A14 §5.2.4.8 arrows and §5.2.4.6 transverse stripe at a permanently displaced threshold, §5.3.9.7 a) red
  edge lights before it, §5.3.10.3 threshold lights across the runway at it (markings.md §4, lighting.md).
- Error: landing aim, threshold bar, TDZ, PAPI and ILS all start up to 600 m early; ATC and AI offer landing on
  pavement that is closed to landing, and offer take-off on VILH 07 and landing on VILH 25.
- Test that fails now: a data test that for each AD 2.12 threshold of the 15 eAIP airports the sim's landing
  threshold lies within 15 m (along the axis) of the eAIP THR; and that VILH 25 is not offered for landing nor 07
  for take-off by the runway-selection code.
- **Fixed 2026-12-21.** The eAIP facts are in tools/ref/aerodromes_aip.json (AD 2.2, 2.12, 2.13; hand-read AD 2.14
  lights for Leh); tools/09_runways.py writes per end `thr` (landing threshold) and `rex` (runway extremity) in metres
  from the paved end, `lda`, `tora`, `landing` / `takeoff` false and `lights`; game/world/runway_info.gd reads them.
  Thresholds now (was 0 everywhere): VABB 27 483, 09 163 (extremity 22), 14 398, 32 200; VAJJ 26 484, 08 99; VANM 26
  599; VOGO 08 260 (extremity 110); VOGA 59/60; VOML 06 122; VOSH 08 60; VILH 25 400; all within 15 m of the eAIP THR
  (tests/test_aip_runway_data.gd). Paint: threshold, designator, aiming point and TDZ from the landing threshold
  (aiming point and TDZ by each end's LDA), arrows and a 1.8 m transverse stripe over a displaced threshold. Lights:
  green threshold and wing bars at the threshold, red end bar at the extremity, edge lights red toward the approach
  over the displaced part, TDZ, approach lights and PAPI from the threshold. ATC runway_rules (atc agent) and the taxi
  guidance (GroundChoice.takeoff_penalty) keep VILH 07 for landing and 25 for take-off. Not changed: lesson and
  challenge grading still measure from the paved end (training_snapshot.gd), and runway starts stand 25 m past the
  paved end (airport_builder.gd runway_start), which is on VAPO's stopway.

## R2. ILS glide path reference point and antenna positions — Noticeable (RDH), Minor (antenna sides)

- Where (read): tools/14_ils.py:33–34 puts every glide path antenna 300 m past the paved end and 120 m to the right;
  :38 every localizer 300 m beyond the far paved end. Real antenna coordinates are only used to check the course.
- Measured (cmp_ils.py): height of the 3° glide path over the real eAIP threshold (RDH, real ILS: about 15–19.4 m;
  A14/9157-6 aim: 15 m, navaids_siting.md): VANM 26 −15.7 m (the glide path meets the runway 299 m before the real
  threshold), VABB 27 −9.6 m (GPIP 183 m before THR), VABB 14 −5.1 m, VAPO 28 +6.8 m, VABB 09 +7.2 m, VOGO 26
  +9.4 m, VOGA 28 +12.6 m, VOGO 08 +18.4 m; all others 15.5–16 m (correct).
- Measured: real glide path antennas are 291–371 m from the real threshold and LEFT of the runway at VABB 14 and 27
  (27: −124 m), VANM 26, VOBM 26, VOCI 27, VOGO 08; VOCL 28 is 70 m off the centreline (not 120). Real localizers
  stand 142–504 m beyond the end; VOCI 27 and VAPO 28 localizers are about 21–22 m off the extended centreline.
- AIP glide path angle missing in the sim's source for VAPO 28, VOCI, VOCL, VOGA, VOGO, VOKN (ils_aip gives None; the
  sim uses 3.0). The PAPI angles at VOCL 28 (3.20°) and VOGO 26 (3.10°) suggest the ILS angle there may not be 3.0:
  not confirmed (AD 2.19 angle not extracted for those).
- Test that fails now: for every real ILS, RDH over the eAIP threshold between 13 and 20 m; glide path antenna side
  equal to the AIP side where AD 2.19 gives coordinates.
- **Fixed 2026-12-21** (tools/14_ils.py): the ILS threshold is the landing threshold; a real ILS whose course checks
  out has its glide path antenna at the AD 2.19 position (side included) and its localizer at the published distance
  on the extended centreline; no ILS on an end closed to landing. RDH over the eAIP threshold now 14.8–19.6 m on all 16
  real ILS (before: VABB 27 11.4, 09 9.6, 14 8.1, VAPO 28 9.4, VOGO 26 11.3, VOGA 28 14.1 m, measured over the sim
  threshold height). Antennas now left where AD 2.19 says (VABB 14/27 −123/−124 m, VANM 26, VOBM 26, VOCI 27, VOGO 08);
  VOCL 28 70 m off. Glide path angles still 3.0 where ils_aip gives none.

## R3. Stopways and extra pavement are painted and lit as runway — Noticeable at VAPO, Minor elsewhere

- Measured (cmp_rwy.py, axis.py; sim length = paved end to paved end in runways.json):
  VAPO 2873 m against a 2540 × 46 m runway with 267 m and 250 m stopways (THR 161–170 m inside each sim end; AD 2.12
  also lists arrester barriers and no RESA); VOGA 3621 m vs 3500 m (59–60 m extra at each end); VOML 2458 vs 2330 m
  (122 m extra at the 06 end); VOSH 3065 vs 3050 m (about 50–60 m); VOCL 2815 m vs 2860 m published, TORA/LDA 2700 m
  (the sim's 28 end is 41 m short of the eAIP END).
- Rule: a stopway is not runway: no runway markings or white edge lights; stopway lights fixed red (A14 §5.3.16.1–3,
  lighting.md); pre-threshold chevrons where >60 m is unfit for normal use (A14 §7.3.1).
- Test: sim runway length within 30 m of AD 2.12 length for all 15 eAIP airports (fails at VAPO, VOGA, VOML, VOGO,
  VILH; VOCL is 45 m short).
- **Fixed 2026-12-21** (as R1): the paved length stays the OSM one (VAPO 2873 m), but pavement before a runway
  extremity is not runway: no white paint or edge stripes, no runway lights, yellow chevrons where it is 60 m or more
  (A14 7.3; VAPO 169 / 164 m, VOGO 26 121 m, VOGO 08 110 m). VOGA, VOML and VOSH have their thresholds 59–122 m in
  (the eAIP gives no extremity coordinates there, so that pavement counts as runway before a displaced threshold).
  Not changed: VOCL 28 (41 m short) and VOSH (49 m) residuals: the ground past those ends is not levelled.

## R4. Goa Dabolim (VOGO) runway is shifted east — Noticeable

- Measured: sim length 3347 m vs 3426 m published. The sim's west paved end is 201 m east of the eAIP END 26
  coordinate, so the sim's 08 end lies 50 m EAST of the real (150 m displaced) THR 08; the east end runs 121 m past
  THR 26 / END 08. Source of the error not traced (OSM runway way in tools/09_runways.py input).
- Test: both sim ends within 30 m of the eAIP END coordinates.
- **Fixed 2026-12-21** (tools/09_runways.py aip_extend): a paved end more than 60 m short of the published END is
  moved out to it plus its stopway: VOGO's west end moved 311 m (3347 → 3658 m paved; taxiways N11 and S4 join
  there). THR 08 now at 260 m, extremity 110 m. The extended 311 m is draped on the DEM (4 m fall, not levelled).

## R5. Leh (VILH) runways, designators and use — Noticeable

- Measured (runways.json): sim has 07R/25L 3172 m × 45 m (matches 07/25 2774 m plus the 367 m pre-threshold area),
  07L/25R 2574 m × 55 m about 100 m north, and 06/24 372 m × 23 m. eAIP AD 2.12: one runway, 07/25, 2774 × 45 m,
  THR 07 10571 ft, THR 25 10839 ft. Designators 07R/25L, 07L/25R and 06/24 are not published.
- Measured: 6 of the 12 holding positions at VILH are 17–33 m from the 07L/25R centreline, which suggests that
  pavement is used as a taxiway; what it really is (military) is not in the eAIP: not verified.
- Lighting: see part 2 V3 (sim lights both long runways fully; eAIP: RWY 07 MAFLS edge lights over the first 2134 m
  only, RWY 25 NIL, approach lights NIL both).
- Test: VILH has one landing runway designated 07/25 in the ATC and menu data.
- **Fixed 2026-12-21**: runways the eAIP does not publish at an aerodrome it covers become taxiways (09_runways.py):
  VILH 07L/25R and 06/24 are now 23 m taxiways; 07R/25L is 07/25, 07 landing only (right-hand PAPI, 2,134 m of edge
  lights from THR 07, green threshold bar, no approach, centreline, TDZ or end lights), 25 take-off only from the
  pre-threshold area (THR 25 400 m in, unlit). The valley_leh challenge lands on 07.

## R6. Runway and ILS headings are grid, not true — Noticeable at Leh, Minor elsewhere

- Where (read): tools/09_runways.py:123 heading = atan2 in the projection ("grid north == true north here");
  tools/14_ils.py:37 course_true the same. No grid-convergence correction anywhere (grep for convergence: none).
- Measured: stored heading minus geodesic true bearing of the same two ends: VILH −2.3° (stored 68.46/248.46,
  geodesic 70.78/250.81, eAIP coordinates 70.89/250.90); VOCI −0.52, VOSH −0.52, VOCL −0.49, VOKN −0.44, VOBM and
  VOML −0.33, VAKP −0.25, VABB −0.15 to −0.18. The geodesic of the sim's own ends agrees with the eAIP coordinates
  to 0.0–0.1° at most airports, so only the projection step is wrong.
- Note: the eAIP's own published TRUE bearings disagree with its coordinates (VABB −0.36 to −0.43°, VAPO −0.27°, VOCI
  +0.24°, VOKN +0.12°; VILH is rounded to whole degrees, AD 2.12 remark 1): compare with coordinates, not the column.
- Scale: the projection's k=1 scale error is 0.13–0.18 % at Kochi and Leh (a 2774 m runway appears about 5 m
  long): negligible.
- Test: heading_true of each runway end within 0.1° of the geodesic bearing between its ends (fails at 13 airports).
- Status (2026-12-21): game side done, data stays grid by design. runways.json `heading_true` and ils.json
  `course_true` remain grid azimuths (the world frame is grid; docs/USAGE.md "North references"). The game converts
  with the convergence wherever a runway or ILS heading is shown or turned into magnetic (core/mag_field.gd): the
  start screen shows the magnetic heading (Leh 07: 068.3, true 070.8) and computes head / cross wind against the true
  heading, an ILS tuned by the setup or the auto-tune sets the OBS to the magnetic course (a grid course of 088 at
  Kochi → 090.0, was 088.3), ATC picks the runway in use against the true heading. Test: tests/test_mag_field.gd.

## R7. Aerodrome elevation and reference point from OurAirports — Noticeable at VANM and VILH

- Where (read): tools/05_airports_navaids.py:70 elev_m from OurAirports; used by game/avionics/procedure_route.gd:71
  (approach altitude), gps.gd:161 (vertical profile), nav_database.gd:25, core/plan_import.gd:45,
  ui/menu/airport_page.gd:288 (shown to the player) and ui/camera_rig.gd:67.
- Measured (elev.py, against eAIP AD 2.2): VANM +46.0 m (184 ft vs 33 ft), VILH −47.9 m (10682 vs 10839 ft), VOSH
  −15.9 m, VOGO −11.6 m, VOSR −7.0 m, VOML +5.8 m, VOKN −4.3 m, VOGA −3.7 m; the rest within 1.5 m.
  Reference point (airports.json x, y vs AD 2.2 ARP): VANM 1212 m, VOML 861 m, VOCI 756 m, VOGA 705 m, VOGO 691 m,
  VOCL 540 m, VABB 378 m, VOSR 325 m off; others 74–224 m. Beacons without a tower stand on this point
  (airport_beacon.gd:49).
- Test: elev_m within 2 m of AD 2.2 and ARP within 50 m for the 15 eAIP airports.
- **Fixed 2026-12-21** (tools/05_airports_navaids.py): the 15 eAIP aerodromes take the AD 2.2 elevation and ARP. VANM
  56.1 → 10.1 m, VILH 3255.9 → 3303.7 m, VOSH 614.8 → 630.6, VOGO 45.7 → 57.3, VOSR 61.9 → 68.9, VOML 102.7 → 96.9 m;
  ARPs moved 74–1212 m. No runway changes airport; one Leh stand (IN-0004, 677 m from the new ARP) now counts as VILH's.

## R8. Runway surface heights — Minor

- Where (read): tools/17_airport_fixups.py:46 LEVELLED = VANM 8.0, VOKN 100.6, VOSR 61.9 (flat platforms).
- Measured (sim end height vs eAIP THR elevation, EGM08): VOSR 61.9 m at both ends vs 55.1/68.9 m (±7 m: the real
  runway slopes about 0.5 %); VOKN 100.6 vs 104.9/96.6 m (±4 m); VANM 8.0 vs 9.6/9.1 m. Not levelled: VOBM 26 end
  +6.1 m; VOGA 28 end +5.6 m (60 m past THR); VOCL 10 +3.4 m; VABB 32 −3.7 m; VAPO +2 to +3 m; VILH −2.4/−4.0 m;
  every other end within 1.5 m.
- Test: each sim threshold height within 2 m of the eAIP THR elevation (after R1, at the real threshold).

## R9. Runway widths — Noticeable at Juhu

- Measured: VAJJ 08/26 sim 45 m, eAIP 1132 × 30 m; VAJJ 16/34 sim 45 m, eAIP 725 × 20 m (the sim also paints 12
  threshold stripes; A14 §5.2.4.4 gives 8 for 30 m and 4 for 18 m, markings.md §3). VAPO 45 vs 46 m (trivial). VILH
  07L/25R 55 m (not in the eAIP). All others 45 m or VABB 09/27 60 m: correct.
- Where (read): tools/09_runways.py widths come from flatten.merge_runways, default 45 m when OSM has no width.
- Test: runway width within 1 m of AD 2.12 for the eAIP airports.
- **Fixed 2026-12-21**: a runway matched to the eAIP takes its AD 2.12 width: VAJJ 08/26 45 → 30 m, 16/34 45 → 20 m
  (8 and 4 threshold stripes follow from the width), VAPO 46 m, VABB 09/27 60 m.
- R8, R10, R11 not done: R8 needs the runway profile from the THR elevations in the terrain levelling (17), R10 has no
  per-taxiway AIP widths, R11's VOSR holds belong to the simulated-ILS choice. R6 left on purpose.

## R10. Taxiway widths unknown for most taxiways — Minor

- Measured: 887 of 993 taxiways have width_known false and use TAXI_W = 15 m (tools/09_runways.py:18). A14 §3.9.4
  (taxiways_aprons.md §1): 15 m for outer main gear wheel span 6 to <9 m (A320, B737), 23 m for 9 to <15 m (wide
  bodies). Where wide bodies taxi (VABB, VANM, VOCI, VOGA) the default is narrow by up to 8 m. No per-taxiway AIP
  width was compared.

## R11. Runway-holding positions — Minor, mostly correct

- Measured (holds.py, distance from the nearest runway centreline; A14 Table 3-2: code 3–4 precision 90 m,
  non-precision/non-instrument 75 m; taxiways_aprons.md §5): VOBM, VOCI, VOCL, VOGA, VOGO, VOKN, VOML, VANM 88–364 m
  (VOCI 88 m, VOCL 89 m are within survey noise of 90): correct. VOSR 64 and 70 m from a 2500 m runway that the sim
  gives a (simulated) ILS: short of 90 m by 20–26 m (75 m non-precision: short by 5–11 m). VOCC 59–77 m (naval; no
  AIP). VABB: 3 holds lie on 09/27 itself (holding short of the 14/32 intersection; A14 §5.2.10.9 marks such runway/runway holding positions). VILH
  see R5. Positions come from OSM, so they may be the real painted positions: not confirmed against charts.

---

## Checked and found correct (part 1)

- Runway positions within 1–7 m of the eAIP coordinates at VAKP, VANM, VOBM, VOCI, VOKN, VOSR, VAJJ, VABB 14/32.
- Runway widths at every eAIP airport except Juhu (R9); strip half-width 140 m used for code 3–4 in tree clearing.
- RDH 15.5–16 m (correct) at the ILS ends whose threshold is at the paved end (R2 lists the others).
- ILS idents and frequencies: ils.json says they come from AD 2.19 through tools/29_ils_aip.py (read); this audit did
  not re-compare them with the AD 2.19 pages.
- Holding positions at 90 m or more at 8 of 10 airports with holds (R11).
- Geodesic of the runway ends matches the eAIP coordinates within 0.1° (only the stored heading is grid, R6).

## Could not be checked (part 1), and why

- DGCA CAR Section 4 Series B Part I in force: full text not retrieved (SOURCES.md); Annex 14 used instead.
- Annex 10 ILS critical/sensitive areas, DME and VOR siting: not read (not found, navaids_siting.md).
- VARG, VA1M, VAAV, VOCC and the IN-xxxx strips and heliports: not in the eAIP; no primary source for their geometry.
- AD 2.19 glide path angles and antenna coordinates for VAPO 28, VOCI, VOCL, VOGA, VOGO, VOKN (not extracted).
- The ATC and AI runway-selection behaviour with one-way runways (VILH) was read, not run.
- The second Leh pavement (07L/25R) and the 06/24 strip: no public source says what they are.

## How this was measured (scratch scripts, not in the repo)

/private/tmp/claude-501/s/884209122581/scratchpad/kb/: cmp_rwy.py and axis.py (runway ends vs eAIP), cmp_ils.py
(ILS geometry, RDH), elev.py (AD 2.2 elevation and ARP), holds.py (holding positions), eaip_sections.py and
gen_digest.py (eAIP extraction, the eaip_*.md files), geo.py (projection and Vincenty). They print counts and stats
only; data/ was never read into context.
