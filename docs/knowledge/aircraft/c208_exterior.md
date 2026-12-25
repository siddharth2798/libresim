# Cessna 208B Grand Caravan EX: exterior, for the 3D model

Source keys (full list with URLs: SOURCES_c208_2.md):

- **SD-EX** Textron Specification & Description, Grand Caravan EX, Rev B, Aug 2021, S/N 208B5656 on. Printed page numbers.
- **POH** Cessna 208B G1000 (675 shp) manual 208BIMBUS-01, 2008. Same airframe as the EX; engine, propeller and flap detents differ.
- **EASA** TCDS IM.A.226 Issue 15, section 2.2 (EX). **PROP** EASA TCDS IM.P.192 Issue 3 (McCauley 4HFR34C).
- **TYRE** Goodyear data section 2022. **PAT** US patent 7,980,515. **PHOTO** Textron EX brochure photos (p. 1 to 4).
- **M-EX / M-POH** measured by me off the SD-EX p. 3 three-view render / the POH Fig 1-1 and 6-1 line drawings. Good to about 2 %, no better than ±3 in on fuselage stations. A measured value is an estimate, not a published one.

Confidence: **H** published for this airframe; **M** measured, or read off a photo; **L** weak or inferred.

Axes: FS = fuselage station, inches aft of the datum; BL = inches from the centreline; WL = inches up.
Sim frame: `x = 4.45 + (FS - 194.17) × 0.0254` m, aft from the spinner tip (`config.json` `_doc.frame`). Firewall FS 100 = x 2.058.

## 1. Overall

| Item | Metres | Source unit | Source | Conf |
|---|---|---|---|---|
| Span, with strobe lights | 15.87 | 52 ft 1 in | SD-EX p. 3; EASA | H |
| Length | 12.67 | 41 ft 7 in | SD-EX p. 3; EASA (208B) | H |
| Height, maximum (nose gear pushed right down) | 4.71 | 15 ft 6 in; POH 15 ft 5½ in | SD-EX; POH 1-3 | H |
| Tailplane span | 6.25 | 20 ft 6 in | SD-EX; POH 1-3 | H |
| Main gear track | 3.56 | 11 ft 8 in | SD-EX; POH 1-3 | H |
| Wheelbase | 4.06 (4.05) | 13 ft 4 in (POH 13 ft 3½ in) | SD-EX; POH 1-3 | H |
| Wing area | 25.96 m² | 279.4 ft² | SD-EX p. 4; PAT | H |
| Tailplane area | 6.51 m² | 70.04 ft² | SD-EX | H |
| Fin and rudder area; height | 3.71 m²; 2.49 | 39.92 ft²; 8 ft 2 in | SD-EX | H |
| Minimum turning radius | 10.26 | 33 ft 8 in | SD-EX | H |
| Propeller clearance, 106 in prop, normal strut | 0.286 | 11¼ in | POH 1-3 | H |
| Same, nose tyre flat and strut bottomed | 0.064 | 2½ in | POH 1-3 | H |
| Same, 3 in extended nose fork | 0.375 / 0.149 | 14¾ / 5⅞ in | POH 1-3 | H |
| Propeller clearance, 102 in EX prop | 0.337 | 13¼ in | 106 in figure + 2 in of blade | M |
| Thrust line above ground at the disc | 1.63 | 64¼ in (53 + 11¼) | from the row above | M |
| Ground attitude | 0° to 2° nose up | POH drawing level; EX render 1.6° to 2.2° | M-POH, M-EX | L |

The drawings show the wheels only 131 to 133 in apart and the wheelbase 154 to 157 in. Build to the **published** track and wheelbase.

### Stations read off the drawings (±3 in; M)

