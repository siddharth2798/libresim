# Take-off and landing physics (all aircraft)

How to read this file: **[src]** = stated by the cited document; **(derived)** = worked here from basic mechanics or from
a cited table, shown so it can be checked. Documents in SOURCES.md. Where sources disagree, both are given.

## Density altitude

- ISA troposphere (derived from the ISA definition, used by `game/fdm/atmosphere_isa.gd`): T = 288.15 − 0.0065 h K,
  p = 101,325 (T/288.15)^5.2559 Pa, ρ = p / (287.05 T). Density altitude = the ISA height with the same density:
  h_d = 288.15/0.0065 × [1 − (ρ/1.225)^(1/4.2559)] m.
- Rule of thumb (derived from the formulas above, near sea level): each 1 °C above ISA raises density altitude by about
  120 ft (36 m); e.g. Pune (1,900 ft) at 38 °C is ISA + 26.8 °C → about 5,100 ft density altitude.
- Humidity lowers density (water vapour is lighter than air). The sim adds a virtual-temperature term to density only
  (`AtmosphereISA.virtual_extra_k`); POH charts ignore humidity — so the sim on a humid day is slightly worse than the
  book, which is physically right.
- Effects on a normally aspirated piston aircraft (derived; consistent with the C172S tables in c172_performance.md):
  less engine power (power ∝ roughly ρ at full throttle), less propeller thrust, higher true airspeed for the same
  indicated, so longer ground roll (C172S SL 15 °C 960 ft → 8,000 ft 20 °C 2,120 ft, ×2.2) and lower climb rate
  (730 → 345 fpm).

## Take-off

- Ground roll (derived): s = V_LOF² / (2 ā), with ā the mean acceleration = [T − D − μ_r (W − L)] / m averaged over the
  roll. V_LOF is a CAS; the ground speed is TAS − headwind, so s ∝ (V_TAS − V_wind)².
- Weight (derived): V_LOF ∝ √W and ā ∝ (T − …)/W, so s ∝ W² roughly. C172S check: 2,200 → 2,550 lb (+16 %) at SL 15 °C:
  680 → 960 ft (+41 %; W² gives +34 %) ([IM] Fig 5-5).
- Wind: C172S POH: −10 % per 9 kt headwind; +10 % per 2 kt tailwind (up to 10 kt) [src: IM Fig 5-5 notes]. The tailwind
  penalty per knot is 4.5× the headwind credit; the regulatory factoring behind it was not looked up.
- Surface: dry grass +15 % of ground roll for the C172S [src: IM]. Rolling resistance on hard paved surface μ_r ≈ 0.02
  is the JSBSim c172p value used by the sim (no primary source found).
- Flaps: on the C172S 10° shortens ground roll and total distance by about 10 % [src: IM Sec 4].
- Short-field technique: lift off at the lowest safe speed (C172S 51 KIAS ≈ 1.15 × the flaps-10 stall of 50 KCAS when
  converted, derived from the calibration table), then the obstacle speed (56 KIAS) — the speed for the steepest climb
  with flaps 10.
- The 50 ft obstacle distance is the ground roll plus the air distance; the air distance depends on the climb gradient
  at the obstacle speed, so it is very sensitive to the low-speed drag and thrust (see FINDINGS.md C172 Vx/Vy).

## Climb

- Rate of climb = excess power / weight: ROC = (P_avail − P_req) / W. Best rate Vy is where excess power peaks; best
  angle Vx where excess thrust (T − D) peaks; for a propeller aircraft Vx < Vy, and both converge at the absolute ceiling.
  C172S: Vx 62 / Vy 74 KIAS at SL, 67 / 72 at 10,000 ft [src: IM].
- Climb gradient (derived) = ROC / (ground speed). At Vx the gradient is by definition at least the gradient at Vy.

## Approach, flare, touchdown

