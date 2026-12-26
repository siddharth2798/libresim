# Cessna 172S: exterior shape, for the 3D model

Numbers to correct and rebuild the outside of the aircraft. Weights and balance: c172_weights.md. URLs: SOURCES_c172_2.md.

## How to read this file

Sources: **[IM]** 172S NAV III Information Manual 172SIMAUS-03 (serials 172S9810 on). **[SD]** Cessna Specification and
Description 172S, Rev A, Dec 2015 (units 172S11662 on). **[3A12]** FAA type certificate data sheet, Rev 84. **[EASA]**
IM.A.051 Issue 11. **[GY]** Goodyear Data Book 2022. **[PH]** one photograph, N7815D, s/n 172S10310, taken 2024.
**[DWG]** my own measurement of the maker's three-view in [SD] Fig I at 600 dpi.

Confidence: **H** printed in a primary source; **M** measured on the maker's drawing (expect ±1 to 2 %, ±2 in on
positions) or seen in a photo; **L** secondary source or derived.

Axes: **FS** = inches aft of the datum (lower front face of the firewall [3A12]). **BL** = inches from the centreline.
**Z** = inches above the propeller axis, square to the fuselage waterline (not to the ground). Metres are in brackets.

Checks on [DWG]: propeller 75.4 in, tail span 135.7 in, main track 100.7 in, computed MAC 59.3 in against the printed 58.8.
ELT antenna FS 122.4 and transponder antenna FS 87.1 against the equipment list's 122.0 and 86.3. The side view is drawn
nose up; I removed 6.2° (best fit to the level top view, uncertainty ±0.7°). An error of 0.7° moves the fin top by about 0.8 in.

## Overall

| Item | Book unit | Metres | Source | Conf |
|---|---|---|---|---|
| Span, over strobes | 36 ft 1 in | 11.00 | [IM] Fig 1-1; [SD] p. 4 | H |
| Wing area | 174 ft² (EASA prints 175.5) | 16.17 (16.30) m² | [IM] Fig 1-1; [EASA] | H |
| Length | 27 ft 2 in | 8.28 | [IM] Fig 1-1; [SD] p. 6 | H |
| Length, EASA | 26.92 ft | 8.205 | [EASA] | H |
| Length along the waterline, spinner tip to tail light | 316 in | 8.03 | [DWG] top view | M |
| Height, **marked MAX** | 8 ft 11 in | 2.72 | [IM] Fig 1-1 | H |
| Height, EASA | 7.73 ft | 2.357 | [EASA] | H |
| Tail span | 11 ft 4 in | 3.45 | [IM] Fig 1-1 | H |
| Wheelbase | 65 in | 1.651 | [IM] Fig 1-1 | H |
| Main track, tyre centres | 8 ft 4½ in | 2.553 | 172R list, avimaint; [DWG] agrees | M |
| Propeller | 76 in max, 75 in min | 1.930 / 1.905 | [3A12] | H |
| Propeller ground clearance | 11¼ in | 0.286 | [IM] Fig 1-1 | H |
| MAC; its leading edge | 58.8 in; FS 25.9 | 1.494; 0.658 | [3A12] | H |
| Main axle; nose axle | FS 58.2; FS −6.8 | 1.478; −0.173 | [IM] Section 6 arms | H |

Notes:
- 8 ft 11 in is a maximum (tail high, strut and tyres at their limits), so a parked model should be lower. With the book's
  11¼ in propeller clearance I derive **3.4° nose up** and a beacon top of about 8.4 ft (2.56 m). The drawing itself sits at
  about 6° and 7.7 ft (2.36 m), the EASA figure. Use 3 to 4°, and 2.4 to 2.6 m. L
- [SD] Fig I prints 25 ft 4 in on the side view, which disagrees with its own table (27 ft 2 in) and with the drawing's scale
  (26.9 ft). Ignore it.
- The 27 ft 2 in length is close to the slant distance from spinner tip to tail light. A model built level should measure
  about 8.03 m along its own axis, or 8.2 m in the parked attitude.

## Wing