| Point | FS in | x m | Point | WL in | z above ground m |
|---|---|---|---|---|---|
| Spinner tip | 3 to 7 | -0.4 to -0.3 | Ground | 37 | 0 |
| Cowl front ring | 30 | 0.28 | Pod bottom | 66 | 0.74 |
| Nose axle | 56 to 60 | 0.94 to 1.04 | Belly | 84 | 1.19 |
| Firewall (published) | 100 | 2.058 | Thrust line | 104 | 1.70 |
| Windscreen base | 101 | 2.08 | Tailplane | 136 | 2.51 |
| Windscreen top | 146 | 3.23 | Cabin roof | 146 | 2.77 |
| Wing root leading edge | 172 | 3.89 | Wing tip | 157 | 3.05 |
| LEMAC (published, MAC 66.40 in) | 177.57 | 4.028 | Fin top | 225 | 4.78 |
| Main axle | 215 to 217 | 4.98 to 5.03 | | | |
| Wing root trailing edge | 251 | 5.89 | | | |
| Dorsal fin starts | 363 to 370 | 8.74 to 8.92 | | | |
| Fin leading edge, base / top | 438 / 481 | 10.64 / 11.74 | | | |
| Tailplane leading edge at root | 440 to 448 | 10.69 to 10.90 | | | |
| Rear end | 506 to 516 | 12.37 to 12.62 | | | |

Main jack point FS 227.44, BL 23.77 (31.13 with pod): POH 6-3, H. It is not the axle.

## 2. Wing

| Item | Metres | Source unit | Source | Conf |
|---|---|---|---|---|
| Section, root / tip | – | NACA 23017.424 / 23012, lofted between | PAT | H |
| Dihedral; sweep | +3°; 0° | same | SD-EX p. 4 | H |
| Incidence and washout | – | not in any document I could read; Jane's is commonly quoted as +2°37′ root, −0°36′ tip | none | L |
| Planform | – | one straight taper, root to tip; no constant-chord part | M-EX, M-POH | M |
| Chord at the fuselage side (BL 35) | 1.98 | 78 in | M-EX 78.3, M-POH 77.3 to 78.5 | M |
| Chord at the tip | 1.20 to 1.23 | 47.2 to 48.4 in | both drawings; area and MAC | M |
| Chord produced to the centreline | 2.09 | 82.4 in | solved from area 279.4 ft² and MAC 66.40 in | M |
| Taper | – | leading edge sweeps back and trailing edge forward about equally, 0.054 in per in each | M-EX | M |
| Flap span, per side | 4.90 | BL 35 to 227.5 (193 in) | M-EX | M |
| Flap chord visible behind the shroud | 0.22 | 8½ in | M-EX | M |
| Aileron span | 1.94 | BL 227.5 to 304 (76½ in) | M-EX | M |
| Aileron chord, inner / outer | 0.376 / 0.340 | 14.8 / 13.4 in | M-EX | M |
| Aileron tab (both sides, outboard end) | 0.79 × 0.14 | 31 × 5½ in | M-EX | M |
| Spoiler | 1.46 × 0.20 | BL 170 to 227.5, chord 8 in | M-EX | M |
| Landing/taxi light window, each side | 0.28 × 0.18 | BL 187 to 202 | M-EX, PHOTO | M |
| Pitot-static tube, **each** wing | sticks out 0.6 | BL 185 to 186.5, 23 to 26 in | M-EX, PHOTO p. 3 | M |
| Radar pod (option), right wing only | dia 0.34, 0.91 long | centre BL 162, 13½ × 36 in, 18 in ahead of the wing | M-EX, PHOTO p. 1, 3 | M |
| Fuel cap, each wing | – | BL 208, near the front spar | M-EX | M |
| Strut, chord × thickness | 0.235 × 0.07 | 9¼ × 2.8 in | M-EX | M |
| Strut to wing | – | BL 124, fairing to BL 134 | M-EX | M |
| Strut to fuselage | – | BL 35, FS 185 to 195, low on the side; fairing 19 in long | M-EX, PHOTO p. 4 | M |

Control travel (EASA 2.2 C.21, H):

