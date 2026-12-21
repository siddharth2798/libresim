# Technical General 1: principles of flight

Syllabus: DGCA-SYL App D §2 (subsonic aerodynamics, transonic, stability, control, limitations, propellers, flight mechanics).

Sources: PHAK Ch 4–5, AFH Ch 4/15, and FAA Aerodynamics for Naval Aviators (NAVWEPS 00-80T-80). All K.

Aircraft-specific numbers (C172, C208, A320) are in docs/knowledge/aircraft/ and are not repeated here.

## Laws and definitions

- **Bernoulli** (incompressible, along a streamline): p + ½ρV² = constant.
  - Dynamic pressure q = ½ρV².
- **Continuity**: ρAV = constant.
- **Speeds**:
  - IAS (indicated);
  - CAS (corrected for position error);
  - EAS (corrected for compressibility). EAS = TAS·√σ, where σ = ρ/ρ₀.
  - TAS.
- **Mach**: M = TAS / a. The speed of sound a depends on temperature only.

## Aerofoil and wing geometry

- **Aerofoil terms**: chord, camber, thickness/chord ratio, leading-edge radius.
- **Angle of attack (AoA)**: between the chord and the relative airflow.
- **Wing terms**:
  - span;
  - area S;
  - **aspect ratio** AR = b²/S;
  - taper;
  - sweep;
  - dihedral;
  - washout (twist);
  - MAC (mean aerodynamic chord).

## Lift and drag

- **Lift**: L = CL·½ρV²·S.
  - CL rises roughly linearly with AoA to CLmax at the critical angle (about 15–18° for typical GA aerofoils).
- **Drag**: D = CD·½ρV²·S.
  - **Parasite drag** (form, skin friction, interference) rises with V².
  - **Induced drag** falls with 1/V². CDi = CL² / (π·AR·e).
  - Total drag is minimum at VMD, where parasite = induced drag. L/D is maximum there.
- **Wingtip vortices**: cause induced drag and **wake turbulence**.
  - Strongest from aircraft that are heavy, clean and slow.
  - Vortices sink at about 300–500 fpm and level off about 500–900 ft below the generating aircraft.
  - Near the ground they drift with the wind and move apart at about 5 kt; a light crosswind can hold the upwind vortex over the runway (AIM 7-4, K).
  - Avoidance:
    - land beyond the heavier aircraft's touchdown point;
    - take off before its rotation point;
    - stay above its path.
  - Wake separation minima: D4444 5.8 and 8.7 (K).
- **Ground effect**: within about one span of the ground induced drag falls.
  - The aircraft floats in the flare.
  - Lifting off early in ground effect and then climbing out of it can sink the aircraft back.
  - The ASI and altimeter may read differently (static pressure change).

## Stall

- **Cause**: the boundary layer separates beyond the critical AoA. A stall can happen at any speed or attitude.
- **Stall speed**:
  - VS ∝ √(W / (ρ·S·CLmax)), so it rises with the square root of weight.
  - In a turn: VS_turn = VS·√n.
    - 60° bank gives n = 2 and VS × 1.41.
    - 45° bank: × 1.19.
    - 30° bank: × 1.07.
- **Spanwise stall progression**:
  - Rectangular wings stall root first: good.
  - Swept and tapered wings stall tip first: aileron loss, pitch-up.
  - Remedies: washout, stall strips, slots, vortex generators.
- **Deep stall**: T-tail aircraft with the tail in the wing wake.
- **Spin**: autorotation from a stall plus yaw.
  - **PARE recovery**:
    1. Power idle.
    2. Ailerons neutral.
    3. Rudder full opposite.
    4. Elevator forward to break the stall.
    5. Then recover from the dive (AFH Ch 4, K).
- **Ice and contamination**: raise the stall speed, reduce CLmax, and can remove the stall warning margin.
- **Stall warning**: horn or vane, buffet, stick shaker.

## High-lift devices and spoilers

- **Trailing-edge flaps** (plain, split, slotted, Fowler): raise CLmax and drag, reduce the stall AoA, and pitch the nose down (type dependent).
- **Leading-edge devices** (slats, slots, Krueger): raise the critical AoA.
- **Spoilers**: roll assistance, speed brakes, lift dumping.
- **Vortex generators**: energise the boundary layer.

## Transonic (DGCA-SYL App D §2.2)

