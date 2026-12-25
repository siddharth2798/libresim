# Cessna 172S — engine and propeller

Sources: **[IM]** 172S NAV III Information Manual 172SIMAUS-03 (Sections 1, 2, 4, 7); **[TCDS-E]** EASA TCDS IM.E.032
(Lycoming O-360 / IO-360 series) Issue 03, 24 Aug 2022; **[SI1094]** Lycoming Service Instruction 1094D (leaning) as
summarised on Lycoming's "Leaning Lycoming Engines" page. URLs in SOURCES.md.

## Engine

| Item | Value | Source |
|---|---|---|
| Model | Lycoming IO-360-L2A, normally aspirated, direct drive, air cooled, horizontally opposed, fuel injected, 4 cyl | [IM] Sec 1 |
| Displacement | 361.0 in³ (5.916 dm³) | [TCDS-E] |
| Bore × stroke | 5.125 × 4.375 in | [TCDS-E] |
| Compression ratio | 8.5 : 1 | [TCDS-E] |
| Dry weight | 268 lb (122 kg) | [TCDS-E] |
| Rating as installed in the 172S | 180 BHP at 2,700 RPM | [IM] Sec 1 and Sec 2 Powerplant Limitations |
| Engine TCDS rating | take-off and max continuous 160 hp at 2,400 RPM; alternative rating 180 hp at 2,700 RPM | [TCDS-E] |
| Max RPM | 2,700 | [IM] Sec 2 |
| Idle | about 600 RPM (run-up check: "If the engine idles (approximately 600 RPM)…") | [IM] Sec 4 Before Takeoff |
| Static full-throttle RPM | 2,300–2,400 RPM | [IM] Sec 4 Takeoff — Power Check |
| Magneto check | at 1,800 RPM: drop ≤ 150 RPM on either magneto, ≤ 50 RPM difference between them | [IM] Sec 4 Magneto Check |
| Alternate induction air | door opens automatically if the filter clogs; about 10 % power loss at full throttle | [IM] Sec 7 Induction |

Two ratings of one engine: the IO-360-L2A is certified at 160 hp / 2,400 RPM, with 180 hp / 2,700 RPM as the alternative
rating Cessna uses in the 172S. The 172R uses the 160 hp rating.

## Limits and instrument markings

| Item | Limit / marking | Source |
|---|---|---|
| CHT | max 500 °F (260 °C) | [IM] Sec 2; [TCDS-E] |
| Oil temperature | max 245 °F (118 °C); G1000 green 100–245 °F, red 245–250 | [IM] Sec 2 markings; [TCDS-E] oil inlet 118 °C |
| Oil pressure | min 20 psi (idle), max 115 psi; green 50–90; red 0–20 and 115–120 | [IM] Sec 2 |
| Oil pressure (engine TCDS) | min idle 25 psig; normal 55–95; max 115 (start, warm-up, taxi, take-off) | [TCDS-E] — differs from the airframe marking (20 / 50–90); the airframe POH governs the panel |
| Oil quantity | sump 8 qt (total 9); do not operate below 5 qt | [IM] Sec 2/8 |
| Tachometer, G1000 (NAV III) | green 2,100–2,500 RPM up to 5,000 ft, to 2,600 from 5,000–10,000 ft, to 2,700 above 10,000 ft; red ≥ 2,700 (G1000 shows red at 2,780) | [IM] Sec 2 markings |
| Tachometer, steam-gauge 172S | green arcs 2,100–2,500 / 2,500–2,600 / 2,600–2,700 by altitude band, red line 2,700 | Parts listing, and a 180 hp supplement for the steam-gauge 172R gives the same arcs (search extract, SOURCES_c172_2.md). Not verified against a Nav I/II POH. |
| Fuel flow (G1000) | green 0–12 GPH, scale 0–20 | [IM] Sec 2 |
| EGT (G1000) | scale 1,250–1,650 °F, no limit | [IM] Sec 2 |
| Vacuum (suction) | green 4.5–5.5 inHg | [IM] Sec 2 |