| Surface | EX | Note |
|---|---|---|
| Flaps | 0 / 15 / 30° | 675 shp aircraft: 0 / 10 / 20 / 30° |
| Aileron | 25° up, 16° down | |
| Spoiler | 40° up | starts only past 5° of up aileron (POH 7-9) |
| Elevator | 24° up, 20° down | 22° up with TKS fairing |
| Rudder | 25° each way | measured square to the hinge |
| Aileron tab, right | trim ±15° | also a servo tab, 50 % of aileron travel |
| Aileron tab, left | servo only | |
| Elevator tabs | ±15° | |

Shape notes:

- The flap is a single-slot type (POH 7-24). The spoiler is a slot-lip panel **above the outboard end of the flap**, ahead of the flap and inboard of the aileron. It is not ahead of the aileron. M
- The left flap's inner trailing corner is cut back about 3 in from BL 52 inward; the right one is square. M-EX, M
- The flap leading edge carries its own small vortex generators, seen only with flap down (POH 7-24). H
- A row of single small dark fins stands on the wing's upper surface just behind the leading edge, both sides, about one every 20 to 30 in. PHOTO p. 3, 4. M (spacing L)
- The wing root has a large rounded fillet ahead of the leading edge, faired into the roof above the crew door, with a round cabin-air inlet facing forward. PHOTO p. 3, 4. M
- The tip is a white moulded cap: the leading edge curves back to a point at the trailing edge. A clear lens in its front holds nav and strobe lights. PHOTO p. 3. M
- No fairings hang below the wing at the flap tracks in either drawing; brackets sit close to the skin. M
- Stall warning vane: left wing leading edge (POH 4-10). H. Its BL: not found.
- Fuel vent at the trailing edge by the aileron, each wing (POH preflight order). M

## 3. Tail

| Item | Metres | Source unit | Source | Conf |
|---|---|---|---|---|
| Tailplane chord, centreline / side / tip | 1.32 / 1.28 / 0.77 | 52 / 50½ / 30½ in | M-EX (gives 71 ft² against 70.04) | M |
| Elevator chord, inner / tip | 0.43 to 0.48 / 0.24 to 0.28 | 17 to 18.8 / 9.3 to 11 in | M-EX, M-POH | M |
| Elevator horn at the tip | 0.21 wide, 0.43 ahead of the hinge | 8.3 × 17 in | M-EX | M |
| Elevator trim tab, **both** sides | span 1.52, chord 0.08 to 0.13 | BL 44 to 104, 3 to 5 in | M-EX | M |
| Vortex generators, upper side | 18 on each half, just ahead of the elevator | same | POH 4-12, 7-8 | H |
| Fin leading edge sweep | – | 27° to 28° | M-POH, M-EX | M |
| Rudder hinge sweep | – | +9.437° | SD-EX p. 4 | H |
| Rudder trailing edge sweep | – | about 2½° | M-EX | M |
| Fin and rudder chord, top / base | 0.65 / 1.73 | 25.7 / 68 in | M-EX | M |
| Rudder horn (top, holds the balance weight) | 0.43 high, 0.33 ahead of hinge | 17 × 13 in | M-EX | M |
| Dorsal fin | 2.2 long | 87 in | M-EX | M |

- The tailplane is low-set, at the level of the top of the rear fuselage. It has no dihedral. Its hinge line is straight; the leading edge sweeps back. M
- No ventral fin on either drawing or any photo. M
- The rear fuselage ends in a stinger tail cone below the rudder: tail nav light, tie-down ring under it, rudder gust-lock handle (airfoil shaped) on the left (POH 7-39). H
- A small blade or teardrop stands on each side of the fin at about 60 % height (PHOTO p. 3): probably the VOR aerial. L

## 4. Fuselage

