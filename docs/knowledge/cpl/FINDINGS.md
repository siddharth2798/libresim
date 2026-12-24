# CPL audit of libresim: findings

- **Scope**: the sim checked against CPL ground-school rules for:
  - ATC phraseology;
  - altimetry and TA/TL;
  - magnetism;
  - navaids;
  - weather reporting;
  - transponder;
  - planning;
  - aerodrome rules.
- **Method**: read the code; measure headless where useful.
- Source tags are listed in SOURCES.md. Elevations are from AIP-AD2: VAPO 1943 ft, VOBL 3003 ft, VILH 10,839 ft, VABB 40 ft, VOGO 188 ft, VOCI 30 ft.
- **Probe**: game/tests/debug_kb_cpl.gd plus .tscn. Not in the suite. Run headless with `--audio-driver Dummy`.
  - Its output is quoted as "probe".
  - The run also printed unrelated parse errors for `CameraOrbit`: game/ui/camera_orbit.gd is untracked and its class cache is not imported. That file belongs to another agent and was left alone.
- **Severity**:
  - **P** = wrong in a way a pilot would notice.
  - **m** = minor.
  - **c** = cosmetic.

## Ranked summary

| # | Sev | Finding |
|---|---|---|
| F-01 | P | The VFR clearance "climb not above 2000 ft" is a fixed AMSL value at every aerodrome. It is 57 ft above Pune, and below the field at Bengaluru and Leh. |
| F-15 | P | ATC picks the runway by headwind only. At Leh it can clear landings on 25 and take-offs from 07; the AIP makes this one-way (land 07, take off 25). |
| F-02 | P | The airline profile uses a fixed 5000 ft initial climb, FL100 and 3000 ft approach/go-around altitude. These are below the field at Leh, 3000 ft is below the field at Bengaluru, and FL100 is used below the TA at Kochi and Leh. |
| F-07 | P | ATIS and tower temperature is the sea-level weather temperature, not the aerodrome's: +21.5 °C too warm at Leh, +5.9 °C at Bengaluru. |
| F-08 | P | ATIS cloud base is AMSL; reports should give height above the aerodrome. |
| F-08a | P | The live METAR parser applies TEMPO/BECMG trend groups and VC weather as present weather (measured). |
| F-09 | P | Cloud base is AMSL in presets and clamped to 800–12,000 ft AMSL in the live weather. At Leh every cloud ends up at most about 1160 ft above the field; the Monsoon preset base is below Pune. |
| F-03 | m | The altimeter has no temperature error: static pressure ignores the ISA deviation (measured). |
| F-04 | m | Magnetic variation is −0.3° and dip 26° everywhere. Real: Leh 2.45° E / 53.5°, Kochi 1.5° W / 8°. |
| F-05 | m | All headings are grid headings of one TM projection. Convergence is up to 2.3° (Leh), and true winds are applied in the grid frame. |
| F-06 | m | Tower and ATIS wind is true; ATS gives magnetic. |
| F-10 | m | The "final" call is suggested from 6.5 NM and asked for at 5.5 NM from the airport; "FINAL" is 4 NM from touchdown (beyond that, "LONG FINAL"). |
| F-11 | m | ATIS has no observation time and no transition level; TA/TL is not modelled. |
| F-12 | m | "Squawk VFR" and default code 7000 have no Indian basis, and the squawk generator can issue 2000. |
| F-13 | m | No MAYDAY, PAN, 7700 or 7500 handling. |
| F-14 | m | LOC reception is 18 NM in ±35° (should be 25 NM in ±10°); NDB is a fixed 50 NM with no errors. |
| F-15b | m | Live temperature is clamped to 5–45 °C at sea level, so real Leh winter values cannot be shown. |
| F-09a | c/m | Speech: calm below 2 kt (should be below 1 kt); gusts above mean + 3 kt (should be ≥ 10 kt); visibility and QNH rounded to nearest (should round down). |
| F-16 | c | Icing stops at −20 °C even in Cb; Cb tops are about 11 km. |

Fixed in the aerodrome-relative ATC and weather pass (2026-12-21): F-01, F-02, F-07, F-08, F-08a, F-09, F-09a, F-15 (ATC and, since 63126a6, the taxi route) and F-15b. Each has a **Status** line below with the values before and after.

Fixed in the north-references pass (2026-12-21, core/mag_field.gd): F-04, F-05 (game side; the data stays grid by design) and F-06.

