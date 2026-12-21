# Human performance and limitations

Syllabus: DGCA-SYL App C §2 (basics, physiology, sensory illusions, health, psychology, CRM, stress, fatigue, automation).

Sources:
- PHAK Ch 17 (Aeromedical Factors), K.
- AIM Ch 8 (Medical Facts for Pilots), K.
- ICAO Doc 9683 Human Factors Training Manual, K.
- FAA AC 60-22 (Aeronautical Decision Making), K.
- Figures are those in these texts and were not re-read in this pass.

## The atmosphere and the body

**Gas laws**:
- **Boyle**: at constant temperature, gas volume ∝ 1/pressure. Trapped gas expands as you climb (ears, sinuses, gut, teeth).
- **Dalton**: total pressure is the sum of the partial pressures. The partial pressure of O₂ falls with altitude even though O₂ stays 21 %.
- **Henry**: dissolved gas ∝ partial pressure. This causes decompression sickness.

**Partial pressure of O₂**:
- about 160 mmHg at sea level (21 % of 760);
- at 18,000 ft total pressure is about half that (D7488, K).

## Hypoxia (PHAK Ch 17; AIM 8-1-2; K)

**Types**:
- **Hypoxic**: altitude.
- **Hypemic (anaemic)**: CO, anaemia, blood donation.
- **Stagnant**: circulation, g-forces.
- **Histotoxic**: alcohol, drugs.

**Symptoms**: personal, insidious, euphoric. They include:
- impaired judgement;
- cyanosis;
- tingling;
- headache;
- visual narrowing (night vision degrades from about 5000 ft at night);
- drowsiness.

**Time of useful consciousness** (AIM / PHAK table, K):

| Altitude | TUC |
|---|---|
| FL180 | 20–30 min |
| FL250 | 3–5 min |
| FL300 | 1–2 min |
| FL350 | 30–60 s |
| FL400 | 15–20 s |

It is roughly halved in rapid decompression or with exertion.

**Oxygen rules**: Indian rules (CAR Section 8, oxygen requirements) were not read in this pass; India values not verified. The US 14 CFR 91.211 gives:
- crew above 12,500 ft cabin for more than 30 min;
- crew at all times above 14,000 ft;
- passengers provided with oxygen above 15,000 ft.
- This is a cross-check only.

**Relevance to the sim**: the Leh field is at 10,839 ft. Climb-outs in the C172 from Leh reach altitudes where hypoxia applies.

## Hyperventilation (K)

- Over-breathing lowers CO₂. Causes: anxiety, stress.
- Symptoms resemble hypoxia: tingling, dizziness, muscle spasm.
- Remedy: slow breathing, talk aloud. If hypoxia is possible, use oxygen first.

## Decompression and barotrauma (K)

- **Decompression sickness**: the bends, chokes, creeps, staggers.
  - After SCUBA diving, wait before flying (AIM 8-1-2, K):
    - **12 h** after a dive needing no controlled ascent, if flying up to 8000 ft cabin;
    - **24 h** after a dive needing a controlled ascent;
    - 24 h above 8000 ft.
- **Barotrauma**: ears, sinus, teeth, gut.
  - Ears block mostly on **descent**. Use Valsalva. Do not fly with a cold.

## Vision (PHAK Ch 17; K)

- **Rods**: night vision, peripheral, black-and-white.
- **Cones**: colour, central, day.
- **Night blind spot**: in the centre (fovea). Use off-centre scanning about 10° off.
- **Dark adaptation**: about 30 min. Red light preserves it but hides red chart markings.
- **Empty field myopia**; the physiological blind spot.
- **Scanning**: 10° sectors, about 1 s each.
- **Collision**: an object with no relative motion is on a collision course.

## Spatial disorientation and illusions (PHAK Ch 17; AIM 8-1-5; K)

**Vestibular illusions**:
- Semicircular canals sense angular acceleration. Otoliths sense linear acceleration and gravity.
- **The leans**: a slow, unnoticed roll followed by a correction.
- **Graveyard spiral**: in a prolonged turn the sensation of turning fades.
- **Graveyard spin**.
- **Coriolis illusion**: moving the head during a turn. The most overwhelming.
- **Somatogravic illusion**: acceleration feels like pitch-up, e.g. in a go-around at night. Danger of pushing over.
- **Inversion illusion**.
- **Elevator illusion**.

**Visual illusions on approach**:

| Cause | Illusion | Result |
|---|---|---|
| Narrow or long runway | feels too high | approach flown low |
| Wide runway | feels too low | approach flown high |
| **Upsloping** runway or terrain | feels too high | approach flown **low** |
| Downsloping | feels too low | approach flown high |
| Featureless terrain, water, dark night ("black hole") | feels too high | approach flown low |
| Rain on windscreen | feels too high | flown low |
| Haze | objects look farther | flown low |
| Fog | feels pitched up | steepening |
| Ground lighting | false horizons | — |

**Relevance**: Leh is surrounded by mountains, with one-way operations. Calicut and Mangalore have table-top runways (see docs/knowledge/airports/).

**Prevention**: trust the instruments; avoid VFR into IMC.

## Health and fitness (K)

- **Alcohol**: impairs well past the hangover.
  - Indian rule: breath analysis and zero tolerance (CAR Section 5 Series F Part III, K; air_law_national.md).
  - ICAO / US rules: 8 h bottle to throttle and less than 0.04 % BAC (14 CFR 91.17).
- **Medication**: many over-the-counter drugs are disqualifying (antihistamines, etc.). Ask the aviation medical examiner.
- **Blood donation**: no flying for a period after it (24 h is common guidance, K).
- **CO poisoning**: from exhaust and heater leaks. Headache, then incapacitation. Detector, fresh air.
- Dehydration and heat: relevant on Indian summer ramps. Hypoglycaemia. Food poisoning.
- **Incapacitation**: obvious or subtle. Crew drills: 2-communication rule (K).

## Psychology, error and decision-making (Doc 9683; AC 60-22; K)

- **Information processing**: limited attention, short-term memory about 7 ± 2 items, expectation bias, confirmation bias.
- **Error models**: Reason's Swiss cheese; SHELL model (Software, Hardware, Environment, Liveware); TEM (threat and error management).
- **Decision models**: DECIDE; FOR-DEC.
- **Hazardous attitudes and antidotes** (FAA):

  | Attitude | Antidote |
  |---|---|
  | Anti-authority | "Follow the rules" |
  | Impulsivity | "Not so fast" |
  | Invulnerability | "It could happen to me" |
  | Macho | "Taking chances is foolish" |
  | Resignation | "I'm not helpless" |

- **CRM**: communication, assertiveness, workload management, briefing, situational awareness.
- **Stress**: the Yerkes-Dodson curve; acute and chronic stress; stress management.
- **Fatigue**: circadian rhythm, sleep debt, window of circadian low (about 02:00–06:00).
  - Flight and duty time limits: DGCA CAR Section 7 Series J Part III (K; not read).
- **Automation**: complacency, mode confusion, skill fade.
  - Use the appropriate level of automation; verify FMA changes.

## In the sim

No human-factors modelling is expected. Lessons and coaching (game/training/) were not audited for these topics.
