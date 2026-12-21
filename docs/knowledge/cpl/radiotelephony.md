# Radiotelephony (RTR(A) / R/T procedures)

Syllabus: DGCA-SYL §2.1.7 (procedures and phraseology, communication failure, signals) and App C §3.2–3.3 (VFR and IFR communications).

Sources:
- D4444 Ch 12 (R: 12.3.4.11–16, 12.4.3).
- D9432 Manual of Radiotelephony, K.
- A10 Vol II Ch 5, K.
- AIP-ENR1.1, ENR1.6, ENR1.7 (R).

## Alphabet and numbers (A10 Vol II / D9432, K)

**Alphabet**: Alfa, Bravo, Charlie, Delta, Echo, Foxtrot, Golf, Hotel, India, Juliett, Kilo, Lima, Mike, November, Oscar, Papa, Quebec, Romeo, Sierra, Tango, Uniform, Victor, Whiskey, X-ray, Yankee, Zulu.

**Numbers**:
- Zero, Wun, Too, **Tree**, Fower, **Fife**, Six, Seven, Ait, **Niner**.
- "Decimal", "hundred", "thousand".

**Transmitting numbers** (D9432, K):

| Item | Rule | Example |
|---|---|---|
| Call-sign digits, headings, wind, SSR codes, frequencies | digit by digit | wind "two seven zero degrees one two knots" |
| Altitudes and heights | whole hundreds and thousands | "two thousand five hundred"; "flight level one zero zero" |
| QNH | digit by digit | "QNH one zero zero four"; below 1000, "QNH niner niner eight" |
| Runway | digit by digit, with left/right/centre | — |
| Frequencies | six digits with "decimal". If the last two are zero, only the first four. Same for 8.33 kHz channels (D9432, K) | — |
| Time | minutes only, unless confusion is possible; then hours and minutes, UTC | — |

## Standard words (D9432 Ch 2, K)

| Word | Meaning |
|---|---|
| ACKNOWLEDGE | let me know you received and understood |
| AFFIRM | yes |
| APPROVED | permission granted |
| BREAK | separates parts of a message |
| BREAK BREAK | separates messages to different aircraft in a busy environment |
| CANCEL | annul the previous clearance |
| CHECK | examine a system or procedure |
| CLEARED | authorised to proceed under the conditions given |
| CONFIRM | I request verification |
| CONTACT | establish communications with |
| CORRECT | true, accurate |
| CORRECTION | an error was made; the correct version follows |
| DISREGARD | ignore |
| HOW DO YOU READ | readability check |
| I SAY AGAIN | repeating for clarity |
| MAINTAIN | continue as specified |
| MONITOR | listen out on |
| NEGATIVE | no / not correct / permission not granted |
| OUT | conversation ended, no reply expected (not used on VHF normally) |
| OVER | reply expected |
| READ BACK | repeat all or part of this message |
| RECLEARED | a change has been made to the last clearance |
| REPORT | pass the following information |
| REQUEST | I should like to know / obtain |
| ROGER | I have received all your last transmission. Never an answer to a question needing READ BACK, AFFIRM or NEGATIVE. |
| SAY AGAIN | repeat all or part of the last transmission |
| SPEAK SLOWER | — |
| STANDBY | wait and I will call you |
| UNABLE | I cannot comply |
| WILCO | understood and will comply |
| WORDS TWICE | as a request: communication is difficult, send each word twice; as information: I will send each word twice |

**Readability scale**:
1. Unreadable.
2. Readable now and then.
3. Readable but with difficulty.
4. Readable.
5. Perfectly readable.

## Call signs (D9432, K)

- **Registration**: the full call sign on first contact, e.g. "VT-ABC" spoken as "Victor Tango Alfa Bravo Charlie".
  - After ATC has abbreviated it, use the first character plus at least the last two: "VBC" / "Victor Bravo Charlie".
- **Airline**: telephony designator + flight number ("Air India one two three").
- **"HEAVY"** for 136 t and above on first contact (AIP-ENR1.1, R).
- **Ground stations**: the location plus a suffix:

  | Suffix | Unit |
  |---|---|
  | CONTROL | ACC |
  | RADAR | radar |
  | APPROACH | approach |
  | ARRIVAL / DEPARTURE | arrival / departure radar |
  | TOWER | aerodrome control |
  | GROUND | ground movement |
  | DELIVERY | clearance delivery |
  | INFORMATION | FIS |
  | RADIO | aeronautical station |
  | APRON | apron management |

## Message categories, in order of priority (A10 Vol II 5.1.8, K)

1. Distress (MAYDAY).
2. Urgency (PAN PAN), including medical transport (PAN PAN MEDICAL).
3. Direction-finding messages.
4. Flight safety messages: ATC, position reports, urgent messages from the operator.
5. Meteorological messages.
6. Flight regularity messages.

## Read-back (D4444 4.5.7.5, K; AIP-ENR1.7, R)

Read back:
- ATC route clearances;
- clearances and instructions to enter, land on, take off from, hold short of, cross, taxi or backtrack on a runway;
- runway in use;
- **altimeter settings** (AIP-ENR1.7 §2.4.1);
- **SSR codes**;
- **level instructions** (§5.1);
- heading and speed instructions;
- transition levels.

End the read-back with the call sign. The controller corrects any error.

## Aerodrome phraseology (D4444 12.3.4, R)

