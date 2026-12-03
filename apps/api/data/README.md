# District data

`districts-tr.geojson.gz` holds the boundaries of the 973 districts (ilçe) of
Türkiye. Load it with `npm run geo:import` (safe to run again).

- **Source:** geoBoundaries `TUR` ADM2 and ADM1, simplified geometry, built
  from OpenStreetMap (boundary year 2021). https://www.geoboundaries.org
- **Licence:** Open Database License (ODbL) 1.0. The app must credit
  "© OpenStreetMap contributors".
- **Processing:** each district was assigned to the province it overlaps
  most (ADM1), coordinates were rounded to 5 decimals, and province-centre
  names such as "Sivas merkez" were normalised to "Merkez".

Each feature has `name`, `provinceCode` (licence plate code) and
`provinceName`.