Fixed in the ATC and instruments pass (2026-12-21):
- F-10: the "final" call is suggested within 4 NM of touchdown (`AtcAssist.final_nm`: along the approach to the threshold when lined
  up, else from the airport), not from 6.5 NM or as soon as the controller asks. Test: test_atc_assist.gd (4.9 NM: no; 3.8 NM: yes).
- F-11: ATIS gives "time hhmmZ" (the IST clock less 5.5 h, rounded down to :00 / :30) and "Transition level FLnn": the lowest
  500 ft step at least 1000 ft above the TA on the reported QNH (`AtcAerodrome.transition_level_fl`; VABB 1013: FL70, 995: FL75).
  The 1000 ft layer is this sim's choice; India publishes only the TA. Test: test_atc_field.gd.
- F-12: no "squawk VFR" (keep the last code); the generator never draws 2000 (`AtcController.draw_squawk`). The cockpit default
  7000 stays. Test: test_atc_field.gd.
- F-14 (LOC): 25 NM within 10° and 17 NM to 35° (`NavRadios.loc_covered`). The NDB stays a fixed 50 NM. Test: test_nav.gd.
- F-16 (icing): a Cb cell ices to −40 °C, tapering from −15 (`IcingRates.temp_factor`). Cb tops unchanged. Test: test_icing.gd.

Fixed in the emergency and traffic pass (2026-12-24):
- F-13: MAYDAY, PAN PAN, cancelling, and 7700 / 7600 / 7500 on the transponder (atc/atc_emergency.gd, atc_squawk.gd, atc_trouble.gd). Test:
  test_atc_emergency.gd.

## Details

### F-01 VFR departure altitude limit is fixed AMSL (P)

- **Status: fixed.** `AtcAerodrome.vfr_limit_ft`: the 500 ft step above field + 1500 ft. Before: 2000 ft everywhere. After: VABB 2000, VAPO 3500, VOBL 5000, VILH 12,500. Test: test_atc_field.gd `test_atc_vfr_limit_clears_the_field`.
- **Where**:
  - game/atc/atc_controller.gd:9 `const ALT_LIMIT_FT := 2000.0`;
  - used in game/atc/atc_slots.gd:21 (`"alt_limit": AtcController.ALT_LIMIT_FT`);
  - template game/atc/phraseology.json:50.
- **Sim (probe)**: "VT-ABC, cleared VFR, via the Lonavala route, departure runway 07, climb not above 2000 feet, squawk 4521, QNH 1012."
  - The same 2000 ft is given at every aerodrome.
  - Above the field: VAPO +57 ft, VOBL −1003 ft, VILH −8839 ft.
- **Rule**: a VFR altitude restriction must be achievable and legal.
  - Minimum heights: 500 ft above ground, 1000 ft above the highest obstacle over congested areas (AIP-ENR1.2 §5).
  - Levels below the minimum flight altitude are not assigned (D4444 4.10.3.1, for IFR).
  - Normal circuit height is about 1000 ft above aerodrome level (K).
- **Test that fails now**: in test_atc_rules.gd, build slots for VAPO, VOBL and VILH from NavDatabase elevations. Assert `alt_limit_ft >= elevation_ft + 1000` and that it is a multiple of 500.

### F-15 Leh one-way runway use ignored (P)

- **Status: fixed in ATC.** facilities.json `runway_rules` (VILH: land 07, take off 25); `AtcWorld.geometry` gives `rwy` (take-off) and `rwy_land`; `arrival_runway` and `runway_for` never give a forbidden end, even when lined up with 25 or after a 25 departure. Before: 25 both ways in a 250/15 wind. After: land 07, take off 25 for any wind. Test: test_atc_field.gd `test_atc_leh_*`.
  - The taxi route: **fixed** too (commit 63126a6): taxi guidance and ATC score the runway with the same helpers and the same `runway_rules`, so the guidance leads to 25 for take-off at Leh in any wind.
- **Where**: game/atc/atc_world.gd:113-121 (score at :116-117). The runway in use is the max of `GroundChoice.runway_score(headwind, length)` over all ends. There is no per-aerodrome rule (no VILH entry in game/atc).
- **Rule**: AIP-AD2 VILH AD 2.20 — "All landings on Runway 07 and take-offs from Runway 25 only".
  - Item 2: within 25 NM, descend below 24,000 ft only in visual contact with terrain.
