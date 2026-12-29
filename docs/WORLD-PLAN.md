# Map plan: all of India, then abroad

Status 2026-12-29: phase 0 (research, 105 airports) is done; phase 1 (west coast) is out with 0.5.0, without Gujarat; of phase 2, inland Karnataka is built; research and phases: [research/india](research/india/FORMAT.md). "Measured" means counted or timed on that day; everything marked "estimate" is not.

## Decisions this plan proposes

1. **Detail where people fly, plain land between.** Full detail within about 25 km of each airport, coarse real terrain everywhere else.
2. **Three map frames for India**, not one. The west needs no new frame, so it ships first.
3. **Google Open Buildings fills the gaps in OSM** in India, near airports only.
4. **Abroad starts with one small place, Singapore**, then Zurich and Innsbruck, then New York.

## Where we are (measured)

| | Today | India, scheduled airports | India, all land |
|---|---|---|---|
| Airports with scheduled flights | 13 | 118 | 118 |
| Finest tiles (7.68 km) | 2,929 | about 6,500 | about 55,700 |
| Download | 2.2 GB | 4 to 8 GB (estimate) | 40 GB or more (estimate) |

Full detail over all of India is 19 times today's map, mostly empty farmland. Hence decision 1.

## What breaks if we only add regions

| Problem | Evidence | Fix |
|---|---|---|
| One flat projection centred on 73.4 E | Lengths are 3.0 % too long at Kolkata, 5.8 % at Dibrugarh, 26 % at Zurich, 50 % at Tokyo | One frame per area (step 4) |
| Heights stop at 6,453 m | Already wrong: 2,745 samples of one Karakoram tile are cut flat | New height scale per area (step 1) |
| Packs are split by latitude only (`south_m`) | Delhi would land in the Ladakh pack, Chennai in the Karnataka one | Split by area (step 1) |
| One set of files for the whole world (`airports.json`, `runways.json`, `airport_ops.json`) | Any new region changes shared files, so finished steps run again, and all of it is parsed at the start | One set per area (step 1) |
| Outer terrain is one box | Filling its gaps grows with the square of the search distance; one try took 5 h | A coarse ring per area, as Leh has |
| Magnetic variation is a table of 7 airports | `core/mag_field.gd` | The full WMM model (step 1) |
| OSM has few buildings at many Indian airports | 12 km box: Guwahati 473, Bengaluru 2,311, Hyderabad 3,043; Kochi has 18,775 | Open Buildings (step 2) |

## Steps

### Part A: India

1. **Make areas independent.** Data files, packs and build stamps per area; packs split by area; height scale per area; WMM; an India map instead of the coast map. No new scenery. Existing regions must look and fly the same, checked by the current tests.
2. **Buildings from two sources.** OSM first, Google Open Buildings where OSM has nothing, heights from its 2.5D set. Try it at Bengaluru and Hyderabad.
3. **India West** (68 to 78.6 E, the present frame, worst length error 0.3 %). 66 scheduled airports, 13 of them done. Built in batches, downloaded by state (below):
   - Delhi, Jaipur, Chandigarh, Amritsar
   - Bengaluru, Hyderabad, Coimbatore, Thiruvananthapuram
   - Ahmedabad, Vadodara, Surat, Rajkot, Indore, Bhopal
   - Srinagar, Jammu and the hill airports
4. **Frames.** `Geo`, `tools/common.py`, `mag_field.gd`, the tile index and saved flights take the frame from the area. A flight stays in one frame at first.
5. **India Central** (centred on 82 E): 35 scheduled airports, such as Chennai, Nagpur, Visakhapatnam, Varanasi, Lucknow.
6. **India East** (centred on 92 E): 17 scheduled airports, such as Kolkata, Guwahati, Siliguri, Imphal, Port Blair.
7. **Fly across a frame border.** Change frame in cruise, over coarse terrain. Needed for Mumbai to Kolkata, and later for flights abroad.

**How to add one:** [ADDING-A-STATE.md](ADDING-A-STATE.md) has the steps for each state.

**One state, one pack.** A build batch is not a download. Every state or union territory is in exactly one pack, its own or one with a neighbour, and the pack's name or line of places names it. So Bengaluru joins the Karnataka pack, Nagpur the Maharashtra pack, Chennai and Coimbatore a new Tamil Nadu pack (which then also takes Kanyakumari from Kerala's), and Srinagar and Jammu get a pack of their own beside Ladakh's. A pack that would pass GitHub's 2 GiB per file is sent in parts, not split into two packs.

### Part B: abroad

8. **Remove what assumes India:** the IST clock, Indian phraseology and call signs, AIP readers, building looks, tree species.
9. **Singapore**, as the test of step 8.
10. **Zurich and Innsbruck**, then **New York**, then by demand.

**Buildings are generated, with local context.** Every area gets its own style cards from the research (walls, roofs, colours, house shapes, height limits), and no hand-placed models. **Special buildings come before an area is final:** list what OSM marks there (temples, mosques, churches, forts, palaces, stadiums, towers, stations, lighthouses, ports), and give those that stand out from the air their own generated shape, with heights from OSM or a published source and every estimate marked.

