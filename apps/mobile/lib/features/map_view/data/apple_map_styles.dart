import 'dart:convert';

/// Custom Apple Maps iOS 26/27-inspired MapLibre Vector Styles (Day & Night)
/// powered by OpenFreeMap's free OpenMapTiles vector source (`tiles.openfreemap.org/planet`).
///
/// Key cartographic upgrades over generic OSM styles:
/// - Warm Apple alabaster land / velvety obsidian-slate night land
/// - Distinct sapphire-glacier oceans and sandy beaches (so coastal islands like Phú Quốc pop)
/// - Soft Apple mint-sage parks & forests
/// - Clean white streets + pastel apricot highways (zero harsh yellow roads or clunky OSM bus icons)
/// - Crisp `Noto Sans` typography with full Vietnamese diacritics
abstract final class AppleMapStyles {
  static const String _glyphsUrl =
      'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf';
  static const String _planetUrl = 'https://tiles.openfreemap.org/planet';

  static final String appleDayJson = jsonEncode(_buildStyle(isDark: false));
  static final String appleNightJson = jsonEncode(_buildStyle(isDark: true));

  /// Zero-network offline-safe styles so MapLibre never goes blank or crashes
  /// when the device has no connectivity — route lines, pins, and callouts stay 100% live.
  static final String offlineDayJson = jsonEncode({
    'version': 8,
    'name': 'Roamly Offline Day',
    'sources': <String, Object?>{},
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': '#F3F2ED'},
      },
    ],
  });

  static final String offlineNightJson = jsonEncode({
    'version': 8,
    'name': 'Roamly Offline Night',
    'sources': <String, Object?>{},
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': '#13161C'},
      },
    ],
  });

  static Map<String, Object?> _buildStyle({required bool isDark}) {
    final bg = isDark ? '#13161C' : '#F3F2ED';
    final park = isDark ? '#15251E' : '#D5ECC9';
    final wood = isDark ? '#13211B' : '#CBE5BC';
    final sand = isDark ? '#1E2024' : '#F9F1DC';
    final urban = isDark ? '#171B22' : '#ECEBE5';
    final water = isDark ? '#0B1829' : '#96CCF8';
    final waterStroke = isDark ? '#132742' : '#7EBDF2';
    final buildingFill = isDark ? '#1B2029' : '#E7E5DD';
    final buildingLine = isDark ? '#232935' : '#DDDAD0';

    final minorCasing = isDark ? '#101318' : '#E2E0D8';
    final minorRoad = isDark ? '#222834' : '#FFFFFF';
    final secondaryCasing = isDark ? '#0E1116' : '#D5D2C8';
    final secondaryRoad = isDark ? '#2D3546' : '#FFFFFF';
    final primaryCasing = isDark ? '#0D1015' : '#CBC7BC';
    final primaryRoad = isDark ? '#384256' : '#FFFFFF';
    final highwayCasing = isDark ? '#1E2533' : '#E7B977';
    final highwayRoad = isDark ? '#46546D' : '#FCD9A1';
    final runway = isDark ? '#242A36' : '#E2E0D8';

    final placeText = isDark ? '#E2E8F0' : '#2E323B';
    final subPlaceText = isDark ? '#94A3B8' : '#5F6572';
    final roadText = isDark ? '#8B98AE' : '#686E7A';
    final waterText = isDark ? '#4E76A8' : '#3E82BE';
    final textHalo = isDark ? '#0E1117' : '#FFFFFF';

    return {
      'version': 8,
      'name': isDark ? 'Roamly Apple Night' : 'Roamly Apple Day',
      'glyphs': _glyphsUrl,
      'sources': {
        'openmaptiles': {
          'type': 'vector',
          'url': _planetUrl,
        },
      },
      'layers': [
        // 1. Base land canvas
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': bg},
        },
        // 2. Urban / residential subtle tint
        {
          'id': 'landuse-residential',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'landuse',
          'filter': [
            'in',
            'class',
            'residential',
            'suburb',
            'neighbourhood',
            'commercial',
          ],
          'paint': {'fill-color': urban, 'fill-opacity': 0.55},
        },
        // 3. Nature, forests, grass & parks
        {
          'id': 'landcover-wood',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'landcover',
          'filter': ['in', 'class', 'wood', 'forest'],
          'paint': {'fill-color': wood, 'fill-opacity': 0.85},
        },
        {
          'id': 'landcover-grass',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'landcover',
          'filter': ['in', 'class', 'grass', 'wetland', 'farmland'],
          'paint': {'fill-color': park, 'fill-opacity': 0.65},
        },
        {
          'id': 'park-fill',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'park',
          'paint': {'fill-color': park, 'fill-opacity': 0.82},
        },
        // 4. Sandy beaches (makes coastal destinations look inviting)
        {
          'id': 'landcover-sand',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'landcover',
          'filter': ['==', 'class', 'sand'],
          'paint': {'fill-color': sand},
        },
        // 5. Oceans, lakes & rivers
        {
          'id': 'water-fill',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'water',
          'paint': {
            'fill-color': water,
            'fill-outline-color': waterStroke,
          },
        },
        {
          'id': 'waterway-line',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'waterway',
          'paint': {
            'line-color': water,
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              8,
              0.8,
              14,
              3.2,
              18,
              8.0,
            ],
          },
        },
        // 6. Airport runways
        {
          'id': 'aeroway-runway',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'aeroway',
          'paint': {'fill-color': runway},
        },
        // 7. Crisp architectural 2D building footprints
        {
          'id': 'building-2d',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'building',
          'minzoom': 13.0,
          'paint': {
            'fill-color': buildingFill,
            'fill-outline-color': buildingLine,
            'fill-opacity': [
              'interpolate',
              ['linear'],
              ['zoom'],
              13.0,
              0.0,
              14.2,
              0.88,
            ],
          },
        },
        // 8. Road casings
        {
          'id': 'road-minor-casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 12.5,
          'filter': ['in', 'class', 'minor', 'service', 'track'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': minorCasing,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              12.5,
              1.2,
              16,
              6.0,
              18,
              12.0,
            ],
          },
        },
        {
          'id': 'road-secondary-casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['in', 'class', 'secondary', 'tertiary'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': secondaryCasing,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              9,
              1.0,
              13,
              4.2,
              16,
              10.0,
              18,
              18.0,
            ],
          },
        },
        {
          'id': 'road-primary-casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['==', 'class', 'primary'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': primaryCasing,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              7,
              1.0,
              12,
              4.6,
              16,
              12.0,
              18,
              21.0,
            ],
          },
        },
        {
          'id': 'road-highway-casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['in', 'class', 'motorway', 'trunk'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': highwayCasing,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              6,
              1.2,
              12,
              5.4,
              16,
              13.5,
              18,
              23.0,
            ],
          },
        },
        // 9. Road fills
        {
          'id': 'road-minor-fill',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 12.5,
          'filter': ['in', 'class', 'minor', 'service', 'track'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': minorRoad,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              12.5,
              0.7,
              16,
              4.5,
              18,
              10.0,
            ],
          },
        },
        {
          'id': 'road-secondary-fill',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['in', 'class', 'secondary', 'tertiary'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': secondaryRoad,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              9,
              0.6,
              13,
              2.8,
              16,
              8.0,
              18,
              15.5,
            ],
          },
        },
        {
          'id': 'road-primary-fill',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['==', 'class', 'primary'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': primaryRoad,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              7,
              0.7,
              12,
              3.2,
              16,
              9.8,
              18,
              18.0,
            ],
          },
        },
        {
          'id': 'road-highway-fill',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'filter': ['in', 'class', 'motorway', 'trunk'],
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': highwayRoad,
            'line-width': [
              'interpolate',
              ['exponential', 1.5],
              ['zoom'],
              6,
              0.8,
              12,
              3.8,
              16,
              11.0,
              18,
              20.0,
            ],
          },
        },
        // 10. Clean Typography (Water, Roads, Neighborhoods, Cities)
        {
          'id': 'water-label',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'water_name',
          'layout': {
            'text-field': ['coalesce', ['get', 'name:vi'], ['get', 'name']],
            'text-font': ['Noto Sans Italic'],
            'text-size': 11.5,
            'text-letter-spacing': 0.08,
          },
          'paint': {
            'text-color': waterText,
            'text-halo-color': water,
            'text-halo-width': 1.2,
          },
        },
        {
          'id': 'road-label',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'transportation_name',
          'minzoom': 13.0,
          'layout': {
            'symbol-placement': 'line',
            'text-field': ['coalesce', ['get', 'name:vi'], ['get', 'name']],
            'text-font': ['Noto Sans Regular'],
            'text-size': 10.5,
            'text-rotation-alignment': 'map',
          },
          'paint': {
            'text-color': roadText,
            'text-halo-color': textHalo,
            'text-halo-width': 1.5,
          },
        },
        {
          'id': 'place-suburb-label',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'place',
          'minzoom': 11.0,
          'filter': [
            'in',
            'class',
            'suburb',
            'neighbourhood',
            'village',
            'quarter',
          ],
          'layout': {
            'text-field': ['coalesce', ['get', 'name:vi'], ['get', 'name']],
            'text-font': ['Noto Sans Regular'],
            'text-size': [
              'interpolate',
              ['linear'],
              ['zoom'],
              11,
              10.5,
              15,
              13.0,
            ],
            'text-transform': 'uppercase',
            'text-letter-spacing': 0.07,
          },
          'paint': {
            'text-color': subPlaceText,
            'text-halo-color': textHalo,
            'text-halo-width': 1.6,
          },
        },
        {
          'id': 'place-city-label',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'place',
          'filter': ['in', 'class', 'city', 'town', 'island'],
          'layout': {
            'text-field': ['coalesce', ['get', 'name:vi'], ['get', 'name']],
            'text-font': ['Noto Sans Bold'],
            'text-size': [
              'interpolate',
              ['linear'],
              ['zoom'],
              6,
              11.0,
              12,
              14.5,
              15,
              16.5,
            ],
            'text-letter-spacing': 0.02,
          },
          'paint': {
            'text-color': placeText,
            'text-halo-color': textHalo,
            'text-halo-width': 1.8,
          },
        },
      ],
    };
  }
}
