# A320-200 (ceo): electrical, hydraulic, gear and brakes, pressurisation, fuel system

Grades: P = primary (Airbus, EASA, accident/incident reports; a report's quote of the FCOM counts as P for what it quotes),
A = Airbus document from a third-party host, S = secondary. Source keys at the end. "not found" = no usable source.

## Electrical

- Two main networks plus an essential network, each with 115/200 V AC and 28 V DC [AAIB 2/2008 §1.6.5.1] P.
- IDGs give three-phase 115/200 V, 400 Hz constant-frequency power to AC BUS 1 and AC BUS 2. AC BUS 1 feeds AC ESS through the
  AC ESS FEED contactor; AC ESS feeds AC ESS SHED [AAIB 2/2008 §1.6.5.2] P.
- DC: TR1 (from AC BUS 1) feeds DC BUS 1 and DC BAT; TR2 (from AC BUS 2) feeds DC BUS 2 and DC SVCE. DC ESS is normally fed from
  DC BAT and feeds DC ESS SHED [AAIB 2/2008 §1.6.5.2] P.
- Batteries: two 28 V DC, 23 Ah, permanently connected to HOT BUS 1 and 2; the battery charge limiter connects them to DC BAT
  to charge and disconnects them when charged [AAIB 2/2008 §1.6.5.2] P.
- One generator failed: both bus-tie contactors close and the other generator feeds both networks; a running APU generator
  replaces the failed one [AAIB 2/2008 §1.6.5.4] P.
- AC BUS 1 lost (classic aircraft): AC ESS and DC ESS unpowered until the crew selects AC ESS FEED to ALTN; automatic transfer is
  Mod 37317 (May 2007) [AAIB 2/2008] P.
- Both networks lost: the RAT drives the hydraulic emergency generator (constant-speed motor/generator on BLUE), which powers
  AC ESS and, through the ESS TR, DC ESS [AAIB 2/2008 §1.6.5.4] P.
- RAT deploys automatically when all electrical power is lost and airspeed is above 100 kt [NTSB §1.6.5] P.
- On batteries only, AC ESS SHED and DC ESS SHED are shed automatically; endurance: not given (about 30 min — S only)
  [AAIB 2/2008 §1.6.5.4] P.
- IDG output only when N2 is about 54 % or more [NTSB §1.6.5 p.13] P.
- External power: one receptacle, 90 kVA, three-phase 115/200 V 400 Hz, 2.55 m aft of the nose on the centreline [AC 5-4-4] P.
- IDG 90 kVA, APU generator 90 kVA, emergency generator 5 kVA (one flashcard 8.6 kVA), static inverter about 1 kVA, TR 200 A — S only.

## Hydraulics

- Three independent systems, GREEN, BLUE, YELLOW, 3,000 psi, not hydraulically connected [NTSB §1.6.5; SF04 pp.25-26] P.
- Pumps [BEA CS-TKP §2.1] P:
  - GREEN: engine-driven pump on engine 1.
  - BLUE: electric pump, RAT as back-up.
  - YELLOW: engine-driven pump on engine 2, an electric pump, and a hand pump.
- Engine pumps are driven from the N2 spool; flow falls with N2 [NTSB §1.6.5] P.
- PTU between GREEN and YELLOW: transfers power without fluid; runs automatically at a 500 psi difference [SF04 p.25;
  BEA CS-TKP; AAIB 8/2009] P. Auto-inhibition below 1,500 ft on later standards (SB 29-1115 + 29-1126, or 29-1156 / 29-1145)
  [AAIB 8/2009; Digest V12 ATA 29] P.
- Users (figure "aircraft pre modification 26925") [SF04] P:
  - GREEN: flight controls, landing gear, normal brakes, nose-wheel steering, engine 1 reverser.
  - BLUE: flight controls, emergency generator (CSM/G).
  - YELLOW: flight controls, brakes (alternate) and parking brake, engine 2 reverser, cargo doors.
  - Each system has an accumulator; the RAT is on BLUE, the hand pump on YELLOW.
  - Post-Mod 26925 aircraft may differ (especially nose-wheel steering); the post-mod mapping: not found (primary).
- Slats are powered by GREEN and BLUE; flaps by GREEN and YELLOW [NTSB §1.6.5] P. With the RAT out, BLUE keeps the slats
  working [NTSB fn 97] P.
- Spoiler-panel to system mapping, actuator per surface: not found (primary).
- Fluid Type IV or V (NSA 30.7110) [TCDS §8] P. Ground service panels and four accumulators (one separate yellow braking
  accumulator) [AC 5-4-3] P.

## Landing gear, brakes, steering

- VLO 250 kt extension, 220 kt retraction; VLE 280 kt / M0.67; tyre limit 195.5 kt ground speed [TCDS III.10] P.
- Gear extension / retraction times, gravity-extension time: not found (primary).
- Autobrake: MAX for rejected take-off; LO or MED for landing [CENIPA p.66] P.
- Autobrake brake application begins 2 s (MED) or 4 s (LO) after ground-spoiler extension [CENIPA p.66] P.
- MED target deceleration 0.3 g (2.94 m/s²); DECEL light when deceleration exceeds 80 % of target, out below 60–70 %
  [SFbrk] P.
- LO 1.7 m/s² (older); newer LO 2 m/s² with a 2 s delay (retrofit SB A320-32-1464) [SF "Take care of your brakes", via
  search summary; Digest V12 ATA 32 p.59] P. MAX deceleration target: not found (forum values 6 and 10 m/s² — S).
- Autobrake requires ground-spoiler deployment; ground spoilers deploy at touchdown only with both levers at IDLE [CENIPA] P.
- Ground spoilers on a rejected take-off: full extension when wheel speed exceeds 72 kt [BRF 5.32] A.
- LOSS OF BRAKING: A/SKID & N/W STRG to OFF → alternate braking without anti-skid, nose-wheel steering lost [SFbrk] P.
- Brake temperature: BRAKES HOT warning at 300 °C (take-off limit); with fans running delay take-off until the indicated
  temperature is below 150 °C; fans make the indicated temperature read about 50 °C low at 100 °C, up to about 150 °C low at
  300 °C; brake fans stop at gear retraction [Carbon brakes 1999] P.
- Taxi: 30 kt straight, 10 kt in sharp turns (FCOM SOP quoted) [Carbon brakes 1999] P.
- Nose-wheel steering: 75° maximum [AC 4-2-0] P; hydraulic cylinder on the gear barrel turning the torque links
  [AAIB 6/2017 G-EUPM] P. Pedal authority ±6° fading out by 130 kt, tiller authority against speed, anti-skid cut-off speed
  (20 kt): not found (primary).

## Pressurisation  (A320-200)

- Design maximum cabin altitude 8,000 ft (about 11.03 psi) in high-altitude cruise; normal maximum differential 8.06 psi
  [JTSB 2002-1 §2.8.1] P.
- Two safety valves on the aft pressure bulkhead relieve positive and negative differential; AMM opening range 8.52–8.67 psi
  [JTSB 2002-1 §2.8.1, 2.8.3] P. (8.2–8.9 psi via an ATSB search summary — S.)
- EXCESS CAB ALT warning at 9,550 ft ± 350 ft [JTSB §2.8.2; AAIB 7/2007] P.
- Two cabin pressure controllers, one active, one in hot standby, alternating each flight; manual changeover MODE SEL MAN for
  at least 10 s then AUTO [AAIB 7/2007 G-MIDW] P.
- Passenger masks deploy at 13,500–14,000 ft cabin altitude [AAIB 7/2007] P.
- Maximum differential 9.0 psi, negative −1.0 psi, safety valve 8.6 psi — S (FBW docs, neo).
- Normal cabin rate of climb/descent, pack data: not found (primary).

## Fuel system

- Capacities: see a320_weights.md.
- Feed and transfer logic described for the A320-251N (neo; ceo with the jet-pump modification may match): the centre tank
  refills the inner tanks each time they drop by 500 kg; inner tanks deplete to 750 kg; two inter-cell transfer valves per
  wing then open and outer-tank fuel gravity-transfers inward [SIA TF-PPA §1-2] P.
- Classic ceo centre-tank pump logic, crossfeed and pump details, imbalance limits: not found (primary). Inner-tank imbalance
  3,300 lb — S (flashcard).

## Sources

- [AAIB 2/2008] AAIB Aircraft Accident Report 2/2008, A319-131 G-EUOB, 22 Oct 2005.
  https://assets.publishing.service.gov.uk/media/5422ee3240f0b613420001ad/2-2008_G-EUOB.pdf
- [NTSB] NTSB AAR-10/03, US Airways 1549 (A320-214), 2010. https://www.ntsb.gov/investigations/AccidentReports/Reports/AAR1003.pdf
- [SF04] Airbus Safety First #04, June 2007, "A320 – Dual hydraulic loss". https://skybrary.aero/sites/default/files/bookshelf/3819.pdf
- [BEA CS-TKP] BEA report cs-p140425, A320 CS-TKP, 25 Apr 2014 (English Sept 2016).
  https://www.bea.aero/uploads/tx_elydbrapports/cs-p140425.en.pdf
- [AAIB 8/2009] AAIB Bulletin 8/2009, A319 G-EZDM.
  https://assets.publishing.service.gov.uk/media/5422f033ed915d13740002f1/Airbus_A319-111_Airbus__G-EZDM_08-09.pdf
- [Digest V12] Airbus "A320 Family Digest of available enhancements", Version 12 (2026).
  https://d10x.airbus.com/wp-content/uploads/2026/02/A320-family_Digest-of-available-enhancements_V12.pdf
- [TCDS] EASA TCDS EASA.A.064, Issue 63, 24 Nov 2026. https://www.easa.europa.eu/en/downloads/16507/en
- [AC] Airbus A320 Aircraft Characteristics, Rev. 42, May 01/23.
  https://www.airbus.com/sites/default/files/2023-05/Airbus-techdata-AC-A320_0523.pdf
- [CENIPA] CENIPA A-67/CENIPA/2009 (TAM 3054). https://www.baaa-acro.com/sites/default/files/2021-05/PR-MBK.pdf
- [SFbrk] Airbus Safety First, June 2024, "Is it a Loss of Braking?".
  https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/is-it-a-loss-of-braking.pdf
- [SF brakes] Airbus Safety First, "Take Care of Your Brakes" (figures via search summary). https://safetyfirst.airbus.com/take-care-of-your-brakes/
- [Carbon brakes 1999] Airbus, "Proper Operation of Carbon Brakes", 11th Performance & Operations Conference, 1999.
  https://www.code7700.com/pdfs/carbon_brakes_airbus.pdf
- [AAIB 6/2017] AAIB Bulletin 6/2017, A319 G-EUPM.
  https://assets.publishing.service.gov.uk/media/59242d0040f0b63e08000098/Airbus_A319-131_G-EUPM_06-17.pdf
- [JTSB 2002-1] JTSB (ARAIC) report 2002-1, ANA A320-200 JA8947. https://jtsb.mlit.go.jp/eng-air_report/JA8947.pdf
- [AAIB 7/2007] AAIB Bulletin 7/2007, A320-232 G-MIDW.
  https://assets.publishing.service.gov.uk/media/5422f4fe40f0b61346000597/Airbus_A320-232__G-MIDW_07-07.pdf
- [SIA TF-PPA] SIA Iceland 22-042F006, A320-251N TF-PPA. https://www.rnsa.is/media/5315/tf-ppa-final-report.pdf
- [BRF] Airbus flight deck and systems briefing, STL 945.7136/97 (third-party copy). https://www.slideshare.net/slideshow/a320-flight/253226898
- S: Scholz HAW Hamburg notes; simtuts; FlyByWire A32NX docs; flashcards; PPRuNe.