- **Test**: an AtcWorld snapshot at VILH with wind 250/15 kt. Assert that the runway for an arrival is 07(L/R) and for a departure 25(L/R). Currently 25 for both.

### F-02 Airline altitudes fixed (P)

- **Status: fixed.** atc_aerodrome.gd; TA table in facilities.json `transition_altitude_ft` (the ENR 1.7 rows in altimetry_ta_tl.md; others 6000 ft or field + 4000).
  - Approach / go-around: the 500 ft step above field + 2500. Before 3000 everywhere; after VABB 3000, VOBL 6000, VILH 13,500.
  - Initial climb: the 1000 ft step above field + 4500, at most the TA. Before 5000; after VABB 5000, VAPO 7000, VOBL 7000, VILH 16,000.
  - Climb level: FL100, or the first 1000 ft level 2000 ft above the TA. Before FL100; after VABB FL100, VOCI FL130, VILH FL260.
  - Test: test_atc_field.gd `test_atc_airline_altitudes_clear_the_field_and_use_flight_levels_above_the_ta`.
- **Where**:
  - game/atc/atc_profile.gd:13-15 (INITIAL_ALT_FT 5000, CLIMB_FL 100, GO_AROUND_ALT_FT 3000; probe confirms);
  - used in atc_slots.gd:25-26;
  - phrases in phraseology.json, airline profile: "initial climb {alt_init} feet", "climb {fl}", "descend {alt_next} feet … cleared {appr} approach", "climb straight ahead {alt_next} feet".
- **Rule**:
  - Clearances must be above the minimum altitudes (D4444 4.10.3.1).
  - At or below the TA, vertical position is altitude, not flight level (D4444 4.10.1.1; AIP-ENR1.7 §2.1.2).
  - TA: VOCI 11000, VILH 24000, VOBL 7000 (AIP-ENR1.7 §7).
  - "Climb FL100" at VOCI or VILH is below the TA. "Descend 3000 ft" at VOBL is 3 ft below the field.
- **Test**: test_atc_airline.gd at VOBL and VILH. Assert the approach and go-around altitude exceed elevation + 1500 ft. Assert the climb level is spoken as a FL only when it is above the aerodrome TA.

### F-07 ATIS/tower temperature is sea-level (P)

- **Status: fixed.** `AtcAerodrome.field_temp_c`: sea-level temp_c − 0.0065 × field elevation (AtcWorld now carries `apt_elev_m`). Before: 30 °C at Leh with the default weather. After: 8.5 °C. Dew point: weather/dewpoint_c is already the field value (live_map.gd), so it is spoken unchanged. Test: `test_atc_reports_the_field_temperature`.
- **Where**:
  - game/atc/atc_world.gd:50-51 copies `weather/temp_c` into `w.temp`;
  - atc_slots.gd:20 speaks it.
  - weather/temp_c is the sea-level temperature (weather.gd DEFAULTS; live_map.gd converts field T to sea level with +0.0065·elev).
- **Sim**: the default 30 °C is spoken at every aerodrome.
- **Rule**: ATIS and local reports give the aerodrome's observed air temperature (A3 local routine reports, K; A11 ATIS contents, K).
- **Error**: 0.0065 × elevation in metres = Pune 3.8 °C, Bengaluru 5.9 °C, Leh 21.5 °C (derived).
- **Test**: snapshot with temp_c 30 and apt VILH. Assert the slot `temp` ≈ 8.5 ±0.5. Currently 30.
  - Check dew point the same way: weather/dewpoint_c was not traced.

### F-08 ATIS cloud base AMSL (P)

- **Status: fixed.** `AtcAerodrome.cloud_height_ft`: AMSL base − field elevation, rounded down to 100 ft, never below 0. Before: "scattered 4500 feet" at Pune. After: "scattered 2500 feet". Test: `test_atc_cloud_is_height_above_the_field_rounded_down`.
- **Where**: atc_slots.gd:33 (`_clouds`) uses `cloud_base_ft`, which is AMSL (weather.gd:8 "cloud_base_ft (AMSL)").
- **Rule**: cloud base in METAR, local reports and ATIS is height above aerodrome elevation (A3 App 3 cloud reporting, K; met_reports_decoding.md).
- **Example**: the Fair preset base of 4500 ft AMSL at Pune is spoken as "(amount) 4500". The actual height is 2557 ft above the field. The amount word depends on cloud_cover; this was read from the code, not run.
- **Test**: slots at VAPO with cloud_base_ft 4500. Assert spoken height 2500 (rounded down to 100 ft). Currently 4500.

