# Cessna 208B Grand Caravan EX: dimensions, weights, balance, fuel quantity, control travel

Part of the aircraft knowledge base (Cessna 208 files: `c208_weights.md`, `c208_engine.md`, `c208_performance.md`,
`c208_systems.md`, `c208_procedures.md`). Used to check `game/aircraft/c208/` (the sim flies a 208B Grand Caravan EX,
PT6A-140, cargo pod, G1000 NXi). Every number carries its source key; the keys are listed at the end. "not found" means
no source was found in this research; nothing here is estimated.

Which aircraft: the EX is the Model 208B from S/N 208B5000 (and 208B2197) with the PT6A-140 (867 shp) [TCDS-A 2.2]. The
older 208B (S/N 208B0001-208B4999 except 208B2197) has the PT6A-114A (675 shp) [TCDS-A 2.1]. The 208 (short body) is a
different model [TCDS-A 1]. Many public numbers are for the 675 shp 208B; they are marked "675 shp".

## Dimensions

| Item | Value | Source |
|---|---|---|
| Wing span | 52 ft 1 in (15.88 m) | POH675 Fig 1-1 via C208DATA (not re-read) |
| Length | 41 ft 7 in (12.67 m) | POH675 Fig 1-1 via C208DATA |
| Height | 4.71 m | POH675 / TCDS-A via C208DATA |
| Wing area | 279.4 sq ft (25.96 m²) | POH675 Fig 1-1 via C208DATA |
| MAC | 66.40 in, leading edge FS 177.57 | POH675 p. 2-13 via C208DATA |
| Datum | 100 in forward of the nose-gear jack point | TCDS-A 2.2 |
| Wheel track | 11 ft 8 in (3.56 m), confirmed for the 208B and EX | SD-EX, POH p. 1-3 (corrected Dec 2026, was the Model 208 only) |
| Wheelbase | 13 ft 4 in (4.06 m) for the 208B and EX; the Model 208's is 11 ft 7.5 in (3.54 m) | SD-EX, POH p. 1-3 (corrected Dec 2026, was "not found") |
| Cabin cross-section | 54 in high x 64 in wide | CARD (web page) |
| Cabin length | 21 ft 4 in (product card) and 16 ft 9 in (web page): the two differ, probably different end points | CARD |

## Weights (lb; kg in brackets)

| Item | EX (PT6A-140) | 675 shp 208B | Source |
|---|---|---|---|
| Max ramp | 8,842 (4,011); 8,785 with the TKS fairing | 8,785 | TCDS-A 2.2 / 2.1 |
| Max take-off | 8,807 (3,995), with or without cargo pod; 8,750 with the TKS fairing | 8,750 | TCDS-A |
| Max landing | 8,500 (3,856) | 8,500 | TCDS-A |
| Basic empty, with pod | 5,310 (2,409) | - | CARD |
| Basic empty, no pod | 5,150 (2,336) | - | CARD |
| Useful load with pod / without | 3,532 / 3,692 | - | CARD |
| Basic operating weight (spec box) | 5,330; useful 3,512; payload with full fuel 1,266; max payload 3,170 | - | AOPA15 (secondary) |
| Cargo pod max load | 1,090 lb, 111.5 cu ft | POH675 p. 6-22 via C208DATA | |

The certified empty weight includes full oil, 29 lb at FS +69.2, and unusable fuel (208B from S/N 208B0090: 24.1 lb at
FS +206.4) [TCDS-A note 1, section 1]. The EX's own unusable figure follows from its fuel numbers below (3.8 gal).

## Centre of gravity (FS, inches aft of datum)

EX, take-off and flight [TCDS-A 2.2]: forward limit FS 199.15 at 8,807 lb, 193.37 at 8,000 lb, 185.00 at 6,500 lb, straight
lines between; aft limit FS 204.35 at all weights. Landing: forward 197.22 at 8,500 lb, 193.37 at 8,000 lb, 185.00 at
5,500 lb. Below 6,500 lb (take-off) the EX section gives no further point (not found).

675 shp 208B [TCDS-A 2.1]: forward 199.15 at 8,750, 193.37 at 8,000, 185.00 at 6,500; aft 204.35; landing 197.22 at 8,500,
193.37 at 8,000, 185.00 at 5,500.

In % MAC (MAC 66.40 in from FS 177.57; computed here, arithmetic only): FS 185.00 = 11.19 %, 193.37 = 23.80 %, 197.22 =
29.59 %, 199.15 = 32.50 %, 204.35 = 40.33 %.

## Stations

| Item | FS (in) | Source |
|---|---|---|
| Pilot seats | +133.5 to +146.5 | TCDS-A |
| Fuel tanks (EX) | +203.8 | TCDS-A 2.2 |
| Fuel tanks (675 shp) | +183 | TCDS-A 2.1 |
| Engine oil | +69.2 | TCDS-A |
| Cabin zones Z1-Z6 | 172.1 / 217.8 / 264.4 / 294.5 / 319.5 / 344.0 | POH675 p. 2-41 via C208DATA |
| Cargo pod bays A-D | 132.4 / 182.1 / 233.4 / 287.6 | POH675 p. 6-22 via C208DATA |
| Empty-weight CG | not found (the sim uses FS 188, its own estimate) | - |

## Fuel and oil quantity