| Item | Inches / degrees | Metres | Source | Conf |
|---|---|---|---|---|
| Section, root | NACA 2412, drooped ("camber lift") nose | | 172 design paper; [SD] names the nose | L |
| Inboard chord, constant to BL 100.5 | 63.6 | 1.615 (to 2.55) | [DWG] | M |
| Chord at the tip joint, BL 208 | 44.6 | 1.133 (at 5.28) | [DWG] | M |
| Outer panel: leading edge sweeps **back** | 5.1 | 0.130 | [DWG] | M |
| Outer panel: trailing edge comes **forward** | 13.8 | 0.351 | [DWG] | M |
| Root leading edge | FS 24.7 to 25.7 | 0.63 to 0.65 | [DWG] | M |
| Root leading edge height; highest point | Z 28.0; Z 36.2 at FS 40 | 0.71; 0.92 | [DWG] | M |
| Wing to fuselage joint; tip rib | BL 23.6; BL 208.0 | 0.600; 5.283 | [DWG]; maintenance manual ch. 6 (search extract) | M |
| Dihedral | 1°44′ | | 172 design paper; [DWG] top skin 1.44° | L |
| Incidence, root; tip | +1°30′; −1°30′ | | 172 design paper | L |
| Washout | **3°37′** (1996 on, so the 172S); 3°00′ (1977–86); 3°37′ (1976) | | Structural Repair Manual SESR04 57-22-00 p. 601; service manuals D2065-3-13 and 1976, 18-8 | H |
| Tailplane incidence | −3°30′, no twist | | the same service manuals, 18-8 (1976–86) | M |

- Leading edge is straight and square to the fuselage inboard, with one break at BL 100.5. Both edges taper outboard.
- The underside rises 1.25° inboard and 2.4° outboard [DWG]: the outer panel thins toward the tip. M
- The drawing gives the root chord line about 2.0° nose up to the waterline, which supports +1.5°. M
- Twist is in the outer panel only: no twist from the root to the lift strut station, all of it between there and the tip rib. H (service manuals 18-8)
- The model uses +1°30′ at the root and 3°37′ of washout, so about −2°07′ at the tip rib (`tools/blender/c172_hires/incidence.py`).
- Tip: a separate moulded cap, about 8 in (0.2 m) wide, upper surface curving down to a low outer edge ("conical camber"
  [SD]). It carries the nav light and strobe on its leading corner, under a clear cover [PH]. M
- Upper skin seam at the rear spar, 22.8 in (0.58 m) ahead of the inboard trailing edge. Leading edge skin depth 8.9 in. M
- Tank panel BL 23.6 to 71.8 (0.60 to 1.82 m). Filler cap BL 34.5, 16 in aft of the leading edge (FS 41), both wings. M

### Strut

One strut a side. Lower end at the base of the forward door post [IM] 7-5: BL 20.5, FS 27.7, Z −20 (0.52, 0.70, −0.51 m).
Upper end BL 96.6, FS 34.7, Z 25.5 (2.45, 0.88, 0.65 m). It leans **aft going up** by about 7 in. Length 89 in (2.26 m), chord 5 in
(0.13 m), thickness 2 in (0.05 m), streamlined section, moulded cuffs at both ends [DWG][PH]. Refuelling step and handle on
the strut and fuselage [SD]. M

### Flaps and ailerons

| Item | Inches / degrees | Metres | Source | Conf |
|---|---|---|---|---|
| Flap span | BL 20.5 to 100.5 | 0.52 to 2.55 | [DWG] | M |
| Flap area, both | 21.2 ft² → mean chord 19 in | 1.97 m² → 0.48 | design paper; derived | L |
| Flap chord showing aft of the top skin | 13.1 | 0.333 | [DWG] | M |
| Flap travel | 0 to 30, +0/−2 | | [3A12] | H |
| Aileron span | BL 100.5 to 207.6 | 2.55 to 5.27 | [DWG] | M |
| Aileron chord, nearly constant | 9.8 | 0.25 | [DWG] | M |
| Aileron area, both | 18.3 ft² | 1.70 m² | design paper | L |
| Aileron travel | 20 up, 15 down, ±1 | | [3A12] | H |

Flaps are single slotted [IM] 7-5 and move aft and down on tracks; two track brackets a flap show underneath [PH]. The flap's
front third is smooth and only its rear part is corrugated underneath [PH]. Aileron and flap trailing edges meet at BL 100.5.

## Tail