| Item | Metres | Source unit | Source | Conf |
|---|---|---|---|---|
| Outside width, maximum | 1.74 | 68½ in | M-EX, M-POH | M |
| Outside depth, no pod | 1.59 | 62.7 in | both drawings agree | M |
| Cabin width / height inside, maximum | 1.63 / 1.37 | 64 / 54 in | SD-EX p. 5 | H |
| Cabin length, firewall to rear bulkhead | 6.50 | 21 ft 4 in (FS 100 to 356) | SD-EX; POH 6-4 | H |
| Inside width at FS 190 / 282 / 320 / 356 | 1.57 / 1.63 / 1.35 / 1.17 | 62 / 64 / 53 / 46 in | POH Fig 6-4 | H |
| Inside height, front to rear | 1.30 / 1.37 / 1.32 / 1.17 | 51 / 54 / 52 / 46 in | POH Fig 6-4 | H |
| Windscreen half, diagonal | 0.89 | 35 in | SD-EX | H |

The roof is flat to about FS 245, then slopes down. The belly rises from about FS 285. Skin lines are straight; sides are nearly flat with round corners. M

### Doors

| Door | Size | Where | Source | Conf |
|---|---|---|---|---|
| Crew, both sides | 35⅝ in wide overall, 11⅞ at the top, 31⅞ at the bottom; height 24⅜ front, 41¾ middle, 44¾ rear (0.91 × 1.14 m) | FS 126 to 163; front edge slopes with the windscreen; lower rear corner cut off | POH Fig 6-4, SD-EX | H size, M place |
| Cargo, **left** | 49 × 50 in (1.24 × 1.27 m) | FS 282 to 332; split 24 in (0.61 m) above the sill | POH Fig 6-4 | H |
| Passenger, **right** | 24 × 50 in (0.61 × 1.27 m) | FS 306 to 331.5 | SD-EX, M-EX | H size, M place |

- Crew doors are hinged at the front. The left window has a small triangular openable pane (POH 7-39). H
- Cargo door: upper half opens up; the **lower half swings forward** against the fuselage (POH 7-37, PHOTO p. 4). H
- Passenger door: upper half opens up, lower half drops as the airstair with fold-out steps (POH 7-34). H. The pure cargo version has no passenger door and only the two crew-door windows (POH 7-39). H

### Windows: 7 per side in the cabin + 1 in each crew door = 16 (POH 7-39, H)

| Window | FS in | x m | Note |
|---|---|---|---|
| W1 | 167 to 183 | 3.76 to 4.17 | narrower, 15.6 in |
| W2 | 191 to 211 | 4.37 to 4.88 | all others 20 in wide |
| W3 | 223 to 243 | 5.18 to 5.69 | |
| W4 | 258 to 278 | 6.07 to 6.58 | |
| W5 | 284 to 304 | 6.73 to 7.24 | in the cargo door on the left |
| W6 | 309 to 329 | 7.37 to 7.87 | cargo door left, passenger door right |
| W7 | 334 to 354 | 8.00 to 8.51 | lower edge slants |

Height 12½ in (0.32 m), top edge about 15 in (0.38 m) below the roof crown, corners rounded about 2½ in. M-EX, M (corner radius L).
Glass is tinted green in the brochure photos. The windscreen is two curved panes with a thin metal centre strip.

### Cowling

| Item | Value | Source | Conf |
|---|---|---|---|
| Nose ring | oval, about 41 × 29 in (1.04 × 0.74 m); joint line about 9 in behind its face | M-EX | M |
| Engine air inlet | **aircraft left** of the spinner, kidney shaped, about 9 × 16 in (0.23 × 0.41 m), deep smooth lip | POH 7-51, PHOTO p. 4, M-EX | H side, M size |
| Oil cooler inlet | **aircraft right**, squarer and smaller, about 8 × 8½ in, with a small opening beside it for starter-generator air | POH 4-15, 7-49, PHOTO p. 2 | H side, M size |
| Exhaust | one stack, **aircraft right**, behind the oil cooler; a fat duct that comes out below the lower cowl edge, angled out, down and back, ending about 32 in right of the centreline at pod depth; oval mouth facing aft and out; dull tan to dark metal | POH 7-54, PHOTO p. 2, 4, M-EX | H side, M shape |
| Louvres | lower **left** cowl: one group of about 15 curved vertical slots, then a second lower group aft | PHOTO p. 4 | M |
| Square recess | upper left cowl just ahead of the door, 4½ × 9 in, ramped like a flush scoop | PHOTO p. 3, 4 | M; purpose not found |
| Inertial separator outlet | low on the **left** side | POH 7-52 | H |
| Chin | deep keel-like lower cowl, one unit wide at the nose strut, running back past the firewall | PHOTO p. 3, 4 | M |
| Panel lines | upper cowl opens left and right, hinged on the top; joint slopes down from the ring to the firewall; 3 or 4 dark latch strips per side | POH 7-50, PHOTO p. 4 | M |