- Approach speed: 1.3 × the landing-configuration stall speed is the common target (FAA Airplane Flying Handbook;
  chapter not page-checked here); C172S 61 KIAS short field with
  flaps FULL (stall 40 KIAS / 48 KCAS; 61 KIAS ≈ 63.9 KCAS ≈ 1.33 VS0 in CAS, derived).
- Glide path: 3° is the standard ILS / PAPI angle; a 3° path needs a sink rate of about 5 × ground speed in kt fpm
  (derived: tan 3° × 101.3 ft/min per kt = 5.3).
- Main gear first, nose wheel lowered after the speed decays [src: IM Sec 4 Normal Landing].
- Design sink rate (14 CFR 23.473(d), text as printed in the 2011–2013 CFR editions): limit descent velocity
  V = 4.4 (W/S)^¼ ft/s, not more than 10 and not less than 7 ft/s. C172S W/S = 14.7 lb/ft² → 8.6 ft/s = 2.62 m/s
  = 517 fpm (derived). Reserve energy test (23.723(b)): 1.2 × that = 10.3 ft/s = 3.15 m/s (620 fpm). Part 25: 10 ft/s
  at design landing weight, 6 ft/s at design take-off weight (14 CFR 25.473). The current Part 23 (amendment 23-64,
  2017) is performance-based and moved these numbers to consensus standards (ASTM F3116 etc., not obtained).
- Sim (read): `game/fdm/damage.gd` hard landing 3.0 m/s (590 fpm) at the wheel, main gear collapse 4.6 m/s, nose 2.6 m/s.
  The hard-landing line sits between the Part 23 limit (517 fpm) and the reserve test (620 fpm). Collapse speeds: no
  source found.

## Braking and stopping

- Stopping distance (derived): s = V_TD² / (2 ā); ā = g × μ_eff with μ_eff combining tyre-runway friction on the braked
  wheels (only the load they carry), aerodynamic drag and residual thrust.
- C172S book landing roll 575 ft (SL 15 °C) from a touchdown speed not printed; the sim's measured mean deceleration with
  full braking is 0.27 g over 494 ft, which reproduces the book ground roll (FINDINGS.md). The sim's dry braking
  coefficient BRAKE_MU = 0.45 (gear_ground.gd:17) — no primary source for a light-aircraft value was found.
- Wet runway: braking friction falls with water depth and speed. The sim divides it by up to 1.8 in heavy rain
  (gear_ground.gd:62), speed-independent.
- Dry grass landing roll +45 % for the C172S [src: IM Fig 5-11].

## Hydroplaning

- NASA TN D-2056 (Horne and Dreher, Langley, Nov 1963) defines the tyre hydroplaning speed V_P as the ground speed at
  which the water's lift equals the load [src: NTRS abstract]. The commonly used form V_P ≈ 9 √p (kt, p in psi) is
  attributed to Horne; the FAA Airplane Flying Handbook is quoted (in secondary sources) with 8.6 √p; a TTI review gives
  10.35 √p in statute mph (= 9.0 √p kt). Sources disagree on 8.6 vs 9; the primary equation text was not read.
- A non-rotating (locked) tyre can start hydroplaning at a lower speed (often quoted 7.7 √p; only a forum source found —
  treat as unverified).
- C172S mains 42 psi → 58 kt (9 √p) or 56 kt (8.6 √p); nose 45 psi → 60 / 58 kt (derived). A C172 lands at about
  50–55 KCAS, so it is only marginally exposed; an airliner main tyre at about 200 psi (typical value, not verified for the
  A320) → 127 kt (9 √p), close to an A320's touchdown ground speed.
- Sim: no hydroplaning model (no speed threshold, no tyre pressure); FINDINGS.md lists it as minor.

## Crosswind

- Crosswind component = wind speed × sin(angle between wind and runway); headwind component = wind × cos(angle)
  (derived; C172S POH Fig 5-4 is the chart of this).
- C172S maximum demonstrated crosswind 15 kt — "not a limitation" [src: IM Sec 4].
- Technique: wing-low (sideslip) gives the best control in the C172S; use the minimum flap setting needed [src: IM Sec 4].
