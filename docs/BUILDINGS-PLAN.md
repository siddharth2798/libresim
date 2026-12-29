# Buildings plan: less "every building is the same box"

Status: B0 to B5 are built (2026-12-04 to 2026-12-09, results sections below), and regional looks were added on 2026-12-25.
Current behaviour: USAGE "Scenery". Sections 1 and 2 describe the state before the work. Written 2026-12-04 from reading the code and from web searches
(forum and wiki sources, not official documentation; see "How other sims do it"). No screenshots or
benchmarks were taken for this plan. Rules: CLAUDE.md "Performance and efficiency rules" 1-42 apply to every step.

## 1. What existed before (2026-12-04)

Pipeline: `tools/04_osm_extract.py` -> `tools/10_buildings.py` + `tools/building/geom.py` -> `buildings/<tx>_<ty>.bin` (BLD2)
-> `game/world/buildings.gd` (one MeshInstance3D per level-0 tile, one shared `building.gdshader` material, radius 9 km,
hidden above 2,500 m AGL) -> `game/world/building.gdshader` (all look is procedural, no textures).

Already good (do not redo): per-building hash gives wall colour (Indian palette), window shape and rhythm, shopfronts with
signs, balconies, glass curtain-wall towers, weathering and rain streaks, floor slabs, night windows, parapet strip,
stairwell boxes, hexagonal water tanks on big flat roofs, tiled hip roofs on small 4-corner buildings (30 % in the grid,
75 % in the Konkan-Kerala corridor), researched terminal look, landmark terminal models.

## 2. Why they still read as "the same shape" (causes, in order of effect)

1. **Silhouette is always an extruded footprint with a flat top.** Only two roof forms exist: flat and hip, and hip is only
   for 4-corner footprints under 150 m2 and under 7.5 m. No gable, no skillion, no shed, no dome, no pitched-with-overhang.
2. **The OSM `building=*` value is thrown away.** `04_osm_extract.py` keeps only height and the outer ring. A temple, a
   warehouse, a house, an apartment block and a school are all built by the same code.
3. **Height comes from footprint area plus a hash** where OSM has no tag (most of India). So height tracks area, not use or
   neighbourhood, and nothing ever steps back (no podium + tower, no setbacks, no stilted ground floor).
4. **Only the first outer ring of an area is used** (`rings[0]`): multi-polygon buildings lose their parts and every
   courtyard is filled in. `building:part`, `roof:shape`, `building:colour`, `roof:colour`, `building:material` are ignored.
5. **One footprint = one prism.** No L, U or T massing is derived from the footprint shape; no annexes, no chimneys, no
   rooftop clutter beyond one stairwell box and one tank.
6. **Neighbourhood character is missing.** Dense informal housing (chawl or slum) with tin and tarpaulin roofs, uneven
   heights, and rooftop tanks looks like planned apartment blocks. Industrial sheds look like houses.
7. **Roof colour is one 10 m (grid) or 20 m (corridor) Sentinel-2 pixel per building**, so neighbouring roofs share a tone.
   (The shader already varies roof material by hash, which helps; it is a cheap fix, not a cause.)

## 3. How other sims do it (what to borrow, what not)

Sources are forum threads, wiki pages and press articles; none is official engine documentation.

