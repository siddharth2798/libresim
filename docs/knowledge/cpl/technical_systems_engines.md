# Technical General 2: airframe, systems, electrics, engines, emergency equipment

Syllabus: DGCA-SYL App D §1.1 (airframe and systems), §1.2 (electrics), §1.3 (power plant: piston, turbine, APU, RAT), §1.4 (emergency equipment).

Sources: PHAK Ch 3, 6, 7; FAA Aviation Maintenance Technician handbooks (FAA-H-8083-30/31/32); AFH. All K.

The type-specific details for the C172 / C208 / A320 are in docs/knowledge/aircraft/.

## Airframe (§1.1)

- **Fuselage construction**:
  - truss;
  - monocoque;
  - semi-monocoque: frames, stringers, stressed skin.
  - Fail-safe and safe-life design.
- **Wings**:
  - spars, ribs, skin;
  - cantilever or strut-braced (C172, C208);
  - wet wings, i.e. integral tanks.
- **Stabilisers**: conventional, T-tail, stabilator; trimmable horizontal stabiliser (jets).
- **Landing gear**:
  - tricycle or tailwheel;
  - oleo-pneumatic struts;
  - retraction systems;
  - nose-wheel steering;
  - brakes: disc; **anti-skid** (prevents wheel lock); **autobrake**.
  - Tyre markings and pressures.
  - Hydroplaning (aquaplaning) speed ≈ 9 × √(tyre pressure in psi) kt (dynamic aquaplaning, NASA rule, K).
- **Flight controls**:
  - **primary**: ailerons, elevator or stabilator, rudder;
  - **secondary**: flaps, slats, spoilers, trim;
  - mechanical (cables, push rods), hydraulic-powered, or fly-by-wire (A320 control laws).
- **Hydraulics**:
  - Pascal's law;
  - reservoir, pumps (engine-driven, electric), accumulators, relief valves, actuators;
  - fluids: mineral or phosphate-ester, not to be mixed.
- **Pneumatics**: engine bleed air for air conditioning, pressurisation and anti-ice.
- **Pressurisation**:
  - cabin altitude about 8000 ft maximum;
  - differential pressure;
  - outflow valve;
  - safety and negative-pressure relief valves;
  - rapid decompression (human_performance.md).
- **Ice protection**:
  - pneumatic boots (de-ice);
  - thermal (bleed or electric) anti-ice;
  - TKS fluid;
  - pitot, windshield and propeller heat.
- **Fuel system**:
  - tanks, vents, selector, strainers and sumps (check for water before flight);
  - boost pumps; gravity versus pump feed.
  - Fuel grades: **Avgas 100LL blue**; Jet A-1 straw or clear.
  - Contamination checks. Never put Jet A-1 into a piston engine.

## Electrics (§1.2)

- **Basics**: Ohm's law V = IR; power P = VI.
- **DC**: 14 V or 28 V systems in GA. **Batteries**: lead-acid or NiCd. Thermal runaway in NiCd.
- **Generators and alternators**:
  - an alternator needs field current from the battery;
  - voltage regulator;
  - over-voltage protection;
  - ammeter: positive = charging; loadmeter.
- **Buses**: battery bus, main bus, avionics bus; circuit breakers and fuses.
- **Load shedding** after alternator failure.
- **AC (transport aircraft)**:
  - 115 V 400 Hz three-phase;
  - **IDG / CSD** (integrated drive generator / constant speed drive);
  - **TRU** (transformer rectifier unit) for DC;
  - **inverter** for AC from DC;
  - static inverters;
  - APU generator; RAT.
- **Logic circuits**: AND, OR and NOT gates used in system logic.

## Piston engines (§1.3)

