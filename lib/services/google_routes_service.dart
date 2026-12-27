import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/location_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Ringkasan informasi lalu lintas real-time yang diterima dari Google Routes API.
class RealTimeTrafficSummary {
  const RealTimeTrafficSummary({
    required this.isLiveApi,
    required this.conditionLabel,
    required this.delayFactor,
    required this.sourceLabel,
    required this.updatedAt,
    this.notes = '',
  });

  final bool isLiveApi;
  final String conditionLabel;
  final double delayFactor;
  final String sourceLabel;
  final DateTime updatedAt;
  final String notes;
}

/// Hasil integrasi Google Routes API yang telah diubah menjadi graf persimpangan
/// berbobot agar tetap diproses oleh algoritma Uniform Cost Search (UCS).
class GoogleRoutesGraphPayload {
  const GoogleRoutesGraphPayload({
    required this.graph,
    required this.startNodeId,
    required this.goalNodeId,
    required this.trafficSummary,
    required this.rawCandidateCount,
  });

  final RoadGraph graph;
  final String startNodeId;
  final String goalNodeId;
  final RealTimeTrafficSummary trafficSummary;
  final int rawCandidateCount;
}

/// Layanan integrasi **Google Routes API (v2)**, **Places API (New)**,
/// dan **Geocoding API**.
///
/// Penting: layanan ini HANYA mengambil data jaringan ruas jalan, jarak,
/// dan kondisi lalu lintas real-time dari Google API, lalu mengonversinya
/// menjadi [RoadGraph] (persimpangan + bobot biaya) agar keputusan jalur optimal
/// tetap dihitung sepenuhnya oleh algoritma **Uniform Cost Search (UCS)**.
class GoogleRoutesService {
  GoogleRoutesService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  /// Mengambil alternatif rute + data lalu lintas real-time (`TRAFFIC_AWARE`)
  /// dari Google Routes API untuk kendaraan roda dua (`TWO_WHEELER`) dan
  /// membentuknya menjadi graf persimpangan untuk algoritma UCS.
  Future<GoogleRoutesGraphPayload> fetchRoutesAsUcsGraph({
    required String apiKey,
    required LocationModel start,
    required LocationModel end,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw StateError('Google Maps API Key belum dikonfigurasi.');
    }

    Map<String, dynamic>? decoded;
    Object? lastError;

    // Utamakan mode motor (TWO_WHEELER), fallback ke DRIVE bila region tidak mendukung TWO_WHEELER.
    for (final travelMode in ['TWO_WHEELER', 'DRIVE']) {
      try {
        final body = jsonEncode({
          'origin': {
            'location': {
              'latLng': {
                'latitude': start.latitude,
                'longitude': start.longitude,
              },
            },
          },
          'destination': {
            'location': {
              'latLng': {
                'latitude': end.latitude,
                'longitude': end.longitude,
              },
            },
          },
          'travelMode': travelMode,
          'routingPreference': 'TRAFFIC_AWARE',
          'computeAlternativeRoutes': true,
          'languageCode': 'id',
          'units': 'METRIC',
        });

        final response = await _httpClient
            .post(
              Uri.parse(AppConstants.googleRoutesApiUrl),
              headers: {
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': trimmedKey,
                'X-Goog-FieldMask':
                    'routes.distanceMeters,'
                    'routes.duration,'
                    'routes.staticDuration,'
                    'routes.description,'
                    'routes.routeLabels,'
                    'routes.polyline.encodedPolyline,'
                    'routes.travelAdvisory.speedReadingIntervals,'
                    'routes.legs.steps.distanceMeters,'
                    'routes.legs.steps.staticDuration,'
                    'routes.legs.steps.startLocation,'
                    'routes.legs.steps.endLocation,'
                    'routes.legs.steps.polyline.encodedPolyline,'
                    'routes.legs.steps.navigationInstruction',
              },
              body: body,
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final parsed = jsonDecode(response.body) as Map<String, dynamic>;
          final routesList = parsed['routes'] as List<dynamic>? ?? const [];
          if (routesList.isNotEmpty) {
            decoded = parsed;
            break;
          }
        }
        lastError = 'HTTP ${response.statusCode}: ${response.body}';
      } catch (e) {
        lastError = e;
      }
    }

    if (decoded == null) {
      throw Exception('Google Routes API tidak mengembalikan rute: $lastError');
    }

    return _buildUcsGraphFromRoutesResponse(
      decoded: decoded,
      start: start,
      end: end,
    );
  }