| Phase | Phrase |
|---|---|
| Line-up | "LINE UP [AND WAIT]"; "LINE UP RUNWAY (number)"; conditional "(condition) LINE UP (reiterate condition)" (12.3.4.10 f–i) |
| Take-off | "RUNWAY (number) CLEARED FOR TAKE-OFF [REPORT AIRBORNE]"; "TAKE OFF IMMEDIATELY OR VACATE RUNWAY" (12.3.4.11) |
| Circuit | pilot reports "DOWNWIND", "BASE", "FINAL". "LONG FINAL" if turning onto final more than 4 NM out (8 NM straight-in); "FINAL" at 4 NM (12.3.4.14–15) |
| Landing | "RUNWAY (number) CLEARED TO LAND" (12.3.4.16) |
| After landing | "VACATE RUNWAY", "RUNWAY VACATED", "WHEN VACATED CONTACT GROUND (frequency)" |
| Frequency change | "FREQUENCY CHANGE APPROVED" (12.3.x) |
| Transponder | "SQUAWK (code)", "SQUAWK IDENT", "SQUAWK STANDBY", "SQUAWK MAYDAY", "STOP SQUAWK", "SQUAWK CHARLIE". There is **no "SQUAWK VFR"** (12.4.3). |

## Communication failure (AIP-ENR1.1, R; A2 3.6.5, K)

- Squawk **7600**. Listen on the frequency and on the navaid voice channels.
- **Transmit blind** twice, prefixed "TRANSMITTING BLIND".
- **In VMC**:
  - continue in VMC;
  - land at the nearest suitable aerodrome;
  - report arrival to ATS.
- **In IMC**: the 7 min / 20 min rules in airspace_ats_india.md.
- At an aerodrome: watch for light signals (sar_interception_signals.md).
- Receiver working but transmitter failed: ATC asks for IDENT or a turn to acknowledge.

## Distress and urgency (A10 Vol II 5.3, K; D4444 Ch 15)

- **MAYDAY MAYDAY MAYDAY**, then:
  1. name of the station addressed;
  2. call sign;
  3. nature of the emergency;
  4. intention of the PIC;
  5. position, level, heading;
  6. any other useful information (persons on board, endurance).
- **PAN PAN PAN PAN PAN PAN** (said three times), same contents.
- **Initial frequency**: the one in use. Otherwise 121.5 MHz.
- Squawk 7700.
- **Radio silence**: the station in control may impose "STOP TRANSMITTING – MAYDAY".
  - Cancel the distress with "DISTRESS TRAFFIC ENDED".
- **Relay**: "MAYDAY RELAY".

## Q-codes in R/T (A10 / Doc 8400, K)

| Code | Meaning |
|---|---|
| QDM | magnetic heading (zero wind) to the station |
| QDR | magnetic bearing from the station |
| QTE | true bearing from the station |
| QUJ | true track to the station |
| QFE | aerodrome-level pressure |
| QNH | altimeter subscale setting to show elevation on the ground |
| QFF | MSL pressure |
| QNE | the altimeter reading at touchdown with 1013.2 set (pressure altitude) |
| QGH | controlled descent through cloud using D/F |
| QTF | position by D/F |

## VHF propagation and frequency allocation (DGCA-SYL App C §3.2 f, §3.3 f)

- **VHF COM band**: 117.975–137 MHz, AM.
  - Channel spacing is 25 kHz. 8.33 kHz is used in Europe; not found in the Indian AIP pages read here.
  - **121.5 MHz** is the emergency frequency.
  - **123.45 MHz** is air-to-air in some regions (K; the India value was not checked).
- **Propagation**: line of sight (radio_navigation.md, 1.23·(√h₁ + √h₂) NM).
  - Terrain shadows reception: Leh's published R/T range is limited to 40 NM VHF and 25 NM UHF (AIP-AD2 VILH).
- **Designated operational coverage**: each frequency is protected only within its published service volume (A10 Vol V, K).
  - Outside it, expect interference from distant stations on the same frequency.
- **HF**: sky-wave for oceanic and remote areas. SELCAL. Frequency depends on time of day (higher by day, lower by night).

## Morse code (DGCA-SYL App C §3.3 g; ITU, K)

Used to identify navaids by ear; the pilot must check the ident before use (radio_navigation.md).

| A ·− | B −··· | C −·−· | D −·· | E · | F ··−· | G −−· |
|---|---|---|---|---|---|---|
| H ···· | I ·· | J ·−−− | K −·− | L ·−·· | M −− | N −· |
| O −−− | P ·−−· | Q −−·− | R ·−· | S ··· | T − | U ··− |
| V ···− | W ·−− | X −··− | Y −·−− | Z −−·· | | |

**Digits**:

| Digit | Code |
|---|---|
| 1 | ·−−−− |
| 2 | ··−−− |
| 3 | ···−− |
| 4 | ····− |
| 5 | ····· |
| 6 | −···· |
| 7 | −−··· |
| 8 | −−−·· |
| 9 | −−−−· |
| 0 | −−−−− |

**Examples**:
- An ILS ident is prefixed "I" (··).
- A navaid under test or maintenance transmits a test ident (TST) or no ident: do not use it.

## In the sim

game/atc/phraseology.json, atc_speech.gd. Details in FINDINGS.md.

**Correct**:
- ICAO digits (tree, fife, niner, decimal);
- QNH digit by digit (probe: 998 is spoken "niner niner eight");
- "LINE UP AND WAIT";
- "wind …, runway …, cleared for takeoff";
- "FREQUENCY CHANGE APPROVED";
- registration call sign spelled phonetically.

**Differs**:
- "squawk VFR" (F-12);
- "report final" requested at 5.5 NM (F-10);
- no MAYDAY/PAN/7700/7500 exchanges (F-13);
- ATIS without observation time and transition level (F-11);
- wind true, not magnetic (F-06);
- gust, calm and visibility wording (F-09a).