| Item | EX | 675 shp 208B | Source |
|---|---|---|---|
| Total fuel | 339.1 US gal | 335 gal (332 usable) | TCDS-A 2.2 / 2.1 |
| Usable fuel | 335.3 US gal (2,246 lb on the product card, 6.7 lb/gal) | 332 gal | TCDS-A, CARD |
| Tanks | two wing tanks, 167.5 gal each as recorded from TCDS-A (2 x 167.5 = 335, the usable figure) | two, 167.5 gal | TCDS-A |
| Brochure / magazine figures | 335 gal (CARD), 335.6 gal / 2,246 lb (AOPA15), 339.1 gal (TNT) | - | secondary |
| Fuel | Jet-A family; density used by the card 6.7 lb/gal | | CARD |
| Engine oil | 2.36 US gal total, 0.98 gal usable | 3.5 gal total | TCDS-A |
| TKS fluid (option) | 20 US gal tank | | TNT |

## Control surface travel (measured perpendicular to the hinge line)

| Surface | EX [TCDS-A 2.2] | 675 shp 208B [TCDS-A 2.1] | Model 208 [TCDS-A 1, p. 9] |
|---|---|---|---|
| Wing flaps | 0, 15 deg (+1/-2) TO/APR, 30 deg (+1/-2) LAND | 0, 10, 20, 30 | ..., 20 (±2), 30 (+1/-2) |
| Ailerons | up 25, down 16 | up 25, down 16 | up 25 (+4/-0), down 16 (+1/-0) |
| Spoilers (slot-lip, roll) | up 40 | up 40 | up 40 (+5) |
| Elevator | up 24 (+0/-1), down 20; up 22 with the TKS fairing | up 25, down 20 | up 25 (+2), down 20 (+2); up 18 with the TKS fairing |
| Rudder | 25 each way | 25 | right 25 (+2), left 25 (+2) |
| Tabs | aileron and elevator 15 each way; aileron servo ratio 50 % | not recorded | aileron (RH) and elevator up 15 / down 15 (+2) |

Flap detents on the EX disagree between sources: TCDS-A gives 0 / 15 / 30; TNT (pilot report) says the EX flap handle was
"simplified to 'app' and 'full', the 20 and 30-degree points". AOPA15 quotes VFE for "0-15" and "15-30" degrees, agreeing
with the TCDS. The type certificate is the primary source: 0 / 15 / 30.

## Load factors

+3.8 / -1.52 g flaps up (SD208 at 8,000 lb, Model 208; POH675 p. 2-14 via C208DATA for the 208B), +2.4 g flaps down
(POH675 p. 2-14 via C208DATA). The EX's own specification gives the same three values (SD-EX; corrected Dec 2026, was
"not found").

## Sources (keys used in the Cessna 208 files)

SD-EX, POH and AD07 (second pass, Dec 2026) are in `SOURCES_c208_2.md`. POH is the same manual as POH675, now read directly.

- TCDS-A: EASA Type-Certificate Data Sheet IM.A.226, Cessna 208 (Caravan), Issue 15, 18 Sep 2025,
  https://www.easa.europa.eu/en/downloads/7230/en (section 2.2 = EX, 2.1 = 675 shp 208B, 1 = Model 208).
- TCDS-E: EASA TCDS IM.E.094, P&WC PT6A-100 series, Issue 03, 27 Mar 2023, https://www.easa.europa.eu/fr/downloads/16560/en
- CRG: Garmin G1000 Cockpit Reference Guide for the Cessna Caravan, 190-00748-00 Rev C, Feb 2008, system software 0767.00,
  https://static.garmin.com/pumac/G1000:CessnaCaravan_CockpitReferenceGuide.pdf (page = the guide's own number).
- SD208: Cessna Caravan (Model 208, 675 shp) Specification and Description, units 208-0580 and on, Rev D, Feb 2016,
  https://tadistributors.com/wp-content/uploads/2016/03/SD-675-Unit-0580-to-TBD-2016-Feb.pdf (a different model; used
  only where the 208B/EX figure was not found, and marked).
- CARD: Textron Aviation Grand Caravan EX web page https://cessna.txtav.com/en/turboprop/grand-caravan-ex and the 2021 EX
  NXi product card PRODUCTCARD-GRAND CARAVAN EX-092221,
  https://africair.com/wp-content/uploads/2022/04/2021-EX-NXi-Product-Card-1.pdf (manufacturer brochure: secondary).
- TNT: LeRoy Cook, "Flying the Grand Caravan EX", Twin & Turbine, Dec 2016,
  https://twinandturbine.com/wp-content/uploads/2016/12/TNTDec16.pdf (pilot report: secondary).
- AOPA15: AOPA Pilot, Dec 2015, Grand Caravan EX article and spec box,
  https://www.aopa.org/news-and-media/all-news/2015/december/pilot/t_caravan (secondary).
- POH675 via C208DATA: Cessna 208B G1000 POH 208BPHBUS (675 shp), as quoted with page numbers in the repository's
  `docs/C208-DATA.md`; not re-read in this research (the PDF exceeds the fetch limit). Treat as AFM data quoted second-hand.
- UKTCDS: UK CAA TCDS UK.TC.A.00126, Model 208 (Caravan), Issue 2, 14 Mar 2025,
  https://www.caa.co.uk/Documents/Download/3934/ca692457-336e-4190-840e-cd26cf498935/3672 (found; only its contents page
  was read; its section 3 covers the EX).