| Item | Inches / degrees | Metres | Source | Conf |
|---|---|---|---|---|
| Tailplane and elevator chord at BL 9 | 48.5 | 1.23 | [DWG] | M |
| Chord at BL 63 | 30 | 0.76 | [DWG] | M |
| Leading edge root; hinge line | FS 200.4; FS 228.8 (straight, square to centreline) | 5.09; 5.81 | [DWG] | M |
| Leading edge sweep | 10.7 | | [DWG] | M |
| Height of the tailplane | Z 8 to 10 | 0.20 to 0.26 | [DWG] | M |
| Elevator chord aft of hinge, inboard; tip | 20.9; 13 | 0.53; 0.33 | [DWG] | M |
| Balance horn at each tip | BL 60 to 68, 7 in ahead of the hinge | 1.52 to 1.73, 0.18 | [DWG]; [IM] 7-6 | M |
| Elevator travel | 28 up, 23 down, +1/−0 | | [3A12] | H |
| Trim tab, **right elevator only** | BL 14 to 52, chord 6 → 4 | 0.36 to 1.32, 0.15 → 0.10 | [DWG]; [IM] 7-6 | M |
| Trim tab travel | 22 up, 19 down, +1/−0 | | [3A12] | H |
| Tail section | NACA 0012 tailplane, 0009 fin | | drag study (search extract) | L |
| Tailplane incidence | not published; about −3.4 (4.9 below the wing root in the drawing) | | [DWG] derived | L |

| Fin and rudder (side view, waterline level) | FS / Z in inches | x / z in metres | Conf |
|---|---|---|---|
| Dorsal fin starts | 122 / 16.0 | 3.11 / 0.41 | M |
| Dorsal ends its nearly straight run | 195 / 27.0 | 4.96 / 0.69 | M |
| Dorsal meets the fin leading edge | 210 / 33.3 | 5.33 / 0.85 | M |
| Fin tip, leading edge; highest point | 239 / 67.5; 243 / 68.9 | 6.08 / 1.72; 6.17 / 1.75 | M |
| Rudder hinge, top; bottom | 254 / 60.8; 230 / 14.3 | 6.45 / 1.54; 5.84 / 0.36 | M |
| Rudder trailing edge, top; bottom | 266 / 67.3; 248 / 6.4 | 6.76 / 1.71; 6.31 / 0.16 | M |
| Rudder lower corner, forward | 230 / 1.0 | 5.83 / 0.03 | M |

- From vertical: fin leading edge 41°, hinge line 27.4°, rudder trailing edge 16.5° [DWG]. M. The data sheet gives rudder travel both
  ways, 16°10′ parallel to the waterline and 17°44′ square to the hinge, ±1 [3A12]. H
- Rudder chord along the waterline: 21 in (0.53 m) low, 10 in (0.26 m) near the top. Fin thickness 3.6 in at the base, 2.2 in at the tip. M
- The rudder top runs forward over the fin as a balance horn. Its skin is **smooth wraparound, not corrugated**. A fixed
  bent-metal tab sits at the base of its trailing edge, about 4 × 9 in [IM] 7-6, [DWG]. H for the form
- The rudder reaches below the elevator, behind the end of the tailcone [PH].

## Fuselage

| Station (inches) | Half width BL | Top Z | Bottom Z | Metres (x, half width, top, bottom) |
|---|---|---|---|---|
| Spinner tip, FS −51.4 | 0 | 0 | 0 | −1.31, 0, 0, 0 |
| Spinner base, FS −36.7 | 5.6 | 5.6 | −5.6 | −0.93, 0.14, 0.14, −0.14 |
| Nose bowl seam, FS −31.8 (top), −28.4 (bottom) | 16.7 | 6.9 | −15.4 | −0.81/−0.72, 0.42, 0.18, −0.39 |
| Firewall line, FS 0 | 20.5 | 12.3 | −24.9 | 0, 0.52, 0.31, −0.63 |
| Windscreen base, FS 7.4 | 20.5 | 13.6 | −25 | 0.19, 0.52, 0.35, −0.64 |
| Strut foot, FS 28 | 21.6 | wing | −26.0 | 0.72, 0.55, wing, −0.66 |
| Main gear, FS 63 | 21.6 | wing | −22.8 | 1.60, 0.55, wing, −0.58 |
| Rear window, FS 93 (top edge), 103 (lower corner) | 18 | 23.7 | about −19 | 2.36/2.61, 0.46, 0.60, −0.48 |
| Tailcone top starts, FS 113 | | 16.1 | about −17 | 2.86, –, 0.41, −0.43 |
| Tailcone end, FS 229 | | tail | 0 | 5.81, –, tail, 0 |

All [DWG], M. Greatest width 43.3 in (1.10 m). The belly is almost flat to the main gear, then rises in a straight line to the tail.

