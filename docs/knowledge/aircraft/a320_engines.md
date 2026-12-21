# A320-200 (ceo): CFM56-5B4 engines, thrust levers, autothrust, APU

Grades: P = primary, A = Airbus document from a third-party host, S = secondary. Source keys at the end.
"not found" = no usable source; nothing here is guessed.

## Engine models on the A320  [TCDS-A] P

- CFM56-5B4 and -5B4/2 (data sheet EASA.E.003); -5B5/P and -5B6/P are also listed for the A320. IAE V2500-A5 on the -23x.
- The sim's engine is the CFM56-5B4.

## CFM56-5B4 ratings  [E003 §III, §IV] P

- Take-off thrust (sea level static): 12,010 daN (120.1 kN, 27,000 lbf class). Flat rated to ISA+30 (45 °C) for the -5B4;
  the /P1, /2P1, /3B1 variants are flat rated to 50 °C. Take-off thrust use limited to 5 min (10 min after an engine failure).
- Maximum continuous thrust: 10,840 daN (24,370 lbf) sea level static, flat rated to 25 °C.
- Maximum rotor speeds, all flight phases (all -5B models): N1 5,200 rpm (104 %); N2 15,183 rpm (105 %).
- At maximum continuous, the control limits N1 to 5,130 rpm (102.6 %).
- Minimum N2 in icing conditions: 58.8 % (8,500 rpm).

## Temperature, oil and fuel limits  [E003 §IV] P

- EGT (T49.5), -5B4 (non-/P): take-off 950 °C; maximum continuous 915 °C; start 725 °C.
- EGT, -5B4/P, /P1, /2P, /2P1, /3, /3B1: take-off 940 °C; maximum continuous 905 °C; start 725 °C; in-flight start 850 °C.
- Transient overshoot over the take-off EGT is permitted for a duration given in the Specific Operating Instructions (not public).
- Oil temperature: 140 °C steady take-off; 155 °C transient (15 min max); minimum for start −40 °C (type II oils).
- Oil pressure: minimum 89.6 kPa differential at idle (otherwise a function of N2).
- Fuel at the pump inlet: −54 to +54 °C, at least 34.4 kPa above vapour pressure.
- IDG drive: maximum 135 kW power extraction [E003] P.

## Idle and part-power values

- Ground idle N1 / N2, approach idle, maximum reverse N1: not found in a primary source.
- Hudson ditching flight (A320-214, CFM56-5B4/P, 68.7 t): "full takeoff power of 85 percent N1" in the NTSB narrative
  [NTSB pp.9-10] P (one flight, probably a reduced/FLEX value; not a rating).
- Cruise at M0.78 ISA (FCOM table quoted in GtGP; engine variant not stated): FL350, 64 t: N1 86.7 %, 1,182 kg/h per engine;
  60 t: N1 85.9 %, 1,137 kg/h; 50 t: N1 84.1 %, 1,044 kg/h [GtGP pp.147-148] P. See a320_performance.md.

## Start  (automatic start, ground)

- Ignition at 16 % N2, fuel at 22 % N2, start valve starts closing at 50 % N2 and is closed by about 50–56 % — S only
  (FCOM quoted on BAVirtual / flashcards; one training page says fuel at about 20 % and cut-out at 55 %).
- In-flight auto start with the master switch OFF and lever at idle: the fuel valve opens only when N2 is above 15 %
  (FCOM quoted) [NTSB p.57] P.
- Windmill relight: optimum 300 kt; master OFF then ON after 30 s without relight (US Airways QRH) [NTSB] P (operator QRH).
- Starter duty cycle (ceo): one auto start = one cycle; 15 s pause between cycles on the ground; 30 min cooling after
  3 failed cycles or 5 min of continuous cranking — S only.
- Start EGT limit 725 °C [E003] P.
- IDG supplies power only when N2 is "about 54 percent or more" [NTSB §1.6.5 p.13] P.

## Thrust levers  [CENIPA p.65] P

- Thrust lever angle (TLA) detents: TOGA 45°, FLX/MCT 35°, CL 25°, IDLE 0°, MAX REV −20°. (Report about an A320-233 with IAE
  engines; the lever hardware is common to the family.)
- The levers do not move under autothrust. A/THR works between IDLE and the lever position (CL or FLX/MCT) [CENIPA p.65] P.

## Reverse  [CENIPA p.~44] P unless noted

- The reverser deploys only when both main gears are compressed, a FADEC channel reads the reverse signal, and at least
  one SEC confirms TLA in reverse.
- Maximum reverse not below 70 kt; idle reverse allowed to a full stop; FCTM: at MAX REV below 60 kt engine stall may
  occur — S only (FCOM/FCTM quoted on PPRuNe).