### Cargo pod (fitted on most brochure aircraft)

| Item | Value | Source | Conf |
|---|---|---|---|
| Extent | FS 100 to about 366; rounded blunt nose, long up-sloping tail | POH Fig 6-5 | H |
| Depth inside | 19½ in (0.50 m) to FS 257, then 14 and 7¼ in at FS 332 | POH Fig 6-5 | H |
| Width inside | 41¾ to 51 in (1.06 to 1.30 m) | POH Fig 6-5 | H |
| Bottom above the ground | about 29 in (0.74 m) | M-POH | M |
| Doors | **four, all on the left**, hinged at the bottom, two quarter-turn latches each | POH 6-5, 7-8, PHOTO p. 4 | H |
| Door openings | 27½ × 14½; 30½ × 15¼; 27½ × 14½; 30½ × 13½ front, 8½ rear (in) | POH Fig 6-5 | H |
| Door stations | FS 121 to 149; 156 to 188; 225 to 252; 261 to 292 | M-POH | M |
| Door text | compartment name and maximum weight: 230 / 310 / 270 / 280 lb | POH 2-40, PHOTO p. 4 | H |

## 5. Landing gear

| Tyre | Outside diameter | Width | Loaded radius | Rim | Source | Conf |
|---|---|---|---|---|---|---|
| Nose 22×8.00-8, 6 ply (standard) | 22.0 in, 0.559 m | 8.0 in, 0.203 m | 8.75 in, 0.222 m | 8 in | SD-EX p. 10; TYRE | H |
| Main 8.50-10, 8 ply (standard) | 25.65 in, 0.652 m | 8.7 in, 0.221 m | 10.19 in, 0.259 m | 10 in | SD-EX p. 10; TYRE | H |
| Main 29×11.0-10, 10 ply (option) | 29.0 in, 0.737 m | 11.0 in, 0.279 m | 11.4 in, 0.290 m | 10 in | POH 8-24; TYRE | H |

The render and brochure p. 3 and 4 show the wide mains. Use 8.50-10 for the standard aircraft.
Pressures: nose 30 to 42, mains 53 to 57, 29×11 35 to 45 psi (POH 8-24, H).

- Main leg: tubular spring steel, joined across the belly by a spring-steel tube (POH 7-22, H). It leaves the fuselage under a large teardrop fairing about 45 × 11 in, curves down under a black rubber-like sleeve, then runs straight, painted, to the axle. Brake disc inboard. PHOTO p. 4, M.
- Nose leg: oil shock strut with a bright chromed lower part, torque links **ahead**, spring-steel **drag link** running up and aft to the belly, white fork with two arms about 13 in apart over the wheel. POH 7-22, PHOTO p. 4. H type, M shape.
- Tow-limit marks and a red stripe with two small white placards on the strut fairing. PHOTO p. 4, H.
- **No wheel fairings** in any drawing or photo. M

## 6. Propeller

