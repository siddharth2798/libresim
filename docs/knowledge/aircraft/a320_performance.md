# A320-200 (ceo): speeds, limits and performance

Grades: P = primary, A = Airbus document from a third-party host, S = secondary. Source keys at the end.
"not found" = no usable source; nothing here is guessed. Chart readings are marked "read from chart" (about ±3 %).

## Limit speeds  [TCDS III.10 pp.45-46] P unless noted

- VMO 350 kt, MMO 0.82 (also [GtGP p.30]).
- VFE (slats/flaps, deg): CONF 1 (18/0) 230 kt; 1+F (18/10) 215 kt; 2 (22/15) 200 kt; 3 (22/20) 185 kt; FULL 177 kt.
- FULL = 27/35 on CFM56 ceo; 27/40 with IAE or LEAP engines [TCDS III.10; BRF 5.33].
- Automatic flap retraction 1+F → 1 at 210 kt [TCDS III.10].
- VLE 280 kt / M0.67. VLO 250 kt extension, 220 kt retraction [TCDS; GtGP p.31]. VLO Mach 0.60 / 0.54: S only (FBW docs).
- Tyre limit 195.5 kt ground speed.
- Design dive VD / MD 381 kt / M0.89 [SF21 p.8] P.
- Overspeed warning VMO + 4 kt / MMO + 0.006 [SF21 p.15] P; certification setting VMO + 4 kt (±2), MMO + 0.005 (±0.0025),
  never above VMO + 6 / MMO + 0.01 [EN SC S-24 p.282] P.
- Maximum operating altitude 39,100 ft; 39,800 ft with Mod 30748; 41,000 ft with Mod 162744 [TCDS III.11] P.
- Maximum altitude with slats/flaps extended 20,000 ft — S only (FBW docs).

## Characteristic speeds (FMGC)  [SF24 pp.9-13] P unless noted

- VLS = k × VS1g, 1.23 ≤ k ≤ 1.28 on the A320 family (1.23 on other FBW types); VLS ≥ VMCL; speedbrakes raise VLS.
- Clean VLS = 1.23 VS1g [SF21 p.7; GtGP] P.
- S = k × VS1g CLEAN, 1.21 ≤ k ≤ 1.23.
- F (CONF 2) = k × VS1g CONF 2, 1.38 ≤ k ≤ 1.47. F (CONF 3) = k × VS1g CONF 3, 1.32 ≤ k ≤ 1.36.
- Green dot: engine-out best lift/drag speed, clean, computed from weight and altitude. Formula: not found (primary).
- VAPP = VLS (landing CONF) + APPR COR. AFS: APPR COR = 1/3 headwind, 5 ≤ APPR COR ≤ 15 kt (some older A320s: 1/3 HW + 5,
  capped at 15). Crew: highest of 5 kt with A/THR on, 5 kt ice (10 kt on A320 in CONF 3), 1/3 headwind; max 15 kt.
- VAPP ≥ VLS + 5 for autoland, A/THR on, ice, or gusty crosswind above 20 kt [SF24 p.13].
- With a failure: VAPP = VREF + ΔVREF + APPR COR, VREF = VLS CONF FULL [SF24 p.13].
- Ground-speed mini: k = 1 on the A320ceo (0.33 on the neo) [SF24 p.25].
- PFD amber strip (VLS) shows 1.13 VS at take-off, 1.23 VS otherwise [BRF 5.26] A.
- Final approach speed (AC chart): 136 kt at MLW 66,000 kg, CAT C [AC 3-5-0] P (neo: 131.5 kt at 67,400 kg).

### Recorded values on one flight (US Airways 1549, A320-214, about 68.6 t, low altitude)  [NTSB pp.47-48] P

- Clean: VLS about 204 kt, green dot about 223 kt; AOA protection 8°, AOA max 11°.
- CONF 2: VLS about 145 kt; F speed about 150 kt; AOA protection 14.5°, AOA max 17.5°; below 50 ft AOA protection 15.5°.
- Note: the F value 150 kt is below 1.38 × (145/1.23) = 163 kt, the low end of the SF24 range. The two primary sources
  disagree; the cause (VLS factor in CONF 2, weight used) was not found.