- No go-around after reverser selection (FCTM) [AAIB 4/2025 G-EZGY] P.
- Reverser hydraulics: engine 1 on GREEN, engine 2 on YELLOW [SF04 figure] P.

## Autothrust and alpha floor

- Modes: with AP/FD off, SPEED/MACH; with AP/FD on, the A/THR mode follows the AP/FD vertical mode; THRUST modes hold a fixed
  thrust (CLB or IDLE); OP DES gives IDLE. With FD on, AP off, OP DES and speed at or below VLS − 2 kt, the FD bars
  disappear and A/THR reverts to SPEED [AAIB 8/2016 G-EZTE] P.
- Alpha floor: high-AOA protection that commands TOGA regardless of lever position; available from lift-off until 100 ft RA
  on approach; TOGA stays locked (TOGA LK) until the crew disconnects A/THR [AAIB 8/2016] P.
- Alpha floor angles per configuration (CONF 0: 9.5°, CONF 1/2: 15°, CONF 3: 14°, FULL: 13°), stick-deflection trigger
  (>14° nose up), inhibition above M0.6 — S only (FlyByWire A32NX docs, neo). No primary found.
- Certification rule (no values): alpha floor must not trigger at normal landing speeds or in normal manoeuvres and
  turbulence [EN SC F-1 §9] P.
- Ground spoilers deploy at touchdown only with both levers at IDLE; one lever at CL inhibits them, and autobrake needs
  ground-spoiler deployment [CENIPA pp.65-66] P.

## APU

- Approved APUs on the A320 [TCDS-A §6 pp.40-41] P:
  - Garrett GTCP 36-300(A) (Mod 20020).
  - Pratt & Whitney Rzeszow (APIC) APS 3200 (Mod 22562 or 35864).
  - Honeywell 131-9(A) (Mod 25888 or 37987).
- The APU burns the same fuels as the engines [TCDS-A §8] P.
- Dual engine failure checklist (operator QRH): start APU below FL250; APU bleed ON below FL200; APU-bleed-assisted start at
  green-dot speed [NTSB §1.17.1 pp.53-54] P (operator QRH).
- Battery-only APU start in flight up to 25,000 ft — S only (Scholz lecture notes, written for the A321; flashcards).
- APU generator 90 kVA, 400 Hz — S only.
- Not found in a primary source: APU EGT limits, rpm, start time, start attempts and cooling, bleed and electrical
  altitude limits, cool-down before shutdown. Secondary sources conflict and mix APU models; do not use them without an FCOM.

## Sources

- [E003] EASA TCDS E.003, CFM56-5B and CFM56-5C series engines, Issue 06, 9 January 2023.
  https://www.easa.europa.eu/en/downloads/7797/en
- [TCDS-A] EASA TCDS EASA.A.064, Issue 63, 24 Nov 2026. https://www.easa.europa.eu/en/downloads/16507/en
- [EN] EASA Explanatory Note to TCDS A.064, Annex I, Issue 25. https://www.easa.europa.eu/en/downloads/7397/en
- [NTSB] NTSB AAR-10/03, US Airways 1549 (A320-214), adopted 4 May 2010.
  https://www.ntsb.gov/investigations/AccidentReports/Reports/AAR1003.pdf
- [CENIPA] CENIPA Final Report A-67/CENIPA/2009, TAM 3054 (A320-233 PR-MBK), 17 July 2007.
  https://www.baaa-acro.com/sites/default/files/2021-05/PR-MBK.pdf
- [AAIB 8/2016] AAIB Bulletin 8/2016, A320-214 G-EZTE, EW/G2015/01/02.
  https://assets.publishing.service.gov.uk/media/578df05140f0b652dd00014c/Airbus_A320-214_G-EZTE_08-16.pdf
- [AAIB 4/2025] AAIB Bulletin 4/2025, A320-214 G-EZGY.
  https://assets.publishing.service.gov.uk/media/67f66daf555773bbf109e205/Airbus_A320-214_G-EZGY_04-25.pdf
- [SF04] Airbus Safety First #04, June 2007, "A320 – Dual hydraulic loss". https://skybrary.aero/sites/default/files/bookshelf/3819.pdf
- [GtGP] Airbus, "Getting to Grips with Aircraft Performance", January 2002. https://skybrary.aero/sites/default/files/bookshelf/2263.pdf
- S: FlyByWire A32NX docs (A320neo) https://docs.flybywiresim.com/pilots-corner/a32nx/a32nx-briefing/limitations/ ;
  Scholz, HAW Hamburg, ATA49 notes https://www.fzt.haw-hamburg.de/pers/Scholz/materialFS/FS-Notes-ATA49.pdf ; PPRuNe threads.