Each area is done when its airports pass the runway, building-look and region tests, one flight per batch is flown, the frame rate is checked on Low and High, and the pack installs in a packaged game.

## What takes the most time

Longest first. Working times are rough estimates for Claude with two agents in parallel; machine times are scaled from measured runs.

| | Step | Working time | Why |
|---|---|---|---|
| 1 | **Airport facts and looks, 105 new airports** (3, 5, 6) | 10 to 20 h | Runways, lights and obstacles from the AIP, plus photo research on local buildings for each one. Only 15 airports have AIP facts today. It grows with every airport |
| 2 | **Terminal models** for about 15 big airports (3, 5, 6) | 8 to 15 h | Each is a hand-written recipe from photos. Can wait: other airports get generic terminals |
| 3 | **Making areas independent** (1) | 4 to 8 h | Touches the pipeline, packs, start screen and tests |
| 4 | **Frames and crossing them** (4, 7) | 4 to 8 h | Every position in the game depends on it, so mistakes are subtle |
| 5 | **Buildings from two sources** (2) | 2 to 4 h | Removing duplicates, and checking how it looks |

Waiting on the computer:

| | Time | Basis |
|---|---|---|
| Satellite images, 6,500 tiles | about 7 h, resumable | Leh took 12 min for about 196 tiles |
| Heights, about 10 GB | 1 to 2 h | at 2 MB/s |
| Each full pipeline pass | 1 to 2 h (estimate) | 13 min for today's map; step 1 makes most passes much shorter |
| Full test suite before each commit | 3.4 min | measured on Apple M4 only |

Your time goes on looking at each batch and on signing releases.

To cut the most time, research only the 20 large airports of India West that are still missing, and give the rest OSM data without research.

## Places abroad with the best OSM data

Counted on 2026-12-25 through Overpass. Airport features are in a box of 8 km, buildings in a box of 12 km. Counts show what is mapped, not what is missing.

| Place | Aircraft stands | Named taxiway pieces | Buildings | With height or floors | With roof shape |
|---|---|---|---|---|---|
| Frankfurt | 444 | 448 | 27,622 | 15 % | 7 % |
| Tokyo Haneda | 389 | 344 | 110,212 | 5 % | 0 % |
| New York JFK | 380 | 124 | 138,109 | **81 %** | 0 % |
| London Heathrow | 376 | 315 | 27,005 | 10 % | 5 % |
| Amsterdam | 313 | 233 | 91,326 | 19 % | 1 % |
| Singapore | 299 | 294 | 9,089 | 29 % | 3 % |
| Dubai | 296 | 201 | 63,968 | 3 % | 0 % |
| Nice | 292 | 67 | 52,682 | 43 % | 1 % |
| Zurich | 266 | 115 | 29,546 | 14 % | 13 % |
| Prague | 228 | 113 | 24,791 | **68 %** | 11 % |
| Innsbruck | 4 | 10 | 24,920 | 25 % | 5 % |
| Kathmandu | 10 | 14 | 243,693 | 6 % | 2 % |
| *Delhi* | 124 | 245 | 37,630 | 3 % | 2 % |
| *Mumbai* | 114 | 64 | 33,900 | 5 % | 1 % |

- **Best airport layout:** Frankfurt. **Best building heights:** New York and Prague.
- **Worldwide:** a 2023 study put urban building coverage at 71 % in Europe and Central Asia and 64 % in North America, against a world average of 24 % per city.

Order, by data against work:

1. **Singapore.** Strong airport data, one small area, and phraseology close to what we have.
2. **Zurich and Innsbruck.** The best roof data, and mountain flying for the Cessna and the Caravan.
3. **New York.** The best heights, and the FAA gives away its ILS and procedure data. It needs American phraseology.
4. **Prague, Amsterdam, Nice, Frankfurt.** All good. Nice is the most scenic.
5. **Kathmandu.** Rich in buildings, poor in airport data, but close to India and a famous approach.

## Settle before publishing

- **Satellite images.** The present source is for non-commercial use, and we found no published limit on bulk downloads. Ask EOX before fetching a country, or use the Copernicus mosaics (their terms and resolution are not checked yet).
- **AIP reuse abroad.** FAA products are public domain. Terms for Singapore and Switzerland are not checked. Without them, airports get a simulated ILS.
- **Borders.** The sim draws none. Keep it so.
- **Pack size.** GitHub allows files under 2 GiB each with no limit on the total, so packs stay below that.

## Sources

- [Building completeness in OSM, Nature Communications 2023](https://link.springer.com/10.1038/s41467-023-39698-6)
- [Google Open Buildings 2.5D](https://sites.research.google/gr/open-buildings/temporal), India included, CC BY 4.0 or ODbL
- [EOX licence](https://cloudless.eox.at/documentation/license), [Copernicus mosaics](https://stac.dataspace.copernicus.eu/v1/collections/sentinel-2-global-mosaics)
- [FAA data FAQ](https://www.faa.gov/air_traffic/flight_info/aeronav/faq), [GitHub release limits](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
- OSM counts: Overpass API, © OpenStreetMap contributors. Airport counts: OurAirports, October 2026.