## Regulatory speed rules  [EN SC F-1 §4 p.198; GtGP pp.47-48, 194] P

- V2 ≥ 1.13 VS1g and ≥ 1.1 VMCA; VR ≥ 1.05 VMCA; VREF ≥ 1.23 VS1g and ≥ VMCL; final take-off segment ≥ 1.18 VS1g.
- V2 maximum 1.35 VS1g (A320 family) [GtGP p.194].
- VMCA / VMCG / VMCL values (CFM ceo): not found in a primary source (FBW docs give neo values 114 / 116 kt SL, VMCL 116 kt — S).

## Wind limits

- Demonstrated crosswind: sources disagree.
  - 35 kt take-off (certified), 38 kt landing, gusts included — S (FBW docs, neo).
  - Older FCOM quoted on PPRuNe: 29 kt take-off, 33 kt landing, gusting 38 — S.
  - Demonstrated crosswind is not an AFM limitation [EASA SIB 2014-20] P.
  - Regulatory minimum demonstration: at least 20 kt or 0.2 VS0, need not exceed 25 kt [GtGP p.73, JAR 25.237] P.
- Tailwind: 10 kt (15 kt on some aircraft) — S only.

## Take-off

- Take-off weight limitation chart, CFM56, ISA, sea level, "for information only" [AC 3-3-1] P, read from chart:
  about 63 t at 4,000 ft (1,220 m) field length; about 70 t at 5,300 ft (1,620 m); about 74 t at 6,000 ft (1,830 m).
  MTOW 73.5 t therefore needs about 1,800–1,850 m (FAR take-off field length, the longest of 1.15 × all-engine distance
  to 35 ft, one-engine-out distance, accelerate-stop).
- RTOW example, A320-214 (CFM56-5B4), Toulouse 33L, 3,500 m, elevation 497 ft, CONF 1+F, dry, no reverse, packs off
  [GtGP Fig J19 pp.203-204] P (weights above the 78 t structural limit; use as speed-against-weight data only):
  - 13 °C, zero wind: limit 82,358 kg, V1/VR/V2 144/159/160 kt.
  - 28 °C, zero wind: limit 81,274 kg, 142/156/157 kt.
- Required gradients, twin, one engine out unless stated [GtGP pp.63, 117-118] P:
  1st segment > 0 %; 2nd segment 2.4 %; final segment 1.2 %; approach climb 2.1 %; landing climb (all engines) 3.2 %.
- Autopilot limits bank to 15° on an engine-out take-off [GtGP p.67] P.
- Tail strike pitch attitude: 11.7° with main-gear oleos compressed, 13.5° fully extended — ATSB AO-2016-046, seen only
  as a search excerpt (PDF refused) — P, not opened.
- Typical lift-off pitch, rotation rate (about 3°/s in FCTM), initial climb rate: not found in a primary source.

## Climb, cruise, descent

- Climb profile 250 kt / 300 kt / M0.78; maximum climb IAS (cost index max) VMO − 10 [GtGP pp.155-156] P.
- FCOM climb table, A320-231 (V2500, not CFM), ISA, from brake release [GtGP Fig G6 p.157] P:
  to FL350 at 70 t: 24 min, 1,794 kg, 149 NM; at 66 t: 21 min, 1,619 kg, 132 NM. CFM-specific table: not found.
- FCOM cruise table, M0.78, ISA (FCOM 3.05.15 REV 31; engine variant not stated) [GtGP pp.147-148] P:

| FL | weight | N1 | fuel flow per engine | IAS / TAS |
|---|---|---|---|---|
| 350 | 50 t | 84.1 % | 1,044 kg/h | 264 / 450 kt |
| 350 | 60 t | 85.9 % | 1,137 kg/h | |
| 350 | 64 t | 86.7 % | 1,182 kg/h | |

