# Build PMTiles Offline City Packs

Generates compact vector `.pmtiles` packs (10-30 MB per city) from OSM/Protomaps extracts using `pmtiles extract`, uploads them to Cloudflare R2 (zero egress fees), and registers metadata in the `offline_map_packs` table.

Example:
```bash
pmtiles extract https://build.protomaps.com/latest.pmtiles dalat.pmtiles --bbox=108.35,11.85,108.55,12.02
```