| Sim | Method | Take | Leave |
|---|---|---|---|
| MSFS 2020/2024 | Photogrammetry for ~400 cities (mostly US); elsewhere Blackshark.ai AI reconstructs footprint, storeys and roof from satellite imagery, plus OSM data ([TechCrunch](https://techcrunch.com/2020/08/17/meet-the-startup-that-helped-microsoft-build-the-world-of-flight-simulator), [PC Gamer](https://www.pressreader.com/usa/pc-gamer-us/20201229/284670439721263), [forum](https://forums.flightsimulator.com/t/auto-gen-buildings-a-real-improvement-in-fs2024/692547)). Users complain of same-height blocks, wrong roofs, no churches, mosques, temples, farms or factories ([forum](https://forums.flightsimulator.com/t/with-the-power-of-ai-these-days-as-in-2023-24-rather-than-2020-im-surprised-auto-gen-buildings-in-fs2020-still-look-so-poor-in-many-places/633094)). | The lesson: footprint alone is not enough; storeys and roof must come from data, and culturally specific building types matter. | The AI pipeline (needs a trained model and imagery licence). |
| X-Plane (OSM2XP, scenery tools) | Buildings are **facades** (a parametric wall with floor and window rules, optional roof) plus 3D objects, chosen per building type; autogen works on city blocks ([facade overview](https://developer.x-plane.com/article/facade-overview/), [OSM2XP](https://github.com/32kda/osm2xp)). Roof is a solid colour sampled from a spot on the facade texture, several spots chosen at random. | Type-driven facade and roof choice; a block-level view of density and height. Our shader already does the facade part procedurally. | Facade texture libraries (art assets). |
| FlightGear (osm2city) | Procedural from OSM: building types, `roof:shape`, parts, a registry that matches facade textures to roofs with requires/provides ([osm2city](https://wiki.flightgear.org/OSM2City), [textures](https://wiki.flightgear.org/Osm2city.py_Textures)). Texture choice is mostly random; the project itself lists "more diversified facade textures" as a wish ([proposal](https://wiki.flightgear.org/Hackathon_Proposal:_more_diversified_facade_textures_osm2city)). | The tag-driven approach: read `building`, `roof:shape`, `building:part`, levels, colour and material, and pick geometry and look from them. Same free data we already have. | The texture atlas (one small atlas was its known limit). |

Conclusion: the realistic and art-free route is osm2city's: **use more of the OSM tags, derive massing and roof forms
procedurally, and classify neighbourhoods from land-use data**. Our shader already does what X-Plane facades do.

## 4. Rules every step obeys

- **No art assets.** Geometry is generated in `tools/` from footprints, tags and land-use data; look stays in the shader.
- **Pipeline, not runtime** (rules 1, 9). Everything is built offline in `10_buildings.py`; runtime cost is mesh size only.
- **Vertex and memory budget** (rules 20, 21, 22). Corridor meshes are about 0.3 GB for 1.8 M buildings with a ~600 MB budget.
  Add detail only for buildings that can show it (large or tall or near a landmark), never one extra vertex per house.
  Measure vertices per tile before and after in `10_buildings.py` output and keep the total under budget.
- **Far-to-near detail split** (rules 2, 15). Fine detail (ridges, AC units, chimneys, cornices) goes in a second surface or
  mesh per tile that is hidden past about 1.5 km; the base mesh stays as it is.
- **Format compatibility.** Keep BLD2 readable; any new vertex data goes through a new magic (BLD3) with the game still
  reading BLD1 and BLD2, or through spare bits in CUSTOM0/CUSTOM1 (`building/geom.py` header lists the layout).
- **Every graphics form** (rules 24-26). Shader changes work on Low (Mobile), High (Forward+) and the Compatibility fallback;
  no `dFdxFine`, no vendor checks; uniforms only on change.
- **Files under 300 lines.** `10_buildings.py` is 288 and `building/geom.py` 181: new code goes in new modules
  (e.g. `building/roofs.py`, `building/massing.py`, `building/classes.py`), not into those files.
- **Collisions stay correct.** `.col` footprints and heights must match the new silhouettes (roof rise included), as hip
  roofs already do (`rise`).
- **Tests fail on old behaviour** (rule 32): structure tests on the generated bin (roof types present, height distribution
  by class, vertex budget) plus `tests/test_trees_buildings.gd` additions; muted frame captures for the look.
- **Docs** (rule 39): `docs/USAGE.md` and `docs/site/index.html` with every step; pipeline inputs registered in `run.sh`
  (`OUT`, `IN`, `DEP`, per `docs/RUN-SH.md`).

## 5. The plan (each step ships alone)

### B0. Measure and keep more of the data (2 days, no risk)
- `04_osm_extract.py`: also write, per building, the `building=*` value (small enum), `building:levels` and `height`
  separately (so we know which heights are real), `roof:shape`, `roof:levels`, `building:colour`, `roof:colour`,
  `building:material`, `amenity` (place_of_worship, school, hospital), `religion`, `building:part` flag, and keep **all
  outer rings and inner rings** of an area (courtyards). New footprint file version; the old reader stays.
- Report (counts only, no data read into chat): how many buildings carry each tag in Mumbai-Pune and in the corridor; the
  share with a real height; the share with `roof:shape`. This decides how far B1-B3 can lean on OSM versus on guessing.
- Baseline: `10_buildings.py` vertices per tile, mesh MB, `tools/bench.sh` on a dense Mumbai approach, muted captures at four
  fixed spots (dense Mumbai, Pune outskirts, Kochi, a Konkan village) for before and after. Label "measured on Apple M4 only".

### B1. Classify every building (1 week, low risk)
- New `tools/building/classes.py` returns a class per building from: `building=*` tag; `amenity`/`religion`; footprint area,
  aspect ratio and corner count; **land-use context** (OSM `landuse` residential, industrial, commercial, retail; WorldCover
  built-up class already in `terrain/wc`; distance to an airport apron). Classes (initial): house, low-rise informal (chawl
  or slum cluster), apartment block, high-rise tower, commercial or shop row, industrial shed, warehouse, institution
  (school, hospital), place of worship, farm or outbuilding, garage or small shed.
- Class is stored in spare bits of the style byte (6 bits of `pid` already hash colour; extend to class + hash) and drives
  height, roof form (B2), massing (B3) and shader look (B4). Class tables live in one data file (JSON) so they are tunable
  without code changes.
- Heights by class replace the area-only guess: informal housing 1-3 floors with a wide spread; apartment blocks 4-14;
  towers from the OSM tag, else only where land use and footprint justify it; sheds 5-9 m; small houses 1-2 floors.
  Heights in a **neighbourhood vary smoothly with a low-frequency noise field** (blocks of similar height, a few outliers),
  which breaks "every roof at the same level" without randomness that looks like static.
- Test: class and height distributions per region are stable and deterministic; a building keeps its class when re-run.

### B2. Real roof forms (1.5 weeks, medium risk, biggest visible win)
- New `tools/building/roofs.py`: gable, skillion (shed), hip (extended beyond 4 corners using the minimum-area bounding
  rectangle and straight-skeleton-free "ridge along the long axis"), half-hip, pyramid, mansard-lite, dome (place of
  worship by `religion` and `roof:shape=dome`), saw-tooth for large industrial, barrel for warehouses; overhang (eave) of
  0.3-0.6 m on pitched roofs. Pick: tag first (`roof:shape`), else class rules, else weighted hash per region (Konkan and
  Kerala favour pitched tiled roofs; Mumbai flat RCC with tanks).
- Ridge direction follows the longer axis of the oriented bounding rectangle; non-rectangular footprints use the largest
  inscribed rectangle for the ridge and flat-top the rest, so there are no broken meshes. Anything that fails a validity
  check falls back to today's flat roof (never an error).
- Shader: roof material per roof form (the tile-course code exists; add corrugated metal and asbestos sheet for sheds
  and informal housing, ridge-line cap, shade each slope by its normal).
- Collision: `.col` top height includes the rise. Test: every roof form generates a closed, outward-facing, non-degenerate
  mesh on fuzzed footprints; the fallback triggers for bad input.

### B3. Massing and clutter (1.5 weeks, medium risk)
- **Setbacks and podium + tower** for towers and big apartment blocks: a podium of 2-4 floors over the footprint, tower on
  an inset ring (reuse `inset_ring`), optionally a top step and crown. **Stilted ground floor (pilotis)** for some
  Mumbai-style blocks (ground floor columns only; shader draws the dark open storey).
- **Footprint-driven wings:** for L, U, T and courtyard shapes (now possible once inner rings are kept), vary the height
  per wing by a small step so one block reads as several volumes.
- **Parts:** honour `building:part` with their own heights and roof shapes (landmarks, stepped hotels).
- **Rooftop clutter**, in the near-detail surface only: AC units on balconies and roofs, chimneys on industrial,
  solar water heaters, antenna masts, water tanks (cylindrical black tanks are a Mumbai signature; hex tanks exist),
  and bigger stair and lift boxes. Counts scale by class and area; none for small houses.
- **Petrol pump canopies, cooling towers, storage tanks, chimneys:** from `man_made`, `power` and `amenity=fuel` tags,
  only where tagged.
- Test: heights never exceed the tagged value; podium + tower stays inside the footprint; vertex totals within budget.

### B4. Neighbourhood look in the shader (1 week, low-medium risk)
- Class and region drive the palette: informal housing in repainted blues, greens and unpainted brick with tarpaulin and
  sheet roofs; industrial in grey and blue sheet; Kerala in tiled red and cream; Mumbai towers glass or painted concrete.
- Per-building roof tone: mix the Sentinel pixel with the hash palette and **dither across the roof edge using the pixel
  neighbourhood** so adjacent roofs do not share exactly one colour; honour `building:colour` and `roof:colour`.
- Places of worship: white, saffron or green by tag; domes and spires light up at night.
- Contact and ambient occlusion between close buildings (a fake darkening of the lower wall by the footprint-to-neighbour
  distance, baked into a vertex attribute offline) so dense areas read as clusters, not isolated boxes.
- All in `building.gdshader` (244 lines now): move the palettes into a new `building_palette.gdshaderinc` first.

### B5. Landmarks and variety limits (open-ended, optional)
- Researched landmark models exist for terminals (`terminal/ref.py`). The same data-file approach can hold a short list of
  famous towers, temples and stadiums (footprint match plus massing recipe), built procedurally, never modelled by hand.
- A per-region "style card" file (palette, roof weights, height curves) so adding a region means editing data, in line with
  regions-as-data work.

### B0 / B1 results (2026-12-04, measured on Apple M4 only)

- **Footprints** (`04_osm_extract.py` + `building/tags.py`, BFP2): 2,383,588 buildings and parts in 1,718 tiles
  (191 MB), 66.9 k land-use polygons (15 MB). The old footprint layout is still read.
- **Tag coverage** (counts only): Mumbai-Pune 579,312 buildings + 883 parts: type other than `yes` 10.5 %, real height
  (`height` or `building:levels`) 4.8 %, `roof:shape` 0.30 %, `roof:colour` 2.7 %, `building:colour` 0.03 %, material
  0.45 %, amenity 0.45 %, religion 0.15 %, inner rings 0.70 %, several outer rings 0.03 %. Corridor 1,802,202 + 1,191
  parts: type 12.3 %, real height 0.99 %, `roof:shape` 0.11 %, colours about 0.05 %, amenity 1.37 %, religion 0.45 %,
  inner rings 0.04 %. `residential=slum` land use is almost absent (5 polygons). So B1-B3 lean on footprint and
  land-use rules; `roof:shape` can only steer B2 for a few landmarks.
- **Classes** (`10_buildings.py` report): grid house 51.4 %, informal 5.4 %, apartment 34.7 %, tower 0.6 %, commercial
  1.2 %, industrial 3.3 %, warehouse 0.5 %, institution 1.3 %, worship 0.2 %, farm 0.2 %, shed 1.0 %, airport 0.1 %;
  corridor house 82.6 %, apartment 11.8 %, institution 1.8 %, shed 1.3 %, commercial 0.9 %, worship 0.6 %, the rest
  under 0.5 % each. Corridor tiles without WorldCover data read built-up 0.5 (neutral).
- **Budget**: vertices 33.66 M (BLD2) -> 33.13 M (BLD3, -1.6 %; grid 10.75 M -> 10.72 M, corridor 22.91 M -> 22.41 M;
  densest tile 595 k -> 593 k); mesh files 364 -> 357 MB, collision 79 -> 79 MB. Lower houses take fewer hip-roof
  misses and parapets; every multipolygon outer ring is now built (a few more buildings).
- **Captures**: `tests/showcase_building_scenes.gd` (`bld_mumbai_dense`, `bld_pune_outskirts`, `bld_kochi`,
  `bld_konkan_village`, two views each) at Low (Mobile), High (Forward+) and Low (Compatibility), before and after.
  Small houses drop to 1-2 floors, apartment blocks cluster at similar heights, a few towers rise in dense blocks.
  Found while checking: on the Compatibility renderer buildings draw nearly black (before and after; not from B1;
  fixed with B2).
- **Bench** (`SCENES=bld_mumbai_dense PRESETS="low high" RENDERERS="mobile forward_plus" tools/bench.sh`, windows in the
  foreground, Metal): baseline draws / objects 248 and 244 (Low Mobile, two views), 344 and 352 (High Mobile), 362 and
  358 (Low Forward+), 483 and 513 (High Forward+). Frame times were noisy (another session benchmarked the GPU at the same
  time; 60-193 fps). The "after" round is still to run: windowed launches were paused at the user's request. B1 adds no
  object, material or draw call (same meshes per tile, -1.6 % vertices), so draws should not change.

### B2 results (2026-12-05, measured on Apple M4 only)

- `tools/building/roofs.py` (choice) and `tools/building/roof_mesh.py` (meshes); `world/building_roof.gdshaderinc` (materials).
  Pitched forms are built only on convex, near-rectangular 4-corner footprints (edges 2-60 m, corners 60-120 deg); the
  plan's inscribed-rectangle ridge for other footprints is not done (they keep the flat roof). Half-hip is a hip with
  short hip ends; mansard and gambrel tags map to hip; dome on any footprint with room for it.
- Material sits in the band byte of roof vertices (kind x 40); no format change (still BLD3), no game reader change.
- Budget: vertices 33.13 M -> 37.18 M (+12 %; grid 10.72 M -> 11.04 M, corridor 22.41 M -> 26.14 M; densest tile
  593 k -> 613 k), mesh files 357 -> 405 MB, collision 79 MB. Two-sided slopes add indices, not vertices.
- Captures (muted) at Low (Mobile) and High (Forward+): tiled hip and gable roofs with eaves on Pune and Kochi houses,
  flat roofs kept on blocks and towers; no holes. Bench on `bld_mumbai_dense`: draws unchanged (244-513), 4-6 ms
  average frames (quiet machine; the B0 baseline run was noisy).
- Compatibility renderer fixed (it drew buildings black, then red, before B0 too): normal faced to the viewer, customs
  uploaded as RGBA floats on that renderer only (+24 bytes per vertex there). Verified in captures at Pune and Kochi.
- The eave underside is lit like the top (the derived normal cannot tell the sides apart).

### B3a results (2026-12-05, measured on Apple M4 only)

- Done: podium + tower setbacks and a top step (`building/massing.py`), courtyards from inner rings, `building:part`
  volumes replacing a parent they cover (`building/footprints.py`), per-volume `.col` records, near rooftop clutter in
  `.det` files streamed per 960 m cell (`building/clutter.py`, `world/building_detail.gd`; ranges per section 6).
- Budget: base mesh 37.18 M -> 37.28 M vertices (406 MB), collision 80 MB, clutter 13.35 M vertices in 123 MB
  (grid 6.74 M / 63 MB, corridor 6.61 M / 61 MB; at most 404 k vertices in a tile). Meshes 529 MB in all, under the
  ~600 MB budget; clutter is in memory only within its range.
- Left for B3b and later: tagged structures (`man_made` chimneys, storage tanks, cooling and water towers, fuel
  canopies; needs a 04 change), different heights per wing of L / U / T footprints, stilted ground floors (pilotis).

### B3b results (2026-12-05, measured on Apple M4 only)

- Done: tagged structures (`building/structure_tags.py` STR1 from 04, `building/structure_mesh.py` in the base mesh, shader band 246):
  2,193 storage tanks, 1,000 roof-only canopies (fuel forecourts), 575 water towers, 111 chimneys, 67 silos; no
  cooling tower is tagged in the region. Heights are tagged on under 2 %, so sizes come from the outline or a default
  per kind. Each has a `.col` volume.
- Budget: base mesh 37.28 M -> 37.49 M vertices (+0.6 %, 406 -> 407 MB), collision 80 MB, clutter unchanged
  (123 MB); draw calls unchanged (structures share the building mesh and material).
- Left: per-wing heights of L / U / T footprints, stilted ground floors (pilotis).

### B4a results (2026-12-05, measured on Apple M4 only)

- Done: palettes in `world/building_palette.gdshaderinc`, chosen by class and look region: informal housing in
  repainted blue, green, pink, bare brick and cement under blue tarpaulin and sheet roofs; industry and warehouses in
  grey and blue sheet; Konkan villages in laterite, whitewash and ochre; Kerala in cream, white and pastels; places of
  worship by religion (Hindu saffron or white, Muslim white or green, Sikh white or gold, Christian white or cream),
  their domes and spires floodlit at night. BLD4 = BLD3 + look region (0 city, 1 Konkan, 2 Kerala north of 12.79 N)
  in bits 4-5 of the wall height (the shader reads the height in 64 cm steps, at most 32 cm off); the religion rides
  in a place of worship's pid; a tagged `roof:colour` on a flat roof is roof type 3, drawn as is. Roof colour is the
  mean imagery pixel at the centroid and four corners pulled in, so neighbouring roofs differ.
- Budget: no vertices or draw calls added; shader cost a few branches per fragment.
- Left for B4b: contact / ambient occlusion between close buildings (needs a free vertex channel), `building:colour`
  on walls (0.03-0.06 % tagged), per-fragment dither of the roof edge.

### B3 left-over and B4b results (2026-12-05, measured on Apple M4 only)

- Per-wing heights (`building/wings.py`): concave flat-roofed apartment, commercial and institution blocks (L, U, T;
  250 m2+, 9 m+) are cut at their reflex corners into 2-4 near-rectangular wings; the smaller wings lose one or two
  floors, the largest keeps the height and carries the rooftop clutter. One `.col` volume per wing.
- Stilted ground floors: about 30 % of the city's 11-45 m apartment blocks (not glass towers) draw an open dark
  storey with columns every ~4.2 m and the first-floor slab edge (shader only, no shops on them; collision unchanged).
- Ambient occlusion: each footprint gets a crowding level 0-3 from the gap to its nearest neighbour in the tile
  (<= 1.5, 3, 6 m; `building_context.crowding`), stored in bits 4-5 of the pid (the hash keeps 4 bits, worship 1 bit
  plus the religion); the shader darkens the lower walls by up to 45 % over 3-9 m, fading out by 2.5 km.
- `building:colour`: walls get their own rings with roof type 3 in that colour; a tagged `roof:colour` also moves the
  walls to their own rings, so a tagged roof never colours walls and the reverse.
- Budget: 37.49 M -> 37.64 M vertices (+0.4 %, 408 MB), no draw calls added.
- Not done: real pilotis geometry (open ground floor you can see through), occlusion across tile edges.

### B5 results (2026-12-09, measured on Apple M4 only)

- **Region style cards** (`tools/ref/building_styles.json`, `tools/building/styles.py`): per region the shader palette,
  pitched-house share and forms, house tile share, informal slab share, tower share and height factors per class (all
  were hard-coded in `building/roofs.py`, `building_classes.json` rules and the region files' `roof_pitch_prob`, which
  is gone). A tile takes the first card whose `where` matches its data region and the latitude of its centre (Kerala:
  the corridor south of 12.79 N). The cards reproduce B4 exactly: class shares unchanged, vertex count within 2,500.
  A new region is a new card that reuses a palette; a new palette is still shader work.
- **Researched landmarks** (`tools/ref/landmarks_reference.json`, `tools/building/landmarks.py`,
  `tools/building/landmark_mesh.py`): 19 entries from web research (Wikipedia, CTBUH, official and heritage sites, press;
  sources and confidence per entry, published values apart from the estimates in each entry's `model` block, with
  their basis). The footprint holding a landmark's point is built from its recipe: walls in the researched colours to
  the main roof, then domes (drum, dome, finial), minarets, square spires with pyramid tops, shikharas, gopurams, or a
  stadium bowl (outer wall, raked stands, pitch wall, partial or full roof ring). Pieces are plain painted
  (`BAND_STRUCT`), clamped to the footprint and to the published height; one `.col` volume per piece.
- Built 16 of 19: Taj Mahal Palace, Haji Ali, Siddhivinayak, Rajabai Tower, Global Vipassana Pagoda, Wankhede,
  Antilia, World One, Palais Royale, Mount Mary, Gateway of India, Afghan Church, MCA Stadium (Pune), Bom Jesus,
  Se Cathedral, JN Stadium (Kochi). Not built: CSMT (OSM draws it as one 39,600 m2 outline with its train sheds; the
  entry's `max_area_m2` keeps the recipe off it), BMC Headquarters (its point is in no OSM building outline) and
  DY Patil Stadium (OSM maps it as a point). Left out for lack of any published dimension: Shaniwar Wada, Dagdusheth temple,
  Aga Khan Palace, St. Francis Church.
- Kochi (follow-up, 2026-12-09): Santa Cruz Basilica, St. Francis Church, Mattancherry Palace, Paradesi Synagogue
  with its 1760 clock tower (13.7 m), St. Mary's Basilica (front towers 20.7 m) and the domed St. George's at
  Edappally (43 m); 22 of 25 built in all. Only four Kochi heights are published; the rest are estimates from photos
  against the OSM outlines, and which end of each church is the front is a guess. Left out: Vallarpadam (no
  dimensions), Ernakulam Shiva Temple (Kerala gopurams are low gabled gates, not the stepped recipe), Lulu Mall (OSM
  already tags its 20 m).
- Least certain: the Taj dome's 73.2 m (press figure, no survey), Haji Ali's 25.9 m (minaret or whole?), CSMT and
  Siddhivinayak heights (estimated), stadium stand heights and depths (estimated); which end of Mount Mary and the
  Afghan Church carries the towers is a guess.
- Budget: 37.642 M -> 37.645 M vertices (408 MB), no draw calls added.
- Not looked at: no captures were taken (landmark camera spots `bld_lm_*` in `tests/showcase_building_scenes.gd`,
  with world-ENU cameras, are ready for them).

### Regional looks (2026-12-25)

Thirteen looks instead of three (the last two, for inland Karnataka, came on 2026-12-26), from photos and articles about the towns round each airport; colours and shares are
estimates, not surveys.

| Look | Where | What it changes |
|---|---|---|
| mumbai | Mumbai-Pune region west of 73.34 E | blue tarpaulin and sheet roofs on low housing, weathered flats, towers |
| pune | the rest of that region | cream and brick flats with flat concrete roofs, few pitched roofs |
| ladakh | Leh region | flat mud roofs with a dark roof-edge line, small windows, upper rooms |
| kutch | Gujarat region north of 22.80 N and west of 71.0 E (Bhuj, Kandla) | low cream, white, sandstone and ochre houses, many tiled, nothing untagged above 11 m (state rules) |
| diu | the tiles of Diu island | white, yellow, red and green old-town walls with a pale roof edge (few photos, low confidence) |
| kathiawar | Gujarat region south of 22.80 N and west of 72.45 E (Saurashtra: Rajkot, Jamnagar, Porbandar, Keshod, Dwarka) | white, cream and buff limestone, flat terraces with a pale roof-edge line, clay-tile gables, verandahs |
| mumbai (card `mumbai_north`) | Gujarat region south of 19.53 N (Virar) | as mumbai |
| gujarat (card `daman_coast`) | 19.53 to 20.90 N on the mainland (Palghar, Dahanu, Daman, Valsad) | the gujarat colours with more tile and sheet pitched roofs, verandahs, no towers (about 10 photos) |
| gujarat | the rest of the Gujarat region | white, cream and weathered grey flat-roofed houses and flats with maroon and pink among them, whitewashed terraces, some upper rooms, towers (from photos of Surat and Vadodara, docs/research/india/airports) |
| slabstone | Karnataka inland region north of 16.60 N (Kalaburagi; Vijayapura is an estimate) | grey stone-slab and pale painted walls, small windows, flat stone and concrete roofs, few pitched ones |
| deccan (card `deccan_south`) | the same region, 14.50 to 16.60 N (Hubballi, Hampi, Badami) | the deccan colours, with more hipped tile roofs, some verandahs and upper rooms |
| metrosouth (card `mysuru`) | the same region south of 12.60 N | the metrosouth colours with more clay tile and no towers |
| metrosouth | the rest of it (Bengaluru) | cream, white, pink, ochre and blue-grey houses with flat terraces and upper rooms, flats on stilts, towers. No published height limit was found, so none is set |
| kerala (card `lakshadweep`) | the same regions west of 74 E (Agatti) | the kerala colours with fewer pitched roofs, mostly tile, and one or two storeys nearly everywhere (`height_scale`, an estimate from Street View and 11 photos; no published limit was found) |
| kerala | corridor south of 12.79 N, and the Kerala South region (Thiruvananthapuram) | white and pastel walls, dark tile, red, blue and green sheet roofs, verandahs |
| deccan | corridor inland of the Ghats | dark basalt and earth walls, flat and shallow roofs |
| goa | 14.90 to 15.78 N, coast side | white, ochre, red and blue walls, red tile, verandahs |
| konkan | the rest of the coast | laterite and whitewash, red tile, verandahs |

- **Choice.** `tools/building/styles.py` takes the first card in `tools/ref/building_styles.json` whose `where` matches
  the centre of the 7,680 m tile: region, latitude, longitude, or `inland_of` a line (`lines.ghats`, the crest of the
  Ghats as lon / lat points). A border therefore follows tile edges. `mumbai` also covers rural Raigad and Alibag, which
  really look like the Konkan.
- **Colours** are data: `game/world/building_looks.json`, same order as the cards' `palettes`. Each look is one shared
  material (`world/building_looks.gd`), and a tile has one look, so there are no extra draw calls. Places of worship
  and industry keep one national palette in the shader.
- **Very dense tiles** (more than 1.2 million triangles; so far only central Bengaluru) are BLD5: up to 4 x 4 BLD4 blocks, each a mesh with its own draw distance (`tools/building/tile_file.py`).
- **Tile format.** The `.bin` stays BLD4 and ends with `LOOK` + one byte. An older game ignores it and reads the old
  colour set in bits 4-5 (`legacy_regions`); this game shows older tiles in the Mumbai, Konkan or Kerala colours.
- **House shapes.** `tools/building/shapes.py` gives some houses a verandah (Goa, Konkan, Kerala) or a set-back upper room
  (Ladakh), as an `SHP1` block after the clutter in the `.det` file. `world/building_shapes.gd` draws them as one MultiMesh
  per 960 m cell and shape, in the clutter's range (off on Low), in the house's own colours, without shadow or collision.
- **A new region** is a new card, plus a new entry in both files if it needs its own colours. No shader work.
- Tests: `tools/test_building_styles.py` (the look at each airport), `tools/test_building_shapes.py`,
  `game/tests/test_building_look.gd`, `game/tests/test_building_detail.gd`.

## 6. Per-preset behaviour

| Preset | Base mesh | Near detail surface | Notes |
|---|---|---|---|
| Low | classes, roof forms (cheap), setbacks off | off | same vertex count as today plus roof rise |
| Medium | classes, roof forms, setbacks | within 1 km | clutter limited to tanks and AC |
| High | all | within 1.5 km | full clutter |
| Ultra / Max | all | within 2.5 km | contact darkening baked in |
| Compatibility | as Low | off | no extra shader features |

Radius, shadows and visibility follow the existing `SceneryQuality` and `VisRanges`; no new quality system.

## 7. Risks

- **Mesh budget.** Roof forms and setbacks add vertices on 1.8 M buildings. Mitigation: classes decide; houses get cheap
  roofs; clutter is near-only; a hard per-tile budget with measured reporting in `10_buildings.py`.
- **Wrong guesses read as wrong, not as plain.** A temple tagged as a warehouse looks odd. Mitigation: tags first,
  heuristics only where unambiguous; unclassified buildings keep today's look.
- **Polygon edge cases** (thin, concave, self-touching footprints). Mitigation: validity checks and the flat-roof fallback;
  fuzz tests.
- **Collision mismatch** with new silhouettes. Mitigation: `.col` generated from the same height numbers; test compares them.
- **OSM tag coverage may be thin in India.** B0 measures it first; if tags are sparse, B1 heuristics carry more weight.
- **Re-run cost.** Step 10 is the slowest (about 20 min); step 04 re-runs when its code changes. Keep the stage split so a
  look-only change (shader) triggers no rebuild.

## 8. Non-goals

- Photogrammetry or AI reconstruction (data and licence, outside the rules).
- Hand-made building models or texture libraries (no art team).
- Interiors.

## 9. Effort and order

| Step | Effort | Risk | Needs |
|---|---|---|---|
| B0 data, baseline | 2 days | none | none |
| B1 classes and heights | 1 week | low | B0 |
| B2 roof forms | 1.5 weeks | medium | B1 |
| B3 massing and clutter | 1.5 weeks | medium | B1, B2 |
| B4 neighbourhood look | 1 week | low-medium | B1 |
| B5 landmarks and region style cards | open | low | B1 |

Recommended start: **B0 then B1**, then B2. B2 changes the skyline most; B1 first because every later step reads the class.

## 10. Docs to update when steps ship

`docs/USAGE.md` (pipeline step 04 and 10 notes, class table, new tests), `docs/site/index.html` handbook (what players see),
`docs/RUN-SH.md` (step 04 and 10 outputs), `docs/PERFORMANCE-RULES.md` (building budget numbers), `docs/GRAPHICS-PLAN.md` (pointer to this file).