- Buffet onset defined at 1.3 g (40° bank in level flight) [SF21] P. At FL330, 70 t, CG 31 %: usable M0.73–M0.82
  at 1.3 g [GtGP Fig F25 p.146] P.
- Descent M0.78 / 300 / 250 kt, idle, 65 t [GtGP Fig H8 p.167] P: from FL370 16.2 min, 121 kg, 98 NM;
  from FL350 15.6 min, 118 kg, 93 NM.

## Landing

- Landing field length chart, CFM56, sea level (LFL = actual landing distance / 0.6) [AC 3-4-1] P, read from chart:
  about 4,000 ft (1,220 m) at 54.4 t; about 4,700 ft (1,430 m) at 63.5 t. Implied actual (50 ft to stop, maximum manual
  braking, certification technique) about 860 m at 63.5 t.
- Dispatch rule: required landing distance dry = actual / 0.6 (× 1.67); wet = 1.15 × dry required [GtGP p.124; SF10] P.
- Autobrake: MED target 0.3 g [SFbrk] P; LO 1.7 m/s² (newer setting 2 m/s², SB A320-32-1464) — see a320_systems.md.
- Hudson touchdown (ditching, not a landing reference): 125 KCAS, pitch 9.5°, AOA 13–14°, 12.5 ft/s sink [NTSB Table 2 p.22] P.
- Flare: start about 30 ft RA on the A320 (40 ft A321) [SFflare p.6] P.
- Typical approach N1, approach pitch, touchdown pitch, landing distance at 64 t with autobrake: not found in a primary source.

## Sources

- [TCDS] EASA TCDS EASA.A.064, Issue 63, 24 Nov 2026. https://www.easa.europa.eu/en/downloads/16507/en
- [EN] EASA Explanatory Note to TCDS A.064, Annex I, Issue 25. https://www.easa.europa.eu/en/downloads/7397/en
- [AC] Airbus A320 Aircraft Characteristics – Airport and Maintenance Planning, Rev. 42, May 01/23.
  https://www.airbus.com/sites/default/files/2023-05/Airbus-techdata-AC-A320_0523.pdf
- [GtGP] Airbus, "Getting to Grips with Aircraft Performance", Jan 2002. https://skybrary.aero/sites/default/files/bookshelf/2263.pdf
- [SF10] Airbus Safety First #10, Aug 2010, "Operational landing distances".
  https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/operational-landing-distances.pdf
- [SF21] Airbus Safety First #21, Jan 2016, "Control your speed… in cruise".
  https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/control-your-speed-in-cruise.pdf
- [SF24] Airbus Safety First #24, Jul 2017, "Control your Speed… During Descent, Approach and Landing".
  https://skybrary.aero/sites/default/files/bookshelf/4071.pdf
- [SFflare] Airbus Safety First, Sep 2020, "A focus on the landing flare".
  https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/a-focus-on-the-landing-flare.pdf
- [SFbrk] Airbus Safety First, June 2024, "Is it a Loss of Braking?".
  https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/is-it-a-loss-of-braking.pdf
- [NTSB] NTSB AAR-10/03, US Airways 1549, 2010. https://www.ntsb.gov/investigations/AccidentReports/Reports/AAR1003.pdf
- [BRF] Airbus "A319/A320/A321 Flight deck and systems briefing for pilots", STL 945.7136/97 (third-party copy; states it is
  not an official reference). https://www.slideshare.net/slideshow/a320-flight/253226898
- [EASA SIB 2014-20] Crosswind operations. https://ad.easa.europa.eu/blob/SIB_201420_Crosswind_Operations.pdf/SIB_2014-20_1
- [ATSB] AO-2016-046 (search excerpt only). https://www.atsb.gov.au/sites/default/files/documents/2026-08/ao-2016-046-final-report.pdf
- S: FlyByWire A32NX docs (neo) https://docs.flybywiresim.com/pilots-corner/a32nx/a32nx-briefing/limitations/ ; PPRuNe.