| Item | Value | Source | Conf |
|---|---|---|---|
| Fitted from S/N 208B5656 (2021) | McCauley, 4 aluminium blades, 102 in (2.59 m) | SD-EX p. 10 | H |
| Hub / blade | 4HFR34C778 / 102BH-0 to -4, 98 to 102 in | PROP IV | H |
| Limits, weight | 867 shp (646.5 kW), 2,000 rpm, 64.4 kg (142 lb) | PROP IV | H |
| Listed for the EX by EASA | Hartzell HC-B3TN-3AF/T10890CN-2, **3 blades**, 104 to 106 in | EASA 2.2 C.6 | H |
| Which when | early EX: Hartzell standard; McCauley optional about 2015, standard on 2021 aircraft | trade reports; SD-EX | M |
| Turning direction | clockwise seen from the cockpit | PROP note 2 (no L prefix) | H |
| Spinner | polished metal, about 21 in long (0.53 m), 19.4 in diameter (0.49 m), sharp ogive | M-EX, PHOTO p. 4 | M |
| Blade colour | black; tip white, red, white; thin white mark near mid-span | PHOTO p. 4 | H |
| Blade shape | narrow round shank, widest near mid-span, blunt round tip; black de-ice boot on the inner leading edge | PHOTO p. 4 | M |

Maximum blade chord: not published; about 10 in from the photo, L.

## 7. Lights, aerials, small parts

| Item | Where | Source | Conf |
|---|---|---|---|
| Nav lights | red left tip, green right tip, white on the tail stinger | POH 7-79 | H |
| Strobes | one in each wing tip | POH 7-80 | H |
| Beacon | red, on top of the fin at its front corner | POH 7-81, PHOTO p. 3 | H |
| Landing and taxi/recognition lights | one pair in each wing leading edge window; taxi light inboard; LED on the 2021 EX | POH 7-80, SD-EX | H |
| Courtesy light | under each wing near the crew door | POH 7-81 | H |
| Ice light | left side only | POH 7-85 | H |
| VHF aerials | two raked blades on the roof over the wing, about 12 in tall | PHOTO p. 3 | M |
| Roof pads | two or three low GPS pads above the windscreen; one low pad aft of the wing | PHOTO p. 3 | M |
| Rear whip | thin raked wire just ahead of the dorsal fin, probably the ELT | PHOTO p. 3 | L |
| Pod belly radome | small dark dome under the pod near its middle | PHOTO p. 3 | M; purpose not found |
| Static wicks | 22: 4 per wing, 4 per elevator half, 5 rudder, 1 stinger | POH 4-10 to 4-13 | H |
| Wick positions | wing BL 259, 277, 292, 304; elevator BL 75, 93, 108, 120; rudder 3 high, 2 low | M-EX | M |
| Crew steps | removable ladder with holed side rails, hooked on the door sill; stowed in flight, so do not model it in flight | POH 7-100, PHOTO p. 4 | H |
| Tie-downs | under each wing and under the tail stinger; wing BL not found | POH 8 | M |
| Ground power socket | left side, lower cowl near the firewall | PHOTO p. 4 | M |

Ice protection (option):

- Current aircraft use fluid (TKS). Bare titanium-coloured panels replace the paint on the leading edges of the wing, wing strut, tailplane and fin (PHOTO p. 3, 4). M
- Older aircraft use black rubber boots on the same edges. M
- An aircraft without either kit has painted leading edges. Choose one; do not mix.

## 8. Skin and markings

- Riveted aluminium, polyurethane paint. Rivet rows show as fine lines at frames, about every 15 to 20 in; the pod is a smooth composite. M
- Outside placards (POH 2-32 to 2-41, H): fuel type and capacity at each cap; ground power 28 V, 800 A minimum, 1,700 A maximum; tow limit at the nose strut; handle directions on the passenger and cargo doors; weight limits on each pod door; oil and fuel drains; magnetic-sensor keep-off panel under each wing.

## 9. Not found

- Incidence and washout from a readable source; stall vane BL; tie-down BL. (Static ports: in the pitot-static tube on each wing, POH 7-91. Model no fuselage port.)
- Spinner drawing (McCauley E-8107) and blade chord table.
- Published ground attitude.
- Maintenance manual and parts catalogue: not publicly readable.
- Purpose of the square recess on the upper left cowl, and of the dome under the pod.