### F-08a METAR trend and VC parsed as present weather (P)

- **Status: fixed.** live_metar.gd stops at TEMPO, BECMG, RMK and NOSIG; VC and RE tokens are not present weather (raw string, JSON wxString and `precip_of`). Before: TEMPO string gave 2 layers, wx "TSRA", cb true; VCSH gave wx "VCSH" (precip 0.25). After: 1 layer, wx "", cb false; VCSH gives precip 0. Tests: test_live_field.gd `test_metar_*`.
- **Where**: game/world/live/live_metar.gd:48-91. The token loop does not stop at TEMPO, BECMG or RMK. `_is_wx` accepts VC tokens.
- **Probe**: `… FEW040 M05/M15 Q1020 TEMPO 3000 TSRA BKN015CB` gives `layers [FEW040, BKN015 cb]`, `wx "TSRA"`, `cb true`. `… VCSH SCT030 …` gives `wx "VCSH"`.
- **Rule**:
  - Trend groups are forecasts for the next 2 h (A3 trend, K).
  - VC is 8–16 km from the aerodrome, not at it (A3, K).
- **Test**: in test_live_map.gd or a new test_live_metar.gd:
  - Parse the TEMPO string; assert one layer, `wx == ""`, `cb == false`.
  - Parse the VCSH string; assert precipitation is 0.
  - Both fail now.

### F-09 Cloud base AMSL in presets and live clamp (P)