- **Cowl**: two cooling inlets, each about 8.5 × 6.7 in, BL 5.5 to 14, either side of the spinner. One rectangular induction intake
  7.1 × 3.6 in in a scoop 11 in wide, centred 14.6 in below the propeller axis. No light in the nose bowl on the 172S [IM][PH]. Air
  leaves through one opening at the bottom rear; there are no cowl flaps [IM] 7-36. Oil door on the top right [IM] 7-34. M
- The cowl's rear seam is **not vertical**: FS 3.5 at the top, then from Z −2 it steps forward to FS −0.1 and drops to the bottom. M
- **Exhaust**: one stub, lower cowl, 11 in right of the centreline, pointing down and slightly aft. M
- **Windscreen**: one piece, base FS 7.4 / Z 13.6, top FS 25.7 / Z 28 at the wing leading edge. Lower side corner FS 25 / Z 8. M
- **Door**, one each side: opening FS 30.4 to 66.7, sill Z −17.6. Height 40.5 in at the front, 39 in at the rear; width 32.5 in at the
  top, 37 in at the bottom [SD] p. 5. H for the sizes. The front window lower edge is at Z 7.2. Both door windows hinge open on later S
  models [SD]; recessed handle just under the window, near the rear
  edge [IM] 7-26, [PH].
- **Rear side window** FS 68.5 to 96.4, Z 9.6 to 20.4, its rear edge a half-round [PH]. **Rear window** ("Omni-Vision", wraps round):
  35.9 in (0.91 m) wide, FS 92.9 / Z 23.7 down to FS 111 / Z 16.5. M
- **Baggage door**, left side only: FS 91.1 to 107.5, Z −14 to 7.5; 22 in high at the front, 21 in at the rear, 15.3 in wide [SD] p. 5. H
- **Cabin** inside: 48 in (1.22 m) high, 39.5 in (1.00 m) wide at the lower window line, 142 in firewall to aft bulkhead [SD] p. 5. H
- **Steps**: a fixed cabin step under each door and a step on each main gear leg [IM][SD]. H

## Landing gear

| Item | Inches | Metres | Source | Conf |
|---|---|---|---|---|
| Main tyre 6.00-6, 6 ply: diameter; width (new) | 16.8–17.5; 5.9–6.3 | 0.427–0.445; 0.150–0.160 | [GY] | H |
| Main tyre radius under rated load | 6.9 | 0.175 | [GY] | H |
| Nose tyre 5.00-5, 6 ply: diameter; width (new) | 13.65–14.2; 4.65–4.95 | 0.347–0.361; 0.118–0.126 | [GY] | H |
| Nose tyre radius under rated load | 5.7 | 0.145 | [GY] | H |
| Rim diameters | 6; 5 | 0.152; 0.127 | [GY] | H |
| Main fairing, length × height | 35.6 × 12.6 | 0.90 × 0.32 | [DWG] | M |
| Nose fairing, length × height | 32 × 11.2 | 0.81 × 0.28 | [DWG] | M |
| Leg slope below horizontal, front view | 23.6° | | [DWG] | M |
| Wheel camber; toe-in, empty aircraft | 2 to 4°; 0 to 0.18 in | | 172R list, avimaint | L |

- Mains: tapered **tubular** spring steel, not a flat leaf [IM] 7-22. They leave the fuselage at the rear door posts. The
  drawing makes them about 1.5 in (38 mm) across. A disc brake sits inboard of each wheel. H for the type
- Nose: air and oil strut, about 2 in (0.05 m) of chrome showing when parked [IM] Fig 1-1. The torque
  links sit behind the strut [PH]; no shimmy damper detail was found. Steers about 10° each way by pedals, 30° with braking [IM] 7-20.
- **Fairings**: sources disagree. [IM] Section 7 calls them standard; its equipment list codes them as an addition (32-03-A) and [SD]
  says "Optional Wheel Fairings Shown". The aircraft in [PH] flies without any. Offer both; either is right.
- Fairing set: a two-piece shell, a brake fairing (FS 55.6) and a mounting plate on each main wheel; the nose fairing also wraps the strut.

## Propeller and spinner

McCauley 1A170E/JHA7660: two blades, one forged aluminium piece, fixed pitch, 76 in diameter, 60 in nominal pitch (the last two digits
of 7660). Hub face FS −38.4, 3.5 in spacer behind it [IM] Section 6. H. Blades grey or black with coloured tips; no primary source
for the paint. Spinner drawing 0550236 [3A12], polished metal [SD]: 11.2 in (0.284 m) across, 14.8 in (0.376 m) long, a straight-sided
cone with a small round nose [DWG][PH]. M

