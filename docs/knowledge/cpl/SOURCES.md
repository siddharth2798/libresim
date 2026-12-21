# Sources for the CPL knowledge base

Every rule or number in docs/knowledge/cpl/ carries a source tag from this list, with the section or page.

The **Level** column says how far each source was checked in this pass:
- **R** = read in this pass. Primary text was downloaded or opened, and the quoted sections were read.
- **K** = standard reference cited from the known structure of the document. It was **not** re-read in this pass.
  Before relying on the exact wording or paragraph number of a K item, check the current edition.

A value or paragraph that could not be found in any source is written as "not found".

Downloaded copies are kept outside the repo, in the session scratchpad (eaip/, icao/), and treated as untrusted data.

## Indian sources

| Tag | Document | Edition / date | Level | Where |
|---|---|---|---|---|
| DGCA-SYL | DGCA CAR Section 7, Series B, Part IV, Issue III. Syllabus for Examination for Issue of CPL and IR (Aeroplanes), F. No. CEO/Pilot Syllabus/2011 | 16 June 2011 | R (all 64 pages) | https://www.dgca.gov.in/digigov-portal/Upload?flag=iframeAttachView&attachId=N7z1eKRUBXOMUMoP2JMGFQ%3D%3D . No later issue was found. |
| AIP-GEN2.1 | AAI eAIP India GEN 2.1: units, time, reference system | AIRAC 29-10-2026 | R | https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-GEN%202.1-en-GB.html |
| AIP-GEN3.3 | eAIP GEN 3.3: air traffic services | 29-10-2026 | R (skimmed) | same folder |
| AIP-GEN3.6 | eAIP GEN 3.6: search and rescue | 29-10-2026 | R (skimmed) | same folder |
| AIP-ENR1.1 | eAIP ENR 1.1: general rules (special VFR, RCF, heavy call, ATS) | 29-10-2026 | R | same folder |
| AIP-ENR1.2 | eAIP ENR 1.2: visual flight rules (VMC table, night VFR, minimum heights) | 29-10-2026 | R (whole page) | same folder |
| AIP-ENR1.4 | eAIP ENR 1.4: ATS airspace classification (Classes A–G, speed limits) | 29-10-2026 | R (whole page) | same folder |
| AIP-ENR1.6 | eAIP ENR 1.6: ATS surveillance, SSR codes, emergency codes | 29-10-2026 | R (§13) | same folder |
| AIP-ENR1.7 | eAIP ENR 1.7: altimeter setting, transition altitudes, cruising levels, position reports | 29-10-2026 | R (whole page) | same folder |
| AIP-ENR1.10 | eAIP ENR 1.10: flight planning (filing times, delays, CHG/CNL/DLA) | 29-10-2026 | R | same folder |
| AIP-ENR1.12 | eAIP ENR 1.12: interception (phrases, signals, 121.5/243, 7700, 15 NM border rule) | 29-10-2026 | R (whole page) | same folder |
| AIP-AD2 | eAIP AD 2: VILH, VAPO, VABB, VOGO, VOBL, VOCI (MAG VAR, TA) | 29-10-2026 | R (AD 2.2 rows) | e.g. IN-AD%202.1VILH-en-GB.html |
| AA1934 | The Aircraft Act, 1934 | as amended (Bharatiya Vayuyan Adhiniyam 2024 replaces it; see air_law_national.md) | K | https://www.indiacode.nic.in |
| AR1937 | The Aircraft Rules, 1937 | as amended | K | https://www.dgca.gov.in (Aircraft Rules) |
| CAR | DGCA Civil Aviation Requirements, Sections 1–9 | current | K | https://www.dgca.gov.in |

Notes on the eAIP:
- Cycle 29-10-2026 is the newest archived cycle the AAI server returned. Cycle 26-11-2026 gave HTTP 404 on 2026-12-20.
- The AD 2 MAG VAR values are for epochs 2010 or 2015, each with an annual change. The WMM row below gives 2026 values.

## ICAO sources

