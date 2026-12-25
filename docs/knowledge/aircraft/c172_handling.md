# Cessna 172S: handling, limits in manoeuvres, steam panel

Source keys as in c172_procedures.md, plus **[3A12]** FAA type data sheet, **[SI1497A]** Lycoming training instruction, **[EAA]**
engine cooling article. "Derived" means our own arithmetic. The stall table is in c172_performance.md and is not repeated.

## Stalls ([IM] 4-39, Fig 5-3)

- Conventional. The horn sounds 5–10 kt before the stall in every configuration. A normal recovery loses up to 230 ft.
- **45° bank is published**: flaps up 57 KIAS / 63 KCAS; 10° 50 / 59; FULL 48 / 57 (aft CG). This closes the gap noted in FINDINGS.md.
- **CG changes the stall only with flaps 10°**: forward CG is 1–2 kt higher (45°: 51 / 61 against 50 / 59 KIAS / KCAS). Flaps up and
  FULL are identical in the table. So a forward-to-aft split of more than 2 kt would be wrong.
- Buffet strength, wing drop and pitch break: not described in the manual.

## Spins ([IM] 3 and 4-39 to 4-41)

| Item | Value |
|---|---|
| Allowed | utility category only: 2,200 lb at most, aft limit 40.5 in, rear seats and baggage empty |
| Flaps | intentional spins with flaps down are prohibited |
| Entry | power idle, slow deceleration, full up elevator and full rudder just before the break; aileron with the spin or a little power helps if it will not enter |
| Hold | both controls full; letting go turns it into a spiral |
| First two turns | rotation speeds up and the nose is steep |
| Beyond 2–3 turns | tends to become a spiral, most often to the right, and speed rises |
| Recovery | within ¼ turn after correct inputs, from a spin of up to 2 turns |
| Height, one turn with recovery | at least 1,000 ft |
| Height, six turns with recovery | a little more than twice that; enter at 6,000 ft AGL |
| Recover by | 4,000 ft AGL (advice) |

Recovery: idle, ailerons neutral, full opposite rudder, then brisk forward yoke as the rudder reaches its stop (full down may be
needed at aft CG). Hold until rotation stops, centre the rudder, ease out. If the direction is unclear, read it from the turn
coordinator's aircraft symbol.

Secondary figures, trainers in general: about 1,000 ft for the first turn, 500 ft for each later one (search extracts). Turn rate in
degrees per second and spin airspeed: not found.

## Manoeuvre limits ([IM] Section 2)

| Manoeuvre | Entry | Category |
|---|---|---|
| Chandelle, lazy eight | 105 KIAS | normal and utility |
| Steep turn | 95 KIAS; 60° at most in the normal category | both |
| Stall, except whip stall | slow deceleration | both |
| Spin | slow deceleration | utility |

No abrupt control use above the manoeuvring speed for the weight. The aircraft is clean: speed builds fast with the nose down.

## Slips and flaps

- No limit on slips with flaps was found in the manual. Steep slips with more than 20° can make the elevator oscillate slightly at approach speed;
  control is not affected [IM].
- Do not slip or skid more than 30 s with one tank dry. With a tank at a quarter or less, long uncoordinated flight can uncover its
  outlet [IM] Section 2.
- Flap extension and retraction time: **not found** in any manufacturer text. One forum report gives almost 8 s from 40° up on an older 172L,
  which is a different flap range. Treat the sim's 4 s as an estimate.
- Flap lever: slide right to pass the 10° and 20° stops. A pointer shows the real position [R-IM] 7-13.

## Controls and trim

| Surface | Travel | Source |
|---|---|---|
| Ailerons | 20° up, 15° down | [3A12] |
| Elevator | 28° up, 23° down | [3A12] |
| Rudder | 16°10′ each way along the waterline, 17°44′ square to its hinge | [3A12] |
| Elevator trim tab, 172R and 172S | **22° up, 19° down** (28° / 13° belongs to older models) | [3A12] |
| Flaps | 0–30° | [3A12] |

Nose-wheel steering is by a spring link, so pedals feel soft when still. About 10° by pedals, 30° with brake.

## Engine temperatures