- **Status: fixed.** weather/cloud_base_ft stays AMSL. `Session.setup.cloud_base_ft` (presets, the start-screen slider, `--clouds`, lessons, challenges) is now the height above the departure airport; `LiveApply.push` adds the field elevation (new `FieldElev`, airports.json parsed once). Live: the pack stays AMSL and is pushed as is; `into_setup` shows the height above the field on the slider. The live clamp is 100–45,000 ft AMSL (was 800–12,000).
  - Before: Monsoon 1200 ft AMSL (below Pune and Leh); Leh BKN030 = 13,839 clamped to 12,000. After: Monsoon 1200 ft above the field at Pune (3142 AMSL) and Leh (11,882 AMSL in the data's 10,682 ft elevation); 13,839 kept.
  - Two challenges keep their old deck: strip_aamby 4300 AMSL → 2000 above the 2262 ft strip (listed in test_challenge_golden.gd DELIBERATE), valley_leh 20,000 AMSL → 9300 above the field.
  - The in-flight F10 slider (ui/settings_menu.gd) was AMSL 1000–12,000, so at Leh it could not place a deck more than about 1300 ft above the field. **Fixed 2026-12-24:** it sets the height above the departure field, like the start screen.
  - Tests: test_live_field.gd `test_live_clamp_keeps_a_high_field_cloud_and_cold_air`, `test_preset_cloud_bases_are_above_the_departure_field` (needs data/).
- **Where**:
  - presets in game/core/session.gd:33-39 (bases 1200–6000 ft AMSL);
  - menu in ui/menu/weather_choices.gd:13 (800–12,000 ft "above sea level");
  - live clamp in game/world/live/live_apply.gd:9-10, `"cloud_base_ft": [800.0, 12000.0]`.
- **Sim**:
  - The Monsoon preset base of 1200 ft AMSL is below Pune (1943 ft).
  - All presets are below Leh.
  - A live Leh METAR of BKN030 maps to 13,839 ft AMSL, then is clamped to 12,000 (1161 ft above the field).
- **Rule**: weather is reported above the aerodrome (A3). Physical consistency matters: a cloud deck below the ground is not drawn, so the pilot sees no cloud.
- **Test**: `LiveApply.for_sim({"cloud_base_ft": 13839.0}).cloud_base_ft == 13839`. Also: preset bases applied at VILH are above field elevation. Both fail now.

### F-03 No altimeter temperature error (m)

- **Status: fixed** (Dec 2026). The atmosphere has a station elevation (`AtmosphereISA.station_m`): the QNH is reduced through the ISA
  up to it, and the pressure falls through the real air above it. `FieldElev.around` gives the elevation, blended between the
  aerodromes by distance (weights 1/d⁴), and the weather node publishes it as `environment/station_m`. After: 1,000 m above Leh at
  ISA −30 the altimeter reads 100 to 150 m high; on the field it reads the elevation. The flight-data bar, the pause screen and ATC
  use the same reading (`instruments/altimetry.gd`); an air start on a route leg is placed so the altimeter reads the planned
  altitude on a warm day. Test: `test_altimetry.gd`.
- **Where**: game/fdm/atmosphere_isa.gd:26-33. `pressure = qnh_pa * pow(t_std / T0, EXP)` uses the ISA temperature regardless of `delta_t`.
- **Probe**: QNH 1013.25, true 4256 m. Indicated: 4256.0 m at ΔT −30, 0 and +20 K.
- **Rule**: in cold air the true altitude is below the indicated altitude, by about 4 % per 10 °C below ISA, of the height above the station (D8168 Vol I Part III Sec 1 Ch 4, K; AIM 7-3, K).
  - At 1000 m above Leh at ISA −30, about 125 m (410 ft) (derived).
- **Fix hint**: keep QNH defined via ISA at the station (the altimeter must read elevation on the ground). Above the station, integrate hydrostatically with T = T_ISA(h) + ΔT.
- **Test**: in a new test_altimetry.gd, with ΔT −30 and the field at 3304 m, the reading at 1000 m above the field exceeds true by ≥ 100 m. With ΔT 0 the error is < 1 m. The first assertion fails now.
- **Risk**: changes the pressure altitude seen by engines and autopilots. Run the full suite.

### F-04 Constant variation and dip (m)

- **Where**:
  - magnetic_compass.gd:9-10 (−0.3°, 26°);
  - gps.gd:12;
  - ils_autotune.gd:18;
  - adirs.gd:9;
  - gfc700_inputs.gd:13;
  - autoflight_inputs.gd:14;
  - g1000_data.gd:11;
  - nav_database.gd:28 (VOR default).
  - The sign convention is correct.
- **Real values** (WMM 2026-12-20): Mumbai 0.0°, Pune 0.1° W, Goa 0.6° W, Bengaluru 1.0° W, Kochi 1.5° W, Thiruvananthapuram 1.7° W, Leh 2.45° E.
  - Dip: 28° Mumbai, 15° Bengaluru, 8° Kochi, 4° Thiruvananthapuram, 53.5° Leh.
  - AIP-AD2 MAG VAR: VOBL 1.83° W (2010), VOCI 2.12° W (2010), VILH 2.00° E.
- **Effect** (with F-05): magnetic heading, course and radial errors of +1.7° to +2.0° in Karnataka and Kerala.
  - Compass turning and acceleration errors are about 3× too large in Kerala and about half the real size at Leh.
- **Test**: a per-region field table, e.g. `MagField.at(lat, lon)`. Assert variation at VOCI is between −1.6° and −1.0°, and dip at VILH > 50°. Fails now.
- **Status: fixed** (2026-12-21). core/mag_field.gd holds the WMM values above (dip at Pune 27° and Goa 20° by latitude) and blends them by inverse-distance weighting; every former constant (the eight sites above, route_edit.gd, map_route_layer.gd, gfc700.gd, autoflight.gd) now takes the field at the aircraft, the station or the aerodrome. Before → after: variation VOCI −0.3 → −1.5, VOBL −0.3 → −1.0, VILH −0.3 → +2.45, Mumbai −0.3 → 0.0; dip VILH 26 → 53.5, VOCI 26 → 8. Compass northerly turning lag after 3 s at 20° bank from north: Leh 23.6°, Kochi 3.6° (was the same 26° dip at both). A VOR keeps navaids.json's own `mag_var_deg` where the data has one. Test: test_mag_field.gd.

### F-05 Grid north used as true north (m)

- **Where**:
  - tools/common.py:15-22: one tmerc projection at lon 73.40 for all regions;
  - tools/09_runways.py:123 ("grid north == true north here") stores `heading_true`;
  - tools/14_ils.py:37 `course_true`;
  - the FDM heading.
- **Rule**: true north is along meridians (nav_general_charts.md). Grid convergence γ ≈ Δλ·sin φ: Leh 2.33°, Bengaluru 0.98°, Kochi 0.53° (derived).
- **Effect**:
  - Runway and ILS "true" courses and the DI are offset by γ.
  - METAR true winds are applied in grid axes.
  - Real-minus-sim magnetic, including F-04: Bengaluru +1.7°, Kochi +1.7°, Thiruvananthapuram +2.0°, Leh −0.4° (convergence offsets the E variation there).
- **Test**: a Python tool test. For VILH runway ends, the projected-grid bearing minus the geodesic true bearing (pyproj Geod) is about 2.3°; the test asserts < 0.1°. Fails now.
  - Alternatively, apply γ when publishing true and magnetic values in game code.
- **Status: fixed in game code** (2026-12-21); the data stays grid by design (runways.json `heading_true`, ils.json `course_true`, the FDM heading: docs/USAGE.md "North references"). `MagField.convergence_deg` (Snyder TM, two terms): VILH 2.33°, matching the stored 68.46 against the geodesic 70.78. Magnetic = grid + γ − variation everywhere it is shown; true winds are turned into grid axes (`Weather._from_dir_to_ned`, grid = true − γ); runway-in-use (ATC), setup checks, the start screen's head / cross wind and challenge winds compare the true wind with the runway's true heading. Before → after, real-minus-sim magnetic: Bengaluru +1.7° → 0, Kochi +1.7° → 0, Thiruvananthapuram +2.0° → 0, Leh −0.4° → 0. ADIRS heading on Leh 07 (grid 68.46): 68.76 → 68.34 (real 70.78 − 2.45 = 68.33). A true north wind at Leh: from grid 000.0 → 357.7. The taxi guidance's runway choice was never mixed once the wind turned grid: it scores the grid wind vector (environment/wind_ned) against the grid heading, ATC the true wind against the true heading. Both now use one pair of helpers, `GroundChoice.headwind` and `headwind_true`, and a test checks that they agree at Leh. Open: the flight log records grid headings. Test: test_mag_field.gd (`test_mag_field_taxi_and_atc_runway_choice_agree`).

### F-06 ATS wind given in true degrees (m)

- **Where**: atc_slots.gd:18 uses `w.wind_dir` = weather/wind_dir_deg ("from, true").
- **Rule**: "Information on surface wind direction obtained from the ATS surface wind indicator and passed to pilots by ATS units is given in degrees magnetic" (D4444 11.4.3.2.3 Note, R). India lists the "wind direction for landing and take-off" unit as degrees magnetic (AIP-GEN2.1 §1.1 item 6, R).
- **Test**: at VOCI with true wind 004°, ATIS says "010" (magnetic about 005.5). Currently "360".
- **Status: fixed** (2026-12-21). `AtcSlots.wind_mag`: true − the variation at the aerodrome (at the aircraft away from one), then rounded to 10° as before. Before → after: VOCI true 004 "360" → "010"; VILH true 256 "260" → "250" (253.6 magnetic). The ATIS letter still changes on the true wind (a 10° change is the same either way). Test: test_mag_field.gd `test_mag_field_atc_wind_is_magnetic`.

### F-10 "Final" distance (m)

- **Where**:
  - atc_assist.gd:11 `FINAL_NM := 6.5` (suggests the pilot's "final");
  - atc_monitor.gd:248 asks "report final" at 5.5 NM, measured from the airport position, not touchdown.
- **Rule**: "LONG FINAL" when turning onto final more than 4 NM (7 km) from touchdown, or at 8 NM on a straight-in approach. "FINAL" is required at 4 NM (D4444 12.3.4.15 Note, R).
- **Test**: the assist at 6 NM from the threshold on the extended centreline must not suggest "final" (expect "long final" or nothing); at 3.5 NM it suggests "final". Fails now.

### F-11 ATIS content and TA/TL (m)

- **Where**:
  - phraseology.json ATIS template (no time, no TL);
  - docs/ATC.md says TA is not modelled.
- **Rule**:
  - ATIS includes the observation time and the transition level (A11 ATIS, K).
  - The TL is given before reaching it in descent (D4444 4.10.4.3, R).
  - India publishes the TA per aerodrome (AIP-ENR1.7 §7; altimetry_ta_tl.md).
- **Test**: the airline-profile ATIS at VABB contains "transition level" and a time group. Fails now.

### F-12 Transponder practice (m)

- **Where**:
  - nav_radios.gd:33 (default 7000);
  - phraseology.json depart_vfr "frequency change approved, squawk VFR";
  - atc_controller.gd:39 (squawk = digit 2–6, then three 0–7 digits; 2000 is possible).
- **Rule**:
  - India assigns an SSR code on departure and aircraft keep the last assigned code (AIP-ENR1.6 §13.2.1).
  - 2000 is for aircraft not assigned a code (§13.7.1 i).
  - No VFR conspicuity code was found in ENR 1.6.
  - D4444 12.4.3 has no "SQUAWK VFR".
- **Test**: the depart_vfr text does not contain "squawk VFR". Drawing 20,000 seeded squawks never yields 2000. (7xxx cannot occur: the first digit is 2–6.) The first assertion fails now; the second fails whenever a seed draws 2-0-0-0, which has probability 1/2560 per draw.

### F-13 No distress or urgency handling (m)

- **Status: fixed** in game/atc/ (atc_emergency.gd, atc_squawk.gd, atc_trouble.gd; docs/ATC.md "Emergencies"). Before: only `system.com_failed`. After: MAYDAY and PAN PAN calls with the parts in the D4444 15.3 order, a reply with priority and a runway, "stop transmitting, MAYDAY" for distress only, "distress traffic ended" after it; 7700 acknowledged, 7600 with light signals when COM1 is dead, 7500 one plain "confirm squawk 7500" and nothing on the screen. Not modelled: search and rescue, interception signals, a relay by other aircraft. Test: `test_atc_emergency.gd`.
- **Where**: phraseology.json has only `system.com_failed` ("Squawk 7600 …").
- **Rule**: MAYDAY/PAN format and 7700/7500 handling (D4444 Ch 15; AIP-ENR1.6 §13.3–13.5; radiotelephony.md).
- **Test**: setting the squawk to 7700 makes ATC acknowledge an emergency, and a pilot MAYDAY template exists. Fails now.

### F-14 Navaid coverage and errors (m)

- **Where**: nav_radios.gd:110 (LOC `< 18 NM and < 35°`); nav_radios.gd:146 (NDB `< 50 NM`).
- **Rule**:
  - LOC coverage is 25 NM within ±10°, 17 NM from 10° to 35° (A10 Vol I 3.1.3.3, K).
  - NDB rated coverage is per station (ENR 4.1, K), with night, coastal and thunderstorm errors (radio_navigation.md).
- **Test**: at 22 NM on the localizer centreline, NAV valid = true. Fails now.
  - NDB: no test proposed until per-station ranges are in the data.

### F-15b Live temperature clamp (m)

- **Status: fixed.** live_apply.gd temp_c clamp −40 to +60 °C sea-level (was 5 to 45). Before: `for_sim({"temp_c": 1.5})` gave 5. After: 1.5. The start-screen temperature slider is still 5–45 °C sea level. Test: `test_live_clamp_keeps_a_high_field_cloud_and_cold_air`.
- **Where**: live_apply.gd:9 `"temp_c": [5.0, 45.0]` (sea-level).
- **Effect**: a Leh field temperature of −20 °C becomes sea-level +1.5 → clamped to 5 → field −16.5 °C. Hot Leh summer afternoons above about +23.5 °C field (+45 sea-level) are also capped.
- **Test**: `LiveApply.for_sim({"temp_c": 1.5}).temp_c == 1.5`. Fails now.

### F-09a Spoken wind, visibility and QNH formatting (c/m)

**Status: fixed** in atc_speech.gd. Before → after: 1.5 kt "calm" → "270 degrees 2 knots" (calm below 1 kt; "1 knot" singular); 10G14 "gusting 14" → no gust (gust from mean + 10 kt); 1250 m "1300 metres" → "1200 metres" (50 m steps below 800 m, whole km rounded down from 5 km); QNH 1012.7 "1013" → "1012". Test: `test_atc_wind_visibility_and_qnh_follow_annex_3_rounding`.

Where: atc_speech.gd:88-126.

| Item | Probe | Rule |
|---|---|---|
| Calm | "calm" at 1.5 kt | calm is < 1 kt (A3 App 3 4.1.5.2 d, R) |
| Gust | "10 knots gusting 14" | a gust is reported when the max exceeds the mean by ≥ 10 kt (A3 App 3 4.1.5.2 c 2, R) |
| Visibility | 1250 m → "1300 metres" | round **down**: 1200; steps of 50 m below 800 m (A3 App 3 4.2.4.1, R) |
| QNH | `round()` | India gives QNH rounded down to the whole hPa (AIP-ENR1.7 §1.3). Rounding up makes the altimeter over-read by up to about 14 ft. |

**Test**: `AtcSpeech.wind(270, 0.8, 0) == "calm"` but `wind(270, 1.5, 0) != "calm"`; `wind(270, 10, 14)` has no gust; `visibility(1250) == "1200 metres"`; `qnh(1012.7) == "1012"`.

### F-16 Icing and Cb tops (c)

- **Where**:
  - icing_rates.gd:8-9 (no accretion below −20 °C for any cloud kind);
  - cloud_storm.gd:5 (Cb top about 11 km).
- **Rule**: supercooled water can persist to about −40 °C in Cb (AWH, K). Indian Cb often tops 12–16 km (K).
- **Test**: `IcingRates.cloud_rate(1.0, CUMULONIMBUS, 1, −25 °C, 60) > 0`. Fails now.

## Checked and found correct

- **ISA constants** (atmosphere_isa.gd) match D7488. QNH-from-QFE in live_map.gd uses ISA, matching the QNH definition. Compressible CAS. Density with virtual temperature.
- **Pitot-static**: alternate static direction, pitot and static blockages, position error from the POH, ram rise (pitot_static.gd).
- **Gyros**:
  - AI erection with turn and acceleration errors;
  - DI drift about 4° per 15 min;
  - turn coordinator canted 30° (gyro_instruments.gd);
  - pendulous compass with turning and acceleration errors (magnetic_compass.gd). Constants are in F-04.
- **Variation sign convention**: mag = true − VAR, with West negative.
- **VOR**: radial with station variation; 10° full scale; cone of confusion; radio horizon 1.23(√h + √h); terrain line of sight; DME slant range.
- **LOC course width**: about 105 m half-width at the threshold, clamped 1.5–3°.
- **GS**: 0.7° full scale; ±8° and 10 NM; approach side only.
- **METAR parsing**: Q and A groups; M temperatures; CAVOK; cloud AGL → AMSL using the field elevation (live_map.gd); true wind into the true wind field.
- **R/T**:
  - ICAO digits;
  - "decimal";
  - QNH spoken digit by digit, including below 1000 ("niner niner eight", probe);
  - "line up and wait";
  - "wind …, runway …, cleared for takeoff";
  - "frequency change approved";
  - phonetic registration call signs;
  - 7600 on COM failure.
- **Microburst model**: downdraft and outflow plausible, milder than the AIM maximum (cloud_storm.gd).
- **Icing band**: +2 to −20 °C with a cloud-type factor and freezing rain. Matches standard texts except F-16.
- **Carburettor icing**: absent, which is correct for the fuel-injected C172S.
- **Cumulus base from spread**: about 125 m per °C (cloud_cycle.gd:22) matches.

## Not checked, and why

- **Lessons and challenges** (game/training/): only the VILH challenge setup was seen. A review of each lesson against CPL procedure needs the lesson pilots run windowed or headless with flights; time-boxed out.
- **tools/28_airways.py, 31_procedures.py, 29_ils_aip.py data** (airway MEA, SID/STAR constraints, ILS categories): the generated data is in data/, which may not be read into context. A check needs a Python script that prints summaries. Not done.
- **AI traffic right of way, VMC minima, night VFR enforcement**: not modelled, so nothing to check.
- **Dew point source frame** (sea level or field) for ATIS: not traced.
- **CPL licensing numbers, Indian oxygen and fuel-reserve rules, alcohol CAR text**: primary CAR texts were not read (air_law_national.md marks them "not verified").
- **Visual effect of cloud below terrain** (F-09) is inferred from code, not seen. No windowed run, per the brief.
- **GPS**: no RAIM or sensitivity model. This is an expected simplification for a Garmin 196-class unit, not a defect.

## Files added in this pass

- **docs/knowledge/cpl/**:
  - SYLLABUS.md, SOURCES.md, FINDINGS.md;
  - air_law_international.md, air_law_national.md, rules_of_the_air.md, airspace_ats_india.md, altimetry_ta_tl.md, sar_interception_signals.md;
  - nav_general_charts.md, magnetism_compasses.md, dead_reckoning.md, radio_navigation.md, gnss_pbn_surveillance.md, instruments.md;
  - met_atmosphere_wind.md, met_clouds_hazards.md, met_india_climatology.md, met_reports_decoding.md;
  - flight_planning_performance.md, human_performance.md, radiotelephony.md, instrument_procedures.md;
  - technical_principles_of_flight.md, technical_systems_engines.md, operational_procedures.md.
- **Probe**: game/tests/debug_kb_cpl.gd, game/tests/debug_kb_cpl.tscn. Not in the suite; delete or keep as the coordinator decides. Godot also created game/tests/debug_kb_cpl.gd.uid.
