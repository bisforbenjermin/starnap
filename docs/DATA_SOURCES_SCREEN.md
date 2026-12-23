# "Data sources" screen

Reached from Settings. It must work offline and list only the data in the installed build.

- **One row per source**: name, what Starnap uses it for, the attribution text, the license name and
  a link to the terms. Text comes from the bundled manifests and `NOTICE`, not from string literals.
- **Star catalogue row**: also the dataset version, star count and the first 12 characters of the
  bundle's SHA-256. If the bundle is missing or damaged, show "Star catalogue unavailable".
- **Changes**: show the manifest's `changes` text. Creative Commons licenses ask for it.
- **Non-commercial data**: if the bundle's non-commercial flag is set, show "This data may not be used
  commercially" in the row.
- **Synthetic data**: a release build must refuse to load a bundle with the synthetic flag.
- **Weather**: show the Apple Weather mark and Apple's legal link wherever WeatherKit data appears,
  as well as here.
- **Accessibility**: rows are readable by VoiceOver as one element, support Dynamic Type, and links
  are separate actions.

## Attribution text

Add a line to `NOTICE` in the same change that first ships or fetches the source.

| Source | Text |
|---|---|
| Hipparcos (if cleared) | Credit: ESA. Hipparcos Catalogue (ESA 1997, SP-1200), CC BY-NC 3.0 IGO. Filtered and re-encoded. |
| Star names | Star names: IAU Working Group on Star Names. |
| Constellation lines | d3-celestial, © 2015 Olaf Frohn, BSD 3-Clause (include the full license text). |
| CelesTrak | Satellite data: CelesTrak (celestrak.org). |
| Space-Track | Satellite data: USSPACECOM, Space-Track.org. |
| adsb.lol | Aircraft data: adsb.lol, ODbL 1.0. |
| Open-Meteo | Weather data: Open-Meteo.com, CC BY 4.0. |
