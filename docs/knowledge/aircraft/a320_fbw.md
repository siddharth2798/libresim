# A320-200 (ceo): fly-by-wire laws, protections, flight-control surfaces

Grades: P = primary, A = Airbus document from a third-party host, S = secondary. Source keys at the end.
[BRF] is an Airbus training briefing that states it must not be used as an official reference; it is graded A.
"not found" = no usable source; nothing here is guessed.

## Normal law: pitch

- Load-factor (manoeuvre) demand law; auto-trim moves the THS so the elevators return to the THS trail position [BRF 5.11] A.
- Neutral static longitudinal stability (special condition; low-energy awareness required) [EN p.248, SC F-5004] P.
- No stick force per g in a stabilised turn up to 33° bank [EN SC F-8 p.207] P.
- Automatic pitch compensation in turns up to 33° bank [BRF 5.11/5.13] A.
- Load factor limits: at least +2.5 g / −1.0 g clean; +2.0 g / 0 g with high lift extended [EN SC F-8 p.207] P; same in [BRF 5.27] A.
- Pitch attitude limits: 30° nose up, 15° nose down [BRF 5.27] A.
- The nose-up limit reduces at low speed: 30° → 25° in CONF 0–3; 25° → 20° in CONF FULL — S only (FBW docs; code7700 from an
  A330/A340 FCTM). No primary found.
- Flare mode: pitch attitude memorised at 50 ft RA; from 30 ft the reference is progressively reduced to 2° nose down
  [BRF 5.12] A. "Over 8 s": S only (FCOM quoted on PPRuNe).
- Ground law blends into flight law over 5 s after lift-off; the switch takes 0.5 s after lift-off or touchdown [BRF 5.12-5.13] A.
- Sidestick: aft travel limit 16° [NTSB p.48] P.

## Normal law: roll and yaw

- Roll-rate demand: up to 15°/s at full stick [BRF 5.11-5.13] A.
- Zero aileron force in steady sideslip up to 33° bank; stick commands roll rate [EN SC F-1001] P.
- Bank: neutral spiral stability up to 33° (bank held with stick released); positive spiral stability beyond 33°, back to 33°
  when the stick is released; maximum 67° at full stick [BRF 5.11/5.13/5.27] A.
- Bank limit with high-speed protection active: 45° [BRF 5.25] A. FBW docs say 40° and a roll back to 0° with the stick
  released — S. Sources disagree.
- Bank limit with alpha protection active: 45° — S (FBW docs).
- Yaw: turn coordination and yaw damping by the FACs; the rudder pedals act on the rudder mechanically [SFrud p.4; BRF 5.5] P/A.
- Rudder travel limiter: travel reduces with speed. A320 example: at 290 kt the limit is reached at 16 % pedal travel; the STOP
  RUDDER INPUT logic uses a 3 s window [SFrud p.6] P. The schedule (25° below 160 kt to 3.4° at 380 kt): not found (primary).

## Protections

- High-speed protection: above VMO + 6 kt / MMO + 0.01 a nose-up load factor demand is added; with full forward stick held
  the speed is limited to about VMO + 16 kt / MMO + 0.04 [BRF 5.25] A. FBW docs once give MMO + 0.015 — S.
- Autopilot disconnects at VMO + 15 kt / MMO + 0.04 — S only.
- Alpha protection: above αprot the normal law becomes an AOA law (AOA proportional to stick); stick released returns to
  αprot; αmax is not exceeded at full aft stick (FCOM quoted) [NTSB §1.6.3 p.12] P.
- αprot and αmax decrease as Mach increases; Vαprot / Vαmax are not weight-based but follow
  Vα = Vc × √((α − α0) / (αlim − α0)) [SF21 pp.9-10] P.
- Measured AOA thresholds, A320-214, about 68.6 t, low altitude [NTSB §1.16.1.1 p.47] P:
  clean αprot 8°, αmax 11°; CONF 2 αprot 14.5°, αmax 17.5°; below 50 ft αprot 15.5°.
- Aural stall warning at αmax + 4° [BRF 5.26] A.
- Alpha floor (A/THR TOGA): see a320_engines.md. Angles per configuration: S only.
- Low-energy warning "SPEED SPEED SPEED": repeated every 5 s; CONF 2, 3 and FULL only; inhibited below 100 ft RA or when a GPWS
  alert is active (FCOM quoted) [NTSB §1.6.4 pp.12-13] P; works below 2,000 ft RA [AAIB 8/2016] P.
- Load alleviation (A320 only): active above 0.3 g increments; ailerons plus spoilers 4 and 5 deflect symmetrically up
  [BRF 5.29] A.

## Alternate and direct law

