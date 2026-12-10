# C208 (Grand Caravan EX) sound sources and licences

Every file in this folder is **synthesised** by `tools/32_c208_sounds.py` (numpy, seeded: the same bytes every run;
it reuses the helpers of `tools/29_generated_sounds.py`). No recordings, no upstream audio: libresim's own work,
GPL-3.0-or-later like the rest of the game. None of it is a Garmin or Textron sample; the chimes are original tones.

Format: mono, 44.1 kHz, 16-bit WAV, DC removed, peak normalised to -3 dBFS. Loops close seamlessly (every tone and
modulation holds a whole number of cycles in the loop, noise is band-shaped by FFT over the loop length). Volume
balance and pitch are set by the `audio.layers` tables in `../aircraft.json`.

Reference engine state of the loops: PT6A-140 gas generator Ng 100 % = 625 Hz shaft; 4-blade propeller at 1,900 rpm =
31.67 Hz shaft, 126.67 Hz blade passing. In game the pitch follows Ng (`engines/1/ng_pct`) or prop rpm
(`engines/1/rpm`), so the start spool-up and the shutdown run-down are the loops themselves.

## Generated (libresim's own work)

| File | What it is | Used for (drive / trigger) |
|---|---|---|
| pt6_whine_loop.wav | compressor whine 3.15 kHz and 4.72 kHz with slow vibrato, 625 / 1,250 Hz shaft orders, 2-9 kHz air rush; 3 s | turbine whine, pitch and volume follow `engines/1/ng_pct` (start, run, run-down) |
| pt6_idle_loop.wav | Ng 52 % whine (1.64 / 2.45 kHz), 1,000 rpm prop thrum (66.7 Hz blade passing), 60-800 Hz exhaust chuff, low rumble; 3 s | ground / flight idle, Ng 30-90 % while `engines/1/running` |
| pt6_power_loop.wav | 1,900 rpm 4-blade buzz (126.7 Hz and 40 harmonics, soft-clipped), 80-1,500 Hz exhaust roar, whine; 3 s | power, pitch with prop rpm, volume with `engines/1/torque_nm` |
| prop_loop.wav | the propeller alone: pulsive blade-passing harmonic series at 126.7 Hz, once-per-rev wobble 31.7 Hz, vortex noise; 3 s | prop buzz, pitch with prop rpm, volume with rpm and torque |
| pt6_beta_loop.wav | 100-4,000 Hz roar slapped at blade passing, low rumble, buzz; 3 s | beta / reverse, `engines/1/beta` x rpm |
| pt6_starter_loop.wav | starter-generator gear mesh 780 / 1,560 / 2,340 Hz, brush noise, compressor at 15 %; 2 s | `controls/starter` or `controls/starter_motor`, pitch with Ng |
| pt6_lightoff.wav | 35-220 Hz combustion whump, rising 0.3-4 kHz rush, crackle; 2.5 s one-shot | ITT rising through 600 K below 45 % Ng |
| pt6_shutdown.wav | roar falling away, whine gliding 1.85 kHz to 250 Hz, fuel cut-off sigh; 6 s one-shot | `engines/1/running` falling |
| prop_windmill_loop.wav | 200-2,500 Hz swish pulsed at blade passing, faint thrum; 3 s | prop turning with the engine stopped (rpm > 60) |
| prop_feather.wav | 62 Hz clunk and knock, swish falling in four steps; 1.8 s one-shot | `engines/1/feathered` rising |
| stall_horn_loop.wav | 470 Hz sawtooth-like buzz (8 harmonics) with 30 Hz roughness, band 0.3-4 kHz; 1 s | `fdm/stall_warning` |
| flap_motor_loop.wav | 940 / 1,880 Hz motor whine, 310 Hz gear with 9 Hz wobble, brush noise; 2 s | flaps moving |
| g1000_caution.wav | struck two-partial bell at 880 Hz; 1.2 s | caution chime: generator off, fuel low left / right |
| g1000_warning.wav | three 1,000 / 800 Hz tone pairs; 2.4 s | warning tone: low volts, oil pressure below 40 psi, ITT over 850 °C |
| avionics_fan_loop.wav | 400-6,000 Hz pink air, 490 Hz fan blade passing; 4 s | display cooling fans while `systems/electrical/avionics_powered` |

Measured by `--check` (2026-12-09): every file peaks at -3.0 dBFS; RMS -8.6 (warning) to -21.5 dBFS (feather); loop
joins no bigger than the 99th-percentile sample step (ratio 0.12-1.09); strongest spectral peaks: whine 3,142 / 4,704 /
625 Hz, idle 67 / 133 / 1,634 Hz, power and prop 127 / 32 / 253 Hz, starter 780 / 1,560 / 2,340 Hz, stall horn 470 /
940 / 1,410 Hz, avionics fan 490 / 980 Hz, chimes 880 Hz and 1,000 / 800 Hz. Not listened to: the balance is a first
guess from these levels.

## Reused from other packs (listed by res:// path in the audio section, not copied)

| File | Used for | Licence |
|---|---|---|
| ../../c172/sounds/wind1.wav | airflow, flap airflow | see ../../c172/sounds/SOURCES.md (fgdata, GPL-2.0) |
| ../../c172/sounds/rain.wav, rain-windshield.wav | rain | fgdata, GPL-2.0 |
| ../../c172/sounds/rumble.wav | tyre rumble, turbulence | fgdata, GPL-2.0 |
| ../../c172/sounds/tires-rolling-asphalt.wav | tyre roll | c172p team, GPL-2.0-or-later |
| ../../c172/sounds/click.wav, click2.wav, flaps-click.wav, lever.wav | switch clicks, flap lever, parking brake, condition lever | c172p team, GPL-2.0-or-later |
| ../../../world/sounds/grass_roll_loop.wav, brake_squeal_loop.wav | grass roll, brake squeal | libresim, tools/29_generated_sounds.py |