  /// Mencari lokasi / tempat di sekitar Kota Serang melalui **Google Places API (New)**
  /// dengan fallback ke **Google Geocoding API**.
  Future<List<LocationModel>> searchPlaces({
    required String apiKey,
    required String query,
  }) async {
    final trimmedKey = apiKey.trim();
    final trimmedQuery = query.trim();
    if (trimmedKey.isEmpty || trimmedQuery.isEmpty) return const [];

    // 1. Coba Places API (New) Text Search
    try {
      final response = await _httpClient
          .post(
            Uri.parse(AppConstants.googlePlacesTextSearchUrl),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': trimmedKey,
              'X-Goog-FieldMask':
                  'places.id,places.displayName,places.formattedAddress,places.location',
            },
            body: jsonEncode({
              'textQuery': '$trimmedQuery Serang Banten',
              'languageCode': 'id',
              'maxResultCount': 6,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final places = data['places'] as List<dynamic>? ?? const [];
        if (places.isNotEmpty) {
          return places.map((raw) {
            final item = raw as Map<String, dynamic>;
            final display =
                (item['displayName'] as Map<String, dynamic>?)?['text']
                    as String? ??
                trimmedQuery;
            final addr = item['formattedAddress'] as String? ?? display;
            final loc = item['location'] as Map<String, dynamic>;
            return LocationModel(
              id: 'gplace_${item['id'] ?? display.hashCode}',
              name: display,
              address: addr,
              latitude: (loc['latitude'] as num).toDouble(),
              longitude: (loc['longitude'] as num).toDouble(),
              isEditable: true,
            );
          }).toList();
        }
      }
    } catch (_) {
      // Lanjut ke Geocoding API
    }

    // 2. Fallback Google Geocoding API
    final geoUri = Uri.parse(AppConstants.googleGeocodingUrl).replace(
      queryParameters: {
        'address': '$trimmedQuery, Serang, Banten, Indonesia',
        'key': trimmedKey,
        'language': 'id',
      },
    );
    final geoRes = await _httpClient.get(geoUri).timeout(const Duration(seconds: 10));
    if (geoRes.statusCode != 200) {
      throw Exception('Google Places/Geocoding HTTP ${geoRes.statusCode}');
    }
    final geoJson = jsonDecode(geoRes.body) as Map<String, dynamic>;
    final results = geoJson['results'] as List<dynamic>? ?? const [];
    return results.take(6).map((raw) {
      final item = raw as Map<String, dynamic>;
      final formatted = item['formatted_address'] as String? ?? trimmedQuery;
      final loc =
          ((item['geometry'] as Map<String, dynamic>)['location'])
              as Map<String, dynamic>;
      return LocationModel(
        id: 'ggeo_${item['place_id'] ?? formatted.hashCode}',
        name: formatted.split(',').first.trim(),
        address: formatted,
        latitude: (loc['lat'] as num).toDouble(),
        longitude: (loc['lng'] as num).toDouble(),
        isEditable: true,
      );
    }).toList();
  }

  /// Tahap 1 & 2 UCS: Membentuk graf persimpangan dan bobot edge dari respons Routes API.
  GoogleRoutesGraphPayload _buildUcsGraphFromRoutesResponse({
    required Map<String, dynamic> decoded,
    required LocationModel start,
    required LocationModel end,
  }) {
    final routes = decoded['routes'] as List<dynamic>;
    final nodes = <String, GraphNode>{};
    final adjacency = <String, List<GraphEdge>>{};

    const startNodeId = 'G_START';
    const goalNodeId = 'G_GOAL';
    nodes[startNodeId] = GraphNode(
      id: startNodeId,
      label: 'Start (${start.name})',
      latitude: start.latitude,
      longitude: start.longitude,
      streetHint: start.name,
      isIntersection: true,
    );
    adjacency[startNodeId] = <GraphEdge>[];

    nodes[goalNodeId] = GraphNode(
      id: goalNodeId,
      label: 'Goal (${end.name})',
      latitude: end.latitude,
      longitude: end.longitude,
      streetHint: end.name,
      isIntersection: true,
    );
    adjacency[goalNodeId] = <GraphEdge>[];

    // Klaster simpul persimpangan berdekatan (< 18 meter) agar rute alternatif bertemu
    // di persimpangan yang sama dan UCS dapat mengevaluasi pencabangan nyata.
    final List<String> intermediateIds = [];
    String resolveIntersectionNode(LatLng pos, String streetHint) {
      if (AppHelpers.haversineDistanceMeters(pos, start.latLng) <= 22.0) {
        return startNodeId;
      }
      if (AppHelpers.haversineDistanceMeters(pos, end.latLng) <= 22.0) {
        return goalNodeId;
      }
      for (final existingId in intermediateIds) {
        final existing = nodes[existingId]!;
        if (AppHelpers.haversineDistanceMeters(pos, existing.latLng) <= 18.0) {
          return existingId;
        }
      }
      final newId = 'G_J${intermediateIds.length + 1}';
      intermediateIds.add(newId);
      nodes[newId] = GraphNode(
        id: newId,
        label: 'S${intermediateIds.length} ($streetHint)',
        latitude: pos.latitude,
        longitude: pos.longitude,
        streetHint: streetHint,
        isIntersection: true,
      );
      adjacency[newId] = <GraphEdge>[];
      return newId;
    }

    double trafficRatioSum = 0.0;
    int trafficSamples = 0;
    int edgeSeq = 1;
    final seenEdgePairs = <String>{};

    for (var rIdx = 0; rIdx < routes.length; rIdx++) {
      final routeMap = routes[rIdx] as Map<String, dynamic>;
      final routeDurationSec = _parseDurationSeconds(
        routeMap['duration'] as String?,
      );
      final routeStaticSec = _parseDurationSeconds(
        routeMap['staticDuration'] as String?,
      );
      final routeTrafficScale =
          (routeStaticSec > 1.0 && routeDurationSec > 1.0)
              ? (routeDurationSec / routeStaticSec).clamp(0.75, 2.5)
              : 1.0;

      if (routeStaticSec > 1.0 && routeDurationSec > 1.0) {
        trafficRatioSum += routeTrafficScale;
        trafficSamples++;
      }

      final legs = routeMap['legs'] as List<dynamic>? ?? const [];
      if (legs.isEmpty) continue;
      final firstLeg = legs.first as Map<String, dynamic>;
      final steps = firstLeg['steps'] as List<dynamic>? ?? const [];

      String prevNodeId = startNodeId;
      for (var sIdx = 0; sIdx < steps.length; sIdx++) {
        final step = steps[sIdx] as Map<String, dynamic>;
        final nav = step['navigationInstruction'] as Map<String, dynamic>?;
        final instrText = (nav?['instructions'] as String?)?.trim() ?? '';
        final streetName = _extractStreetName(instrText, rIdx, sIdx);

        final distMeters =
            ((step['distanceMeters'] as num?)?.toDouble() ?? 0.0).clamp(1.0, 200000.0);
        final staticStepSec = _parseDurationSeconds(
          step['staticDuration'] as String?,
        );
        final minutes = staticStepSec > 0
            ? (staticStepSec * routeTrafficScale) / 60.0
            : (distMeters / 1000.0) / 28.0 * 60.0 * routeTrafficScale;

        final encodedPoly =
            (step['polyline'] as Map<String, dynamic>?)?['encodedPolyline']
                as String?;
        final geometry = encodedPoly != null && encodedPoly.isNotEmpty
            ? decodeEncodedPolyline(encodedPoly)
            : <LatLng>[];

        final endLoc = (step['endLocation'] as Map<String, dynamic>?)?['latLng']
            as Map<String, dynamic>?;
        final endLatLng = endLoc != null
            ? LatLng(
                (endLoc['latitude'] as num).toDouble(),
                (endLoc['longitude'] as num).toDouble(),
              )
            : (geometry.isNotEmpty ? geometry.last : end.latLng);

        final isLastStep = sIdx == steps.length - 1;
        final nextNodeId = isLastStep
            ? goalNodeId
            : resolveIntersectionNode(endLatLng, streetName);

        if (prevNodeId == nextNodeId) continue;

        final effectiveGeom = geometry.length >= 2
            ? geometry
            : <LatLng>[nodes[prevNodeId]!.latLng, nodes[nextNodeId]!.latLng];

        final pairKey = '$prevNodeId->$nextNodeId:${distMeters.round()}';
        if (seenEdgePairs.add(pairKey)) {
          adjacency[prevNodeId]!.add(
            GraphEdge(
              id: 'GR_${edgeSeq++}',
              fromId: prevNodeId,
              toId: nextNodeId,
              streetName: streetName,
              highwayType: 'google_routes',
              distanceMeters: distMeters,
              estimatedMinutes: minutes,
              geometry: effectiveGeom,
              isOneWay: true,
            ),
          );
        }

        prevNodeId = nextNodeId;
      }
    }

    final avgFactor =
        trafficSamples > 0 ? trafficRatioSum / trafficSamples : 1.0;
    final condition = avgFactor >= 1.35
        ? 'Padat / Macet (Live Google Traffic)'
        : (avgFactor >= 1.12
            ? 'Ramai Lancar (Live Google Traffic)'
            : 'Lancar (Live Google Traffic)');

    final graph = RoadGraph(
      nodes: nodes,
      adjacency: adjacency,
      sourceDescription:
          'Google Routes API (TRAFFIC_AWARE • ${routes.length} kandidat jalur)',
    );

    return GoogleRoutesGraphPayload(
      graph: graph,
      startNodeId: startNodeId,
      goalNodeId: goalNodeId,
      trafficSummary: RealTimeTrafficSummary(
        isLiveApi: true,
        conditionLabel: condition,
        delayFactor: avgFactor,
        sourceLabel: 'Google Routes API v2 (Real-Time Traffic)',
        updatedAt: DateTime.now(),
        notes:
            'Data lalu lintas real-time (${avgFactor.toStringAsFixed(2)}× faktor waktu tempuh) '
            'dari ${routes.length} rute kandidat diproses ulang oleh UCS.',
      ),
      rawCandidateCount: routes.length,
    );
  }

  /// Mendekode Google Encoded Polyline Algorithm Format (presisi 1e-5).
  static List<LatLng> decodeEncodedPolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        if (index >= encoded.length) break;
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  static double _parseDurationSeconds(String? raw) {
    if (raw == null || raw.isEmpty) return 0.0;
    final clean = raw.endsWith('s') ? raw.substring(0, raw.length - 1) : raw;
    return double.tryParse(clean) ?? 0.0;
  }

  static String _extractStreetName(String instruction, int routeIdx, int stepIdx) {
    if (instruction.isEmpty) {
      return 'Ruas Google Maps R${routeIdx + 1}-${stepIdx + 1}';
    }
    final cleaned = instruction.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.length <= 42) return cleaned;
    return '${cleaned.substring(0, 39)}…';
  }
}