| Tag | Document | Edition | Level | Notes |
|---|---|---|---|---|
| A3 | Annex 3, Meteorological Service for International Air Navigation | 20th ed., July 2018, Corr. 1 (30/11/18) | R: App 3, pp. APP 3-7 to 3-10 (wind §4.1.5, visibility §4.2.4, RVR §4.3.6) | via https://old.wmo.int/extranet/pages/prog/www/ISS/Meetings/IPET-CM_Marrakech2019/Documents/Annex%203_20ed_corr_01_en.pdf |
| D4444 | Doc 4444 PANS-ATM | 16th ed. 2016, Amdt 1–7-A plus No. 9 pages | R (grep plus read: Ch 1 definitions, 4.10, 11.4.3.2.3, 12.3.4.14–16, 12.4.3) | via https://www.bazl.admin.ch/dam/it/sd-web/jMIWMg9YgaoW/icao_doc_4444_airtrafficmanagement.pdf |
| A1 | Annex 1, Personnel Licensing | 14th ed. | K | |
| A2 | Annex 2, Rules of the Air | 10th ed. 2005 + amdts | K. The parts that India reproduces (VMC table, minimum heights, interception signals, cruising levels) were read in AIP-ENR1.2, ENR1.7 and ENR1.12. | |
| A6 | Annex 6, Operation of Aircraft, Parts I–III | current | K | |
| A7, A8, A9 | Annexes 7 (nationality marks), 8 (airworthiness), 9 (facilitation) | current | K | |
| A10 | Annex 10, Aeronautical Telecommunications, Vol I (radio navaids), Vol II (comm procedures), Vol IV (SSR) | current | K | |
| A11 | Annex 11, Air Traffic Services | 15th ed. | K | |
| A12 | Annex 12, Search and Rescue | 8th ed. | K | |
| A13 | Annex 13, Accident and Incident Investigation | 12th ed. | K | |
| A14 | Annex 14 Vol I, Aerodromes | | K. Covered by docs/knowledge/airports/ | |
| A15 | Annex 15, AIS | | K | |
| A17, A18, A19 | Annexes 17 (security), 18 (dangerous goods), 19 (safety management) | | K | |
| D7488 | Doc 7488/3, Manual of the ICAO Standard Atmosphere | 3rd ed. 1993 | K. The constants were checked against the sim code. | |
| D8168 | Doc 8168 PANS-OPS Vol I (flight procedures, altimeter setting, cold-temperature correction) | 6th ed. | K | |
| D9432 | Doc 9432, Manual of Radiotelephony | 4th ed. 2007 | K | |
| D7030 | Doc 7030, Regional Supplementary Procedures | | K | |

## FAA cross-check sources

All of these are free at https://www.faa.gov/regulations_policies/handbooks_manuals.

| Tag | Document | Level |
|---|---|---|
| PHAK | Pilot's Handbook of Aeronautical Knowledge, FAA-H-8083-25C (2023) | K |
| AFH | Airplane Flying Handbook, FAA-H-8083-3C (2021) | K |
| IFH | Instrument Flying Handbook, FAA-H-8083-15B (2012) | K |
| AWH | Aviation Weather Handbook, FAA-H-8083-28 (2022) | K |
| AIM | Aeronautical Information Manual (current basic + changes) | K |
| WBH | Aircraft Weight and Balance Handbook, FAA-H-8083-1B | K |
| NAVWEPS | Aerodynamics for Naval Aviators, NAVWEPS 00-80T-80 (1965) | K |
| AC 60-22 | FAA Advisory Circular 60-22, Aeronautical Decision Making | K |
| 14 CFR 91 | US operating rules (91.17 alcohol, 91.211 oxygen). Cross-check only; not Indian law. | K |

## Other references (K, not re-read in this pass)

| Tag | Document |
|---|---|
| WMO-306 | WMO Manual on Codes, Vol I.1 (FM 15 METAR, FM 51 TAF, code table 4678) |
| WMO Cloud Atlas | WMO International Cloud Atlas (cloud genera) |
| D9683 | ICAO Doc 9683, Human Factors Training Manual |
| D8400 | ICAO Doc 8400, PANS-ABC (abbreviations and Q-codes) |
| IMD | India Meteorological Department: monsoon normal onset/withdrawal dates and cyclone classification (https://mausam.imd.gov.in, RSMC New Delhi) |

## Geomagnetic source

| Tag | Source | Level |
|---|---|---|
| WMM | World Magnetic Model 2025 (NOAA NCEI / BGS). Values from the BGS web service https://geomag.bgs.ac.uk/web_service/GMModels/wmm/2025/ for date 2026-12-20, altitude 0 | R (queried; see magnetism_compasses.md) |

## Values derived in this pass

The standard formulas are shown next to each derived value. Examples:
- 1 hPa is about 27 ft near sea level, from the hydrostatic relation with ISA constants.
- Grid convergence of the sim's single TM projection, from γ = atan(tan Δλ · sin φ).

These are marked "derived".

## Measured in the sim

- Probe game/tests/debug_kb_cpl.gd plus .tscn. It is not part of the suite.
- Run with: `~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/debug_kb_cpl.tscn`
- Its output is quoted in FINDINGS.md.
