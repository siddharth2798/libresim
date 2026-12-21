# Dead reckoning, the triangle of velocities, in-flight navigation

Syllabus: DGCA-SYL App A §1(d) DR, §1(e) in-flight navigation, §4 flight monitoring.
Sources: PHAK Ch 16 (navigation), AFH, IFH Ch 7. All K. Formulas are standard; numeric examples are derived.

## Speeds (DGCA-SYL App A §1(d); PHAK Ch 8)

| Speed | Meaning |
|---|---|
| **IAS** | what the ASI shows (pitot − static, uncorrected) |
| **CAS** | IAS corrected for position and instrument error (POH table) |
| **EAS** | CAS corrected for compressibility. It matters above about 200 kt or high altitude. |
| **TAS** | EAS × √(ρ0/ρ) |

Rules of thumb for TAS:
- TAS ≈ CAS + 2 % per 1000 ft of altitude.
- Exact: compute from pressure altitude and OAT with a flight computer (CRP-5 / E6B).
- Mach = TAS / local speed of sound. a = 38.94 × √(T in K) kt; 661.5 kt at ISA sea level (D7488 constants, K).

## Triangle of velocities

Three vectors, each with direction and speed:
1. **Heading / TAS**: the air vector.
2. **Wind velocity (W/V)**: direction the wind blows *from*, and speed.
3. **Track / ground speed (TR/GS)**: the ground vector.

Terms:
- **Drift** = angle between heading and track. Port drift means the track is left of heading.
- **Wind correction angle (WCA)** = heading − course; head into the wind.
- Track error (TE) = angle between the required track and the track made good (TMG).

Formulas:
- Max drift ≈ 60 × W / TAS (degrees), when the wind is 90° to the track.
- Crosswind component = W × sin(angle). Headwind component = W × cos(angle).
- Sine-rule mental table: sin 30° = 0.5, sin 45° ≈ 0.7, sin 60° ≈ 0.9 (the "clock code": 15 min = ¼, 30 min = ½, 45 min = ¾, 60 min = full).

Worked example (derived):
- TAS 100 kt, required track 090° T, W/V 360/20.
- WCA = asin(20 × sin 90° / 100) = 11.5°, so heading = 078.5° T.
- GS = 100 × cos 11.5° ≈ 98 kt (no head or tail component: the wind is a pure crosswind).

## The 1-in-60 rule

- At small angles, 1 NM off track after 60 NM is a 1° error.
- **Track error** (°) = distance off (NM) × 60 / distance gone (NM).
- **Closing angle** (°) = distance off × 60 / distance to go.
- **Heading correction to regain track at the destination** = TE + closing angle.
- To fly parallel: alter by TE. To regain track in the same distance as gone: alter by 2 × TE.
- It holds within about 1–2 % up to 20–30°. Derived: tan θ vs θ × 60/π.

## DR position, fixes, lost procedure

- **DR position**: from the last fix with heading, TAS, W/V and time.
- **Fix**: position from a pinpoint, two or more position lines (VOR radial + DME, two NDB bearings), GNSS or radar.
- Revise ETA and ground speed between two fixes. GS = distance / time; for example 24 NM in 12 min = 120 kt.
- **Lost procedure**, usual order (AFH/PHAK, K):
  1. Confess (tell ATC), climb (radio and visual range), conserve (fuel), communicate. Squawk 7700 if in distress; ATC may help with radar.
  2. Hold the heading; check DI against compass and the fuel; establish a DR position.
  3. Use a line feature (coast, river, railway) and radio aids.
  4. If still uncertain, decide on a precautionary landing before last light or low fuel.

## Climb and descent navigation

- Average the TAS and wind for the climb.
- **Top of descent**: distance = (height to lose / rate of descent) × GS.
  - Common rule: 3 × height in thousands of feet = NM for a 3° path.
  - Rate of descent (fpm) for 3° ≈ 5 × GS (kt). Derived: tan 3° × 6076 / 60 = 5.3.

## Point of no return (PNR) and point of equal time (PET / critical point)

For distance D, outbound ground speed O, home ground speed H, and safe endurance E (time, excluding reserves):
- **PET**: distance from departure = D × H / (O + H).
  - Beyond it, going on is quicker than turning back. Engine-out or medical PETs use the changed speeds.
- **PNR / radius of action**: distance = E × O × H / (O + H).
  - Beyond it, there is not enough fuel to return to base.
- Max range and endurance depend on aircraft speed (see flight_planning_performance.md).

## Flight log and in-flight management

- Plan columns: leg, track (T), variation, track (M), W/V, heading (M), TAS, GS, distance, time, ETA, actual time, fuel.
- At each checkpoint: compare ATA with ETA, revise GS and ETAs, and check fuel against the plan (fuel_planning_performance in flight_planning_performance.md).
- Off-track correction uses 1-in-60. Wind can be found from two fixes (track made good and GS) against heading and TAS.

## In the sim

- No separate DR tool is checked here. GPS (game/avionics/gps.gd) gives bearing, distance, ETE and cross-track. The map route editor shows magnetic courses using the fixed −0.3° variation (game/ui/menu/route_edit.gd:86, map_route_layer.gd:130).
- The weather wind is given "from, true" (game/world/weather.gd). The FDM integrates the wind in the grid frame, so wind direction carries the grid-convergence offset (FINDINGS.md F-05).
