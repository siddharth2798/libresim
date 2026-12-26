# Sources for docs/knowledge/airports/

Every number in this folder names one of these sources (document, edition, section or table). Where two sources
disagree the topic file gives both. "Not found" in a topic file means none of these (nor a web search) gave a value.
Retrieved December 2026. Mirrors are named where the publisher's own copy is paywalled.

## ICAO (primary)

| Short name | Document | Where read |
|---|---|---|
| A14 | ICAO Annex 14, Aerodromes, Volume I, Aerodrome Design and Operations, 9th edition (July 2022), consolidated with Amendment 18 (applicable 21 Nov 2030 for the new obstacle surfaces; the old Chapter 4 surfaces stay applicable until then) | Swiss FOCA (BAZL) mirror https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf |
| Doc 9157-1 | Aerodrome Design Manual Part 1, Runways | https://www.bazl.admin.ch/dam/en/sd-web/6fUporPnIYiN/icao_doc_9157_aerodromedesignmanual-part1.pdf |
| Doc 9157-2 | Aerodrome Design Manual Part 2, Taxiways, Aprons and Holding Bays | https://www.bazl.admin.ch/dam/en/sd-web/h7SYVJZ5kRTq/9157_p2_cons_en.pdf |
| Doc 9157-4 | Aerodrome Design Manual Part 4, Visual Aids | https://www.bazl.admin.ch/dam/en/sd-web/xXpEcvJZxI1S/icao_doc_9157_aerodromedesignmanual-part4.pdf |
| Doc 9157-6 | Aerodrome Design Manual Part 6, Frangibility | https://www.bazl.admin.ch/dam/en/sd-web/zkIk22uaKQd2/icao_doc_9157_aerodromedesignmanual-part6.pdf |
| Doc 9137-3 | Airport Services Manual Part 3, Wildlife Control and Reduction | https://www.bazl.admin.ch/dam/en/sd-web/XSnUVm20PMvg/icao_doc_9137_airportsevicesmanual-part3.pdf |
| Doc 9137-6 | Airport Services Manual Part 6, Control of Obstacles | https://www.bazl.admin.ch/dam/en/sd-web/Y4yWyrbQmZzX/icao_doc_9137_airportsevicesmanual-part6_en.pdf |

Not retrieved: ICAO Annex 10 Volume I (ILS critical and sensitive areas, DME/VOR siting), PANS-OPS Doc 8168
(procedure surfaces), Doc 9157 Part 5 (electrical systems). Values that would come from them are marked "not found".

## India (primary unless marked)

| Short name | Document | Where read |
|---|---|---|
| eAIP | AAI eAIP India, AIRAC 29-10-2026, Part 3 AD 2 pages `IN-AD 2.1<ICAO>-en-GB.html` (AD 2.2, 2.9, 2.10, 2.12, 2.13, 2.14, 2.15) for VABB VAJJ VAKP VANM VAPO VOBM VOCI VOCL VOGA VOGO VOKN VOML VOSR VILH VOSH | https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (cached by tools/aai_eaip.py in data/raw/aai/29-10-2026/; VILH and VOSH fetched separately for this audit) |
| HR 2015 | Ministry of Civil Aviation (Height Restrictions for Safeguarding of Aircraft Operations) Rules, 2015, GSR 751(E) | https://civilaviation.gov.in/sites/default/files/migration/moca_000947.pdf |
| HR 2023 | Second Amendment Rules, 2023 | https://civilaviation.gov.in/sites/default/files/2023-12/Ministry%20of%20Civil%20Aviation%20%28Height%20Restrictions%20for%20Safeguarding%20of%20Aircraft%20Operations%29%20Second%20Amendment%20Rules%2C%202023.pdf |
| HR 2024 | Amendment Rules, 2024 | https://www.civilaviation.gov.in/sites/default/files/2025-11/ministry-of-civil-aviation-height-restrictions-for-safeguarding-of-aircraft-operations-amendment-rules-2024.pdf |
| CAR draft | DGCA draft amendment, CAR Section 4 Series B Part I (Aerodrome Design and Operations), 6 Oct 2025 (secondary host) | https://avantiscdnprodstorage.blob.core.windows.net/legalupdatedocs/47640/DGCA-issued-a-Draft-amendment-in-CAR-Section-4-Series-B-Part-I-Aerodrome-Design---Operations-October062025.pdf |
| Bombay HC 2022 | Bombay High Court order, 29 Jul 2022, obstacles around CSMIA (PIL on obstructions) | https://www.livelaw.in/pdf_upload/bombay-hc-mumbai-airport-428883.pdf |
| Case law (secondary) | Indian Kanoon and SCC Online summaries of obstruction-removal rulings | https://indiankanoon.org/doc/91030059/ ; https://www.scconline.com/blog/?p=380081 ; https://www.scconline.com/blog/post/2025/06/19/aircraft-building-obstruction-removal-aviation-safety-rules/ |
| ASR2023, AR1937, CAR-II, CAR-V, CCZM, CAG2019, MOCA2011, AAIB reports and more | Aircraft (Security) Rules 2023 (perimeter wall), Aircraft Rules 1937, DGCA helipad requirements, AAI zoning map guidelines, CAG on airport security, accident reports | listed with links in india_all_aerodromes.md, "Sources used" |
| eAIP, all aerodromes | AIP GEN 1.7 (no differences from Annex 14), AD 1.1 to 1.5 and the 133 AD 2 pages, AIRAC 29-10-2026; extract `tools/ref/aerodromes_india.json` by `tools/aip_india.py` | same eAIP archive |

Not retrieved: the full text of DGCA CAR Section 4 Series B Part I (in force) — the topic files use Annex 14, which
the CAR adopts, and say so; Ministry of Defence building restrictions around military aerodromes (Leh, INS Garuda,
Goa Dabolim is a naval air station): not found; AAI NOCAS colour-coded zoning maps (permissible heights per grid
square): not read.

## Other (secondary, used only where named)

| Short name | Document | Where read |
|---|---|---|
| FAA AIM | FAA Aeronautical Information Manual, Chapter 2 Section 1 (airport lighting) | https://www.faa.gov/air_traffic/publications/atpubs/aim_html/chap2_section_1.html |
| SKYbrary 3090 | ICAO Annex 14 visual aids summary hosted by SKYbrary | https://skybrary.aero/sites/default/files/bookshelf/3090.pdf |
| Wikipedia | Aerodrome beacon (only for the FAA civil/military beacon colour convention) | https://en.wikipedia.org/wiki/Aerodrome_beacon |
| Wall pictures | Google Street View and other pictures of 17 airports' boundary walls (dated, except Mopa's), looked at on 2026-12-26 (facts only, nothing stored) | each address and date in tools/ref/airport_wall_looks.json |

## The sim's own data (what the audit compared against the sources)

data/processed/runways.json, ils.json, airports.json, airport_ops.json, buildings/*.col, terrain/; game/world/*.gd;
tools/09_runways.py, 14_ils.py, 17_airport_fixups.py, 05_airports_navaids.py. Scripts that measured them are listed
in FINDINGS.md ("How this was measured").
