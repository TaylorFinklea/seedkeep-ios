# Climate data: redistribution and attribution terms (researched 2026-12-04)

**Resolved in build 57**, by the owner's "full fix" decision of 2026-12-04. The zones come from
PRISM's 2023 data, the coordinates from the Census Gazetteer, and the app shows the credit and
disclaimer; see `Seedkeep/Resources/Climate/SOURCES.md` and
`.docs/ai/plans/2026-12-04-climate-data-57.md`. The fix described at the end of this note was
revised after review: ZIPs missing from PRISM's list take the zone shapefile's zone, not a
neighbour's.

The research behind the open check in `Seedkeep/Resources/Climate/SOURCES.md`.
It was read from the primary sources on 2026-12-04, and two skeptic agents
checked each key claim. This is not legal advice.

## What the app bundles

`zip_climate.csv` has 33,751 rows of ZIP, latitude, longitude and USDA zone.
The server's `scripts/build-zip-dataset.ts` built it by fetching
`https://phzmapi.org/<zip>.json` for every ZIP in the Census 2024 ZCTA
Gazetteer. It kept phzmapi's zone and phzmapi's coordinates, and used the
Census centroid only when phzmapi had no coordinates. The frost dates are a
hand-made table keyed by zone.

## Source by source

| Data | Owner and terms | What it asks |
|---|---|---|
| Zones (via phzmapi.org) | The GIS datasets behind the 2023 map, including PRISM's own ZIP CSV `phzm_us_zipcode_2023.csv`, are owned by Oregon State University (PRISM Climate Group), not USDA. They "may be freely reproduced and redistributed, subject to the following conditions" ([USDA map-creation page](https://planthardiness.ars.usda.gov/pages/map-creation), [PRISM PHZM page](https://prism.oregonstate.edu/phzm/)). Only the map graphic is public domain. | (1) The USDA-ARS and OSU logos go on any map derived from the data. Seedkeep shows no map. (2) The data may not be altered unless a prominent disclaimer says it is not the official USDA Plant Hardiness Zone Map, and the logos are then left off. PRISM's general [terms](https://prism.oregonstate.edu/terms) ask for credit to PRISM Group, Oregon State University, with the URL and the date of data access. USDA's suggested citation: "USDA Plant Hardiness Zone Map, 2023. Agricultural Research Service, U.S. Department of Agriculture. Accessed from https://planthardiness.ars.usda.gov/". |
| phzmapi.org | Run by the Frostline project ([waldoj/frostline](https://github.com/waldoj/frostline), MIT-licensed code). The site says the service is free to use with no attribution required. It says the data comes from PRISM's bulk release and is "not the official USDA Plant Hardiness Zone Map". | Nothing beyond PRISM's terms. The README asks users to download the bulk files rather than fetch every ZIP, which the 2026 server script did not do. |
| Coordinates (via phzmapi.org) | Frostline merges two ZIP CSVs committed in 2015 and names neither source. One has the same column layout as Opendatasoft's "us-zip-code-latitude-and-longitude" dataset. A mirror credits that dataset as CC BY-SA 2.0, which we could not verify. | Unknown. This is the only source whose terms are unclear. |
| Census ZCTA Gazetteer | A U.S. Government work, so it has no copyright ([17 U.S.C. 105](https://www.law.cornell.edu/uscode/text/17/105)). | Census asks for credit as "U.S. Census Bureau" (a courtesy, not a condition) and that nobody implies Census endorsement. |
| NOAA normals | A U.S. Government work. No NOAA data is bundled, only estimates keyed by zone. | Nothing. |

Apple: App Store Connect's Content Rights field requires that you "must have
all the necessary rights to that content or be otherwise permitted to use it".
Guideline 5.2.2 adds that third-party service content must be permitted by
that service's terms, and "Authorization must be provided upon request"
([guidelines](https://developer.apple.com/app-store/review/guidelines/)).

## Where build 56 stands

- **Zones: redistribution is allowed.** The logo condition applies only to
  maps, so it does not apply here. The app does not yet credit Oregon State
  University / PRISM, and it does not show the "not the official USDA map"
  disclaimer. Settings shows only "USDA ARS Plant Hardiness Zone Map (2023)"
  and "U.S. Census Bureau".
- **Coordinates: their origin is unknown.** Exact ZIP coordinates are facts,
  which U.S. copyright protects thinly, so the risk is low but not zero. Using
  the Census centroids instead would remove it.

## The fix, if the owner wants it

1. **In-app credit and disclaimer.** In Settings → Data sources:
   - "2023 USDA Plant Hardiness Zone Map: USDA Agricultural Research Service
     and PRISM Climate Group, Oregon State University."
   - "Not the official USDA Plant Hardiness Zone Map."
   - "U.S. Census Bureau."
   - "Frost dates estimated from the hardiness zone."
2. **A clean rebuild of `zip_climate.csv`.** Take the zones straight from
   PRISM's `phzm_us_zipcode_2023.csv` and the coordinates from the Census 2024
   ZCTA Gazetteer. That drops phzmapi.org and the unknown coordinate source.
   Both are downloads that need the owner's approval, and the rebuild should
   report every ZIP whose zone or coordinates change.

Either change is a new build (57). It needs a changelog entry, the gate, the
audit and an upload, and the device checks then run on 57 instead of 56.
