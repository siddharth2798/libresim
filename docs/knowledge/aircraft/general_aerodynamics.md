# General aerodynamics and flight mechanics (all aircraft)

**[src]** = stated by a cited document (SOURCES.md); **(derived)** = worked from basic mechanics here.

## Airspeeds

- IAS: what the instrument shows. CAS = IAS corrected for position and instrument error (the POH calibration table).
  EAS = CAS corrected for compressibility (negligible below about 200 kt and 10,000 ft). TAS = EAS × √(ρ0/ρ).
- Position error depends on angle of attack and flap setting; that is why a POH gives one table per flap setting
  (C172S Fig 5-1: at 40 KIAS flaps FULL the error is −10 kt, flaps up at 160 KIAS +3 kt) [src: IM].
- The calibration table already contains the error at high angle of attack (it is flown down to the stall). An extra
  angle-of-attack factor on top of the table counts the same error twice (derived; see FINDINGS.md C172-1).
- Impact pressure q_c = p0 [(1 + 0.2 (V_c/a0)²)^3.5 − 1] (subsonic, calibrated airspeed; this is the ASI law used in
  `atmosphere_isa.gd` and `pitot_static.gd`).

## Stall

- V_S = √(2 W / (ρ S C_Lmax)); in a level turn at bank φ the load factor is n = 1/cos φ and V_S(φ) = V_S √n
  (derived). C172S Fig 5-3 follows this exactly: 53 KCAS → 57 at 30°, 63 at 45°, 75 at 60° [src: IM].
- Stall speed rises with forward CG (more tail down-load): C172S flaps 10° 50 → 51 KCAS aft → forward; flaps up and FULL
  show no difference in the table [src: IM Fig 5-3].
- Entry rate matters: certification stall speeds are measured decelerating at 1 kt/s (14 CFR 23.201/23.49, Part 25.103;
  not re-read here). A faster entry gives a lower minimum speed (dynamic overshoot of angle of attack).
- Stall warning: the C172S horn sounds 5–10 kt above the stall [src: IM]. The Part 23 warning-margin rule was not re-read.

## Lift, drag, polar

- Drag polar: C_D = C_D0 + K C_L², K = 1 / (π A e). C172S aspect ratio A = b²/S = 36.1² / 174 = 7.49 (derived). With a
  typical e ≈ 0.75–0.8 for a strut-braced high wing, K ≈ 0.053–0.057 (e: not found for the C172; typical textbook range).
- Minimum drag (best glide, prop windmilling) at C_D0 = K C_L²; best L/D = 1 / (2 √(K C_D0)) (derived). C172S book glide
  ratio ≈ 9.1 at 68 KIAS [src: IM Fig 3-1, read off the chart].
- Minimum power (best endurance, and for a propeller aircraft near Vy) is at C_D0 = K C_L² / 3, i.e. 0.76 × the best-L/D
  speed (derived). C172S: 0.76 × 68 ≈ 52 KIAS — Vy is higher (74 KIAS) because propeller thrust efficiency rises with
  speed; Vx (62) is between them.
- Power required P_req = D × V; for the C172S the POH's cruise table gives the shape at high speed: 8,000 ft, 48 % →
  99 KTAS, 61 % → 112, 77 % → 124 (derived: shaft power ∝ V^2.1 over that range) [src: IM Fig 5-8].

## Ground effect

- Within about one wingspan of the ground the downwash and the induced drag fall and the lift slope rises; the airplane
  floats in the flare and can lift off below its free-air stall speed but not climb.
- PHAK numbers (reproduced by a study guide, edition not checked): induced-drag reduction at constant C_L 1.4 % at a
  height of one span, 23.5 % at one quarter span, 47.6 % at one tenth span.
- McCormick's approximation (cited in `game/fdm/aero.gd`): φ = (16 h/b)² / (1 + (16 h/b)²) multiplies the induced drag
  (derived values: 0.4 % less at h = b, 5.9 % at b/4, 28 % at b/10). The two disagree by a factor of 2–4 at low height;
  the C172's tables (JSBSim c172p `aero.json`) carry their own ground-effect factors keyed by h/b, not checked here.

## Propeller

- Fixed pitch: RPM at full throttle rises with airspeed (the advance ratio J = V/(nD) rises, the blade sees less angle
  of attack and absorbs less torque). C172S: 2,300–2,400 static, 2,700 or more in fast level flight [src: IM static band;
  red-line overspeed is the pilot's to avoid].
- Thrust T = C_T ρ n² D⁴; power absorbed P = C_P ρ n³ D⁵; efficiency η = J C_T / C_P (definitions).
- Windmilling propeller: a dead engine's propeller driven by the airflow causes more drag than a stopped one; the
  C172S glide chart assumes windmilling [src: IM Fig 3-1]. Whether the C172 propeller keeps turning at 68 KIAS with the
  ignition off: the POH restart note says the propeller can stop "at low speeds" [src: IM Sec 3], so at 68 KIAS it normally
  keeps windmilling (inference, not a stated number).

## Weight and balance effects

- Forward CG: higher stall speed, more tail down-load, more drag, slower cruise, heavier nose in the flare; aft CG: the
  reverse plus less longitudinal stability (standard; e.g. FAA Weight & Balance Handbook FAA-H-8083-1, not re-read).
- VA falls with weight: VA ∝ √W (C172S 105 / 98 / 90 KIAS at 2,550 / 2,200 / 1,900 lb, √ ratio check: 105 × √(2200/2550)
  = 97.5) [src: IM, derived check].

## Mixture (piston)

- Peak EGT is near the stoichiometric mixture; best power about 100 °F rich of peak; best economy at or slightly lean of
  peak [src: Lycoming leaning page / SI 1094D]. The C172S POH's "recommended lean" is 50 °F rich of peak [src: IM Fig 4-4].
- Leaning at altitude restores power lost to an over-rich mixture (full rich is calibrated for sea level).