Normal running (added Dec 2026, from an EAA article on Lycoming cooling, so a guide): oil about 180 °F, 190–200 °F common, at least
160 °F wanted; cylinder heads 360–400 °F in cruise, below 435 °F for long life.

## Mixture and leaning ([IM] Sec 4 Leaning)

- Take-off and climb: full rich below 3,000 ft; above 3,000 ft lean for maximum RPM (also for the take-off power check at
  high-altitude airports).
- Cruise: "Recommended Lean" = **50 °F rich of peak EGT** ([IM] Fig 4-4). "Best economy" = peak EGT: about 4 % more range
  and about 3 kt less speed than the handbook figures.
- Maximum cruise power with recommended lean is 75 % MCP; above that, full rich ([IM] Fig 5-8 note).
- Lycoming general guidance ([SI1094] as summarised by Lycoming): best power about 100 °F rich of peak, best economy at
  peak. AOPA articles put best power between 80 and 125 °F rich of peak. So the POH's 50 °F ROP lies between best power
  and peak — leaner than best power.

Not found: an IO-360-L2A fuel-flow curve (Lycoming operator's manual curves were not obtained). Full-power fuel flow is
therefore not checked.

## Propeller

| Item | Value | Source |
|---|---|---|
| Model | McCauley 1A170E/JHA7660, two blades, fixed pitch | [IM] Sec 1 |
| Diameter | 76 in maximum, 75 in minimum | [IM] Sec 1 |
| Windmilling in the glide | the maximum-glide chart is drawn "propeller windmilling", 68 KIAS | [IM] Fig 3-1 |

Not found: windmilling RPM at glide speed; propeller efficiency or thrust tables (the sim's are JSBSim c172p tables).

## Cruise power and fuel (see c172_performance.md for the full table)

At 2,550 lb, recommended lean, ISA: 8,000 ft 2,700 RPM = 77 % / 124 KTAS / 10.4 GPH; 2,500 RPM = 61 % / 112 / 8.6;
2,300 RPM = 48 % / 99 / 7.1 ([IM] Fig 5-8).
Specific fuel consumption implied: 10.4 GPH × 6 lb / (0.77 × 180 hp) = 0.45 lb/hp/h; at 48 % 0.49 lb/hp/h (derived).

## Sim model (read: `game/fdm/engine_piston.gd`, `game/aircraft/c172/config.json`)

- Power from air mass flow × mixture factor (peak at φ 1.18) − friction (10 % of max) − pumping; calibrated to 180 hp at
  29 inHg / 2,700 RPM.
- Mixture lever: φ = mixture × 1.25 × √(p0/p) — full rich gets richer with altitude, as a fixed-metering injector does.
- EGT target peaks at φ = 1.0 (stoichiometric, which is where real peak EGT sits) and falls 400 K per unit φ on the rich
  side, not scaled by power (was 140 K, scaled, before C172-6); lag time constant 1.25 s.
- Single magneto: spark 0.91 → about 90 RPM drop at run-up (POH allows ≤ 150).
- idle_rpm 550 (only an air start's RPM; the engine idles at 592 RPM at 15 °C, POH about 600); max_rpm 2,700; maxhp 180;
  displacement 360 in³ (TCDS 361).
- Low-MAP loss: IMEP ∝ MAP − 4 inHg × p_amb / p0 (residual exhaust gas follows ambient over manifold pressure), so
  full-throttle power lapses with altitude as Gagg-Farrar does: 76 % at 8,000 ft, 2,700 RPM (book 77 %).
- Measured (probe, see FINDINGS.md): static 2,309 RPM at SL ISA (book 2,300–2,400); full throttle level at SL
  2,778 RPM, 185 hp, 127 KTAS (was 2,818 RPM, 188 hp before the drag and propeller retune).