Pitch gives a blade angle check: 60 in at 75 % radius (28.5 in) is 18.5°; near the hub it is much steeper, at the tip 14.1°. Derived.

## Lights, antennas, ports

| Item | Where | FS | Source | Conf |
|---|---|---|---|---|
| Nav lights and strobes | leading corner of each tip; red left, green right | 43.3 | [IM] eq. list | H |
| Tail light, white | top of the rudder trailing edge, Z 66 | 267 | [IM]; [DWG] | H |
| Beacon, red flashing | top of the fin, Z 69 | 245 | [IM]; [DWG] | H |
| Landing and taxi pair | **left** leading edge, BL 102.7 to 116.2, just outboard of the strut, clear cover | 28.7 | [IM]; [DWG]; [PH] | H |
| Same, later aircraft | LED pair in **both** wings, by 172S11662 (2015) | | [SD] | H |
| Courtesy lights | one under each wing | 61.0 | [IM] | H |
| Pitot, heated | under the left wing, BL 66 | 28.0 | [IM]; [DWG]; [PH] | H |
| Stall warning inlet | left leading edge, BL 92 | 28.5 | [IM]; [DWG] | H |
| Fuel vent | under the left wing by the strut | | [IM] 7-41 | H |
| Static port | left side, Z −4 | 9.8 | [DWG]; [IM] 7-59 | M |
| Cabin air inlets | leading edge near the root, both sides, BL 30 | | [DWG] | M |
| COM/GPS antennas | two swept whips on the cabin roof | 61.2 (drawn 66) | [IM]; [DWG] | H |
| VOR/GS antenna | a rod each side of the fin top, 17.6 in long, swept back 45° | | [IM]; [DWG] | M |
| Transponder; DME; marker | under cabin; under tailcone; under tailcone | 86.3; 114.5; 129.0 | [IM] eq. list | H |
| ELT whip | top of the tailcone, 7 in off centre | 122.0 | [IM]; [DWG] | H |
| Outside air probe | cabin roof | 41.5 | [IM] eq. list | H |
| External power door | left cowl near the firewall | | [IM] | H |
| Tie-downs | one a wing (by the strut), one under the tail at FS 228, one at the nose | | [SD]; [DWG] | H |
| Fuel drains | five a wing, plus strainer, selector and reservoir under the belly | | [SD]; [IM] 4-10 | H |

- The equipment list gives the beacon arm as 204.7, but the drawing puts the lamp at FS 245. Use the drawing; the reason for 204.7 is not known.
- **Static wicks**: a set of **10** [IM] item 23-01-S. The photograph shows 2 at each wing tip's trailing edge, 3 on the left elevator,
  2 on the right elevator (outboard of the tab) and 1 half way up the rudder: ten. M (one aircraft)
- The top view in [SD] shows some wing and cowl items mirrored against its own front view and the text. Sides here follow the text and the front view.

## Skin and markings

- Corrugated ("V" beads running fore and aft): **ailerons, flaps, elevators and trim tab**, top and bottom, pitch about 3.0 in (76 mm)
  [IM] 7-5/7-6, [DWG]. Not corrugated: rudder, fin, tailplane, wing skins, fuselage. H
- Skins are riveted aluminium, wing ribs and spar lines show as rivet rows; dimpled flush rivets are not claimed anywhere. The rivet pitch
  is not published. L
- Base paint is overall white polyurethane with stripes; spinner polished [SD]. H
- Outside placards ([IM] Section 2): fuel grade and capacity at each filler (100LL/100, 26.5 gal usable, 17.5 to the tab), oil 8 qt at the
  dipstick, baggage limits inside the baggage door, strut filling instructions on the nose strut. H

## Could not be found

- The Maintenance Manual's own station and dimension tables (chapter 6) and the parts catalogue: sites refuse automated reading.
- A primary value for section, dihedral or root incidence (looked in TCDS 3A12, Maintenance Manual 172RMM, the repair manual and both service manuals): all come from secondary papers or the drawing.
- The serial where the landing light went from the left wing to both wings: only "by 172S11662".
- Blade planform and thickness, leg diameter from a parts list, nose strut diameter, shimmy damper size, rivet spacing.
- The whip and rod lengths in inches from a primary source; those above are drawn lengths.