- Reconfiguration triggers listed in [BRF 5.14] A (the arrows to "alternate" or "direct" were lost in the copy): triple IRS,
  double RA (gear down), double hydraulic B+G or Y+G, double aileron failure, all spoilers lost, THS jammed, emergency power,
  double self-detected ADC/IRS, double ELAC, double FAC, triple ADC.
- Double hydraulic B+Y is not in that list, and [A320Q] states that it keeps normal law, S. Training notes seen only as a
  search excerpt agree: normal law, autopilot lost, FD and A/THR available, S. An Airbus instructor manual (search excerpt,
  page not readable) says that any two lost hydraulic systems cost the autopilot. FCOM: not checked.
- One lost ADR: normal law. Two lost: alternate law, AP 1+2 and A/THR lost [PP; A320Q; FBWabn] S. Three lost: alternate law
  without protection [FBWabn; A320Q] S; [code7700] says direct (A330/A340 text).
- Speed limit: 320 kt in alternate law, 320 kt / M0.77 in direct law [A320Q; PP] S.
- PFD: amber X in place of the limit marks when a protection is lost [FBWabn; A320Q] S.
- Alternate law: protections lost except load-factor protection and low-speed stability; aural stall and overspeed
  warnings remain; reverts to direct law when the landing gear is extended [BRF 5.15] A.
- Direct law: manual pitch trim, amber "USE MAN PITCH TRIM" on the PFD [BRF 5.16] A.
- Mechanical backup: pitch by the trim wheel (THS), lateral by the rudder pedals; red "MAN PITCH TRIM ONLY" [BRF 5.16/5.23] A.
- Rudder and THS actuators are mechanically controlled [SFrud p.4; BRF 5.5] P/A.
- Alternate-law stall warning at 1.03 VS1g and direct-law reversion at 100 ft RA: S only (A330/A340 FCTM).

## Surfaces

- Slats/flaps per CONF: 1 = 18/0; 1+F = 18/10; 2 = 22/15; 3 = 22/20; FULL = 27/35 (CFM ceo) [TCDS III.10] P.
- Ground spoilers: full extension 50°; on a rejected take-off they extend when wheel speed exceeds 72 kt [BRF 5.32] A.
- Speedbrakes use three surfaces per wing [BRF 5.32] A (panels 2–4 by common usage).
- Speedbrake extension and retraction at high Mach are about half as fast with the AP engaged [SF21 p.15] P.
- Speedbrake maximum deflection with / without AP: not found (primary).
- Elevator 30° up / 17° down; THS 13.5° nose up / 4° nose down; ailerons ±25° with 5° droop with flaps — S only
  (SmartCockpit quiz, flashcards).
- Rudder maximum 25°, rudder trim 20°: not found (primary).
- THS rate, flap/slat travel times, ALPHA/SPEED LOCK values: not found.

## Sources

- [EN] EASA Explanatory Note to TCDS A.064, Annex I, Issue 25. https://www.easa.europa.eu/en/downloads/7397/en
- [TCDS] EASA TCDS EASA.A.064, Issue 63, 24 Nov 2026. https://www.easa.europa.eu/en/downloads/16507/en
- [BRF] Airbus "A319/A320/A321 Flight deck and systems briefing for pilots", STL 945.7136/97, Chapter 5 Flight Controls
  (third-party copy). https://www.slideshare.net/slideshow/a320-flight/253226898
- [NTSB] NTSB AAR-10/03, US Airways 1549. https://www.ntsb.gov/investigations/AccidentReports/Reports/AAR1003.pdf
- [SF21] Airbus Safety First #21, Jan 2016. https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/control-your-speed-in-cruise.pdf
- [SFrud] Airbus Safety First, Apr 2025, "Use of rudder". https://mms-safetyfirst.s3.eu-west-3.amazonaws.com/pdf/safety+first/use-of-rudder.pdf
- [AAIB 8/2016] AAIB Bulletin 8/2016, G-EZTE.
  https://assets.publishing.service.gov.uk/media/578df05140f0b652dd00014c/Airbus_A320-214_G-EZTE_08-16.pdf
- [A320Q] https://a320q.com/a320-flight-control-laws.html ; [PP] https://planepilot.wordpress.com/2011/08/26/adr-1-3-failure-a320/ ;
  [FBWabn] https://docs.flybywiresim.com/pilots-corner/a32nx/a32nx-advanced-guides/protections/abnormallaw/ (all S)
- S: FlyByWire A32NX protections overview (neo)
  https://docs.flybywiresim.com/pilots-corner/a32nx/a32nx-advanced-guides/protections/overview/ ;
  code7700 Airbus control laws https://code7700.com/airbus_control_laws.htm