- **Mcrit**: the free-stream Mach at which local flow first reaches M 1.
- **Shock waves**: shock-induced separation leads to buffet.
- **Mach tuck**: the centre of pressure moves aft. A Mach trimmer corrects it.
- **Buffet onset**: low-speed and high-speed. The "coffin corner" is at high altitude.
- **Supercritical aerofoils** raise the drag-divergence Mach.

## Stability (DGCA-SYL App D §2.3)

- **Static stability**: the initial tendency to return. **Dynamic stability**: the response over time.
- **Longitudinal stability**:
  - The CG must be ahead of the **neutral point**. Static margin = NP − CG.
  - A forward CG is more stable but needs more elevator force.
  - **Phugoid**: a long-period speed and height exchange.
  - **Short period**: AoA oscillation of a few seconds, heavily damped.
  - Stick force per g.
- **Directional stability**: fin, keel area, sweep.
- **Lateral stability**:
  - from dihedral, high wing, and sweepback;
  - a slip produces a restoring roll.
- **Lateral-directional modes**:
  - **Dutch roll**: lateral stability strong compared with directional stability. Yaw dampers on swept-wing jets.
  - **Spiral instability**: directional stability strong compared with lateral stability.

## Control (DGCA-SYL App D §2.4)

- **Adverse yaw**: the down-going aileron has more induced drag. Coordinate with rudder. Differential or Frise ailerons reduce it.
- **Balances**: aerodynamic (horn, inset hinge) and **mass balance** (to prevent flutter).
- **Tabs**:
  - trim tab;
  - balance tab;
  - anti-balance tab;
  - servo tab;
  - spring tab.
- **Multi-engine**:
  - **VMCA**: minimum control speed in the air with the critical engine inoperative. At most 5° bank toward the live engine (certification, K).
  - **VMCG**: on the ground.
  - VMCL: in the landing configuration.

## Limitations (DGCA-SYL App D §2.4)

- **Flutter**: aeroelastic. Prevented by stiffness and mass balance. Defines VD.
- **Aileron reversal**: at high speed wing twist reverses the effect.
- **Design speeds**:
  - VS0 / VS1;
  - VA: design manoeuvring speed;
  - VB: design speed for maximum gust intensity;
  - VC: design cruise speed;
  - VD: design dive speed;
  - VNO, VNE;
  - VMO / MMO;
  - VRA: rough-air speed;
  - VFE, VLO / VLE.
- **V-n diagram**: the limit load factors for the category.
  - Normal +3.8 / −1.52.
  - Utility +4.4 / −1.76.
  - Aerobatic +6 / −3.
  - (CS-23 / FAR 23 legacy values, K.)
- **Gust envelope**: ±50 ft/s at VC and ±25 ft/s at VD (FAR 23 legacy, K).

## Propellers (DGCA-SYL App D §2.5)

- **Blade angle**, AoA, helix angle. Fixed pitch versus constant speed (governor).
- **Left-turning tendencies** for a clockwise propeller seen from the cockpit:
  - **torque reaction** rolls the aircraft left;
  - the **spiralling slipstream** strikes the left side of the fin and yaws left;
  - **gyroscopic precession** on pitch changes: raising the tail yaws left;
  - **P-factor** (asymmetric blade effect at high AoA) yaws left.
- **Feathering**: blades turned edge-on to minimise drag after engine failure. Windmilling causes high drag.

## Flight mechanics (DGCA-SYL App D §2.6)

- **Steady flight**: L = W and T = D.
- **Climb**:
  - sin γ = (T − D) / W;
  - rate of climb = V·(T − D)/W = excess power / W.
- **Glide**: at L/D max for best range.
  - Glide angle tan γ = D/L.
  - Best glide speed falls with lower weight. Glide angle does not change with weight; glide time does.
- **Turns**:
  - n = 1/cos φ;
  - radius r = V² / (g·tan φ);
  - rate ω = g·tan φ / V.
  - **Rate one** (3°/s) bank ≈ TAS/10 + 7.
- **Asymmetric thrust**: see VMCA above.
- **Emergency descent**: per the aircraft's procedure.
- **Windshear**: met_clouds_hazards.md.

## In the sim

The FDM and aircraft data are the aircraft agent's scope (docs/knowledge/aircraft/). No CPL-specific discrepancies were checked here.