- **Four-stroke Otto cycle**: intake, compression, power, exhaust. Valve overlap.
- **Lubrication**: wet or dry sump. Oil cools, cleans and seals. Watch oil pressure and temperature.
- **Cooling**: air-cooled; baffles; **cowl flaps** (open on the ground and in climb); CHT.
- **Ignition**:
  - dual magnetos, independent of the electrical system;
  - **mag check**: RPM drop and drop difference within POH limits; a rough engine or no drop indicates a fault;
  - a **live (hot) mag** from a broken P-lead is dangerous when propping.
- **Fuel metering**:
  - **Carburettor**: float type. **Carb icing** from fuel evaporation and venturi cooling, likely between about −10 and +30 °C in humid air (PHAK, K). Carb heat lowers power and enriches the mixture.
  - **Fuel injection**: no carb icing. Hot-start difficulty. Fitted on the C172S (IO-360-L2A).
- **Alternate air**: opens automatically or manually if the induction filter ices or is blocked.
- **Mixture**:
  - lean for altitude and density altitude, by EGT or peak RPM;
  - full rich for take-off at low density altitude;
  - leaning for take-off at high fields (Leh, and Pune on hot days) per the POH.
- **Detonation**: uncontrolled explosion of the charge. Causes: low-grade fuel, lean mixture, high CHT.
- **Pre-ignition**: ignition from a hot spot before the spark.
- **Turbocharging**: exhaust-driven, holds sea-level manifold pressure to the critical altitude. **Supercharging**: engine-driven.
- **Propellers**:
  - fixed pitch: RPM varies with airspeed;
  - **constant speed**: governor; the RPM lever sets RPM and manifold pressure shows power;
  - increase RPM before MP, and reduce MP before RPM (classic rule, K).

## Turbine engines (§1.3)

- **Types**:
  - turbojet;
  - turbofan: bypass ratio;
  - turboprop: free turbine (PT6A on the C208) or fixed shaft;
  - turboshaft.
- **Sections**:
  - inlet;
  - compressor (axial or centrifugal);
  - combustor;
  - turbine;
  - exhaust / jet pipe;
  - accessory gearbox.
- **Compressor stall or surge**: from flow breakdown due to AoA on the blades, distortion or rapid acceleration. Bleed valves and variable stators prevent it.
- **Limits**:
  - **EGT / ITT / TGT**: the main hot-section limit;
  - N1 / N2;
  - torque (turboprop).
- **Start malfunctions**:
  - **hot start** (over-temperature);
  - **hung start** (stagnates below idle);
  - no light-off;
  - **wet start** (fuel without ignition; dry motor).
- **Thrust**: F = ṁ·(Vj − V0) + (pj − p0)·Aj. It falls with temperature and altitude.
- **Flat rating**: constant thrust up to a set temperature.
- **Reverse thrust**: clamshell or cascade; beta range on turboprops.
- **Water injection**: older engines, for thrust augmentation.
- **Bleed air**: reduces thrust and raises EGT.
- **Fuel**: Jet A-1. Anti-icing additives; fuel heaters.
- **APU**: small gas turbine for electrical power and bleed on the ground and in flight.
- **RAT**: ram air turbine for emergency hydraulic or electric power.

## Emergency equipment (§1.4)

- **Fire extinguishers**:
  - Halon (BCF) for A, B, C classes in the cockpit;
  - water for class A in the cabin;
  - engine fire bottles (squibs).
- Smoke detectors; fire detection loops.
- **ELT**: 406 MHz Cospas-Sarsat with a 121.5 MHz homer.
- Life jackets and life rafts (overwater). Oxygen: crew, passenger drop-down masks, portable units.
- Emergency exits and lighting; evacuation slides; crash axe; first-aid and medical kits.

## In the sim

Engines, systems and electrics are the aircraft agent's scope.

Checked here only for CPL-relevant points:
- **No carburettor icing model**. Correct for the C172S, which is fuel-injected (IO-360-L2A; see docs/knowledge/aircraft/ for confirmation).
- **Pitot heat and icing protection exist** (game/systems/icing.gd, pitot_static.gd; test_icing_protection.gd). Not audited further.