| Item | Normal | Limit | Source |
|---|---|---|---|
| Oil temperature | about 82 °C (180 °F); 88–93 °C is common; 71 °C (160 °F) wanted at least | 118 °C (245 °F) | [EAA]; limit [IM] |
| Cylinder heads | 182–204 °C (360–400 °F) in cruise; under 224 °C (435 °F) for long life | 260 °C (500 °F) | [EAA]; limit [IM] |
| EGT spread between cylinders | within 56 °C (100 °F) | | [IM] 4-34 |
| Oil pressure | 50–90 psi | 20 min, 115 max | [IM] |

The steam panel has no cylinder-head gauge. [EAA] writes for homebuilt Lycomings, so its typical values are a guide.

## Steam panel layout ([R-IM] Fig 7-2)

- **Far left, two by two**: fuel quantity and EGT/fuel flow above; oil temperature/pressure and suction/ammeter below. The digital clock with
  outside temperature and volts sits above them. Avionics breakers run along the bottom.
- **Six flight instruments**: airspeed, attitude, altimeter over turn coordinator, directional gyro, vertical speed.
- **Tachometer**: below the vertical speed indicator, **right** of the pilot's yoke. Hour meter in its lower face.
- **Column right of the six**: two course indicators, then the ADF needle.
- **Radio stack**: audio panel, GPS, NAV/COM 1, NAV/COM 2, ADF, transponder.
- **Annunciator**: a strip above the altimeter, with its TST / DAY / DIM switch beside it.
- **Lower left**: magneto key, master, breakers over switches, avionics master. **Lower centre**: dimmers, throttle, alternate static, mixture.
  **Lower right**: flap lever, cabin heat, cabin air, glove box.
- **Pedestal**: trim wheel, microphone, fuel shutoff knob, selector.

## Steam gauge markings for the 172S

| Gauge | Marking | Confidence |
|---|---|---|
| Airspeed | white 40–85, green 48–129, yellow 129–163, red 163 KIAS | [IM], high |
| Tachometer | green to 2,500 / 2,600 / 2,700 at sea level / 5,000 / 10,000 ft from 2,100; red 2,700 | [IM]; a 180 hp 172R supplement has the same arcs (search extract) |
| Fuel flow | 0–12 GPH green | same two sources |
| Suction | green 4.5–5.5 inHg; can read 4.0 at 20,000 ft and still be enough | [R-IM] |
| Oil | temperature green 100–245 °F; pressure red 20, green 50–90, red 115 psi | [IM], [R-IM] agree |

## Annunciators, steam panel ([R-IM] Section 7)

New lamps flash about 10 s, then stay on. The pilot cannot cancel them.

| Lamp | Colour | When |
|---|---|---|
| L LOW FUEL R | amber | that tank below about 5 gal for 60 s, or its sender has failed (needle goes to OFF) |
| OIL PRESS | red | below 20 psi. The same switch runs the hour meter |
| L VAC, VAC R | amber | that pump below 3.0 inHg |
| VOLTS | red | below 24.5 V |

## Avionics fit, steam panel ([R-IM] Sections 6 and 7)

- Standard: KX 155A NAV/COM with a KI 208 or KI 209A indicator, KT 76C transponder with encoder, KMA 26 audio panel and marker lamps,
  3000-11 emergency transmitter.
- Options: second NAV/COM, KLN 89 GPS, KR 87 ADF with KI 227, slaved HSI, KAP 140 autopilot. A DME is not in the list.

## Habits worth modelling

- The rudder tab is bent on the ground [IM] 7-6, so it can balance only one speed and power; there is no rudder trim in flight.
- Plugs foul after over-priming, long idling and long rich running [SI1497A]. It shows as slight roughness and a clear power loss on one
  magneto; leaning clears it [IM] 3-31.
- Hot days bring fuel vapour at idle: wandering fuel flow and rough running [IM] 4-38.
- The heading gyro drifts and needs resetting to the compass. The panel names it a directional gyro [R-IM].
- Pitot heat warms **only the tube**. The static port is not heated [R-IM]; blocked static needs the alternate source.
- Mains must touch first and the nose wheel is lowered with care, to spare the nose gear [IM] 4-46.
