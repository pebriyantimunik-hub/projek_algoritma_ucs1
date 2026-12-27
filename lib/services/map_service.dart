import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/location_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Layanan peta dan parser data jaringan jalan OpenStreetMap (Overpass JSON
/// & Nominatim Geocoding) untuk membangun graf berbobot nyata Kota Serang.
class MapService {
  MapService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  /// Memuat graf jaringan jalan nyata Kota Serang dari asset JSON OpenStreetMap
  /// yang sudah dibundel secara lokal agar dapat bekerja instan & offline-ready.
  Future<RoadGraph> loadBundledSerangGraph() async {
    final rawJson =
        await rootBundle.loadString(AppConstants.bundledOsmAssetPath);
    return parseOverpassJson(
      rawJson,
      sourceDescription:
          'OpenStreetMap Kota Serang (Data Jalan Lokal Terbundel)',
    );
  }

  /// Mengambil data jaringan jalan terbaru langsung dari Overpass API OpenStreetMap
  /// untuk koridor UNIBA – Pakupatan – Kalodran – UNPAM Serang.
  Future<RoadGraph> fetchLiveOverpassSerangGraph() async {
    const query = '[out:json][timeout:25];'
        '('
        'way["highway"~"trunk|trunk_link|primary|primary_link|secondary|secondary_link|tertiary|tertiary_link|unclassified|residential|service|living_street"]'
        '(${AppConstants.serangMinLat},${AppConstants.serangMinLon},${AppConstants.serangMaxLat},${AppConstants.serangMaxLon});'
        '>;'
        ');'
        'out body;';

    final endpoints = [
      AppConstants.overpassUrl,
      AppConstants.overpassFallbackUrl,
    ];

    Object? lastError;
    for (final endpoint in endpoints) {
      try {
        final response = await _httpClient
            .post(
              Uri.parse(endpoint),
              headers: const {
                'User-Agent': 'JalurKita-UNIBA-UCS/1.0',
                'Accept': 'application/json',
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200 && response.body.trim().startsWith('{')) {
          return parseOverpassJson(
            response.body,
            sourceDescription: 'OpenStreetMap Overpass API (Live)',
          );
        }
        lastError = 'HTTP ${response.statusCode}';
      } catch (e) {
        lastError = e;
      }
    }

    throw Exception('Gagal mengambil data Overpass API: $lastError');
  }

  /// Mengurai string JSON berformat OpenStreetMap / Overpass API menjadi [RoadGraph].
  ///
  /// Titik persimpangan (degree != 2) dipertahankan sebagai [GraphNode], sedangkan
  /// titik belokan di tengah ruas jalan digabungkan menjadi [GraphEdge.geometry]
  /// agar garis rute mengikuti bentuk jalan nyata namun graf tetap ringkas & cepat.
  RoadGraph parseOverpassJson(
    String rawJson, {
    String sourceDescription = 'Data Impor OpenStreetMap (JSON)',
  }) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> || decoded['elements'] is! List) {
      throw const FormatException(
        'Format JSON OpenStreetMap tidak valid (harus memiliki array "elements").',
      );
    }

    final elements = decoded['elements'] as List<dynamic>;
    final Map<int, LatLng> osmPoints = {};
    final List<Map<String, dynamic>> ways = [];

    for (final item in elements) {
      if (item is! Map<String, dynamic>) continue;
      final type = item['type'] as String?;
      if (type == 'node') {
        final id = (item['id'] as num?)?.toInt();
        final lat = (item['lat'] as num?)?.toDouble();
        final lon = (item['lon'] as num?)?.toDouble();
        if (id != null && lat != null && lon != null) {
          osmPoints[id] = LatLng(lat, lon);
        }
      } else if (type == 'way') {
        final tags = item['tags'] as Map<String, dynamic>?;
        final highway = tags?['highway'] as String?;
        final nodeRefs = item['nodes'] as List<dynamic>?;
        if (highway != null && nodeRefs != null && nodeRefs.length >= 2) {
          ways.add(item);
        }
      }
    }

    if (ways.isEmpty || osmPoints.isEmpty) {
      throw const FormatException(
        'Tidak ditemukan ruas jalan ("way" dengan tag "highway") pada data OSM.',
      );
    }

    // Hitung jumlah koneksi tiap titik OSM untuk mendeteksi persimpangan (intersection).
    final Map<int, Set<int>> pointNeighbors = {};
    for (final way in ways) {
      final nodeRefs =
          (way['nodes'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      for (var i = 0; i < nodeRefs.length - 1; i++) {
        final a = nodeRefs[i];
        final b = nodeRefs[i + 1];
        if (!osmPoints.containsKey(a) || !osmPoints.containsKey(b)) continue;
        pointNeighbors.putIfAbsent(a, () => <int>{}).add(b);
        pointNeighbors.putIfAbsent(b, () => <int>{}).add(a);
      }
    }

    // Tandai titik persimpangan & ujung jalan sebagai simpul graf,
    // plus titik awal/tujuan terdekat agar UNIBA dan Kosan Depan UNPAM tersambung akurat.
    final Set<int> junctionOsmIds = <int>{};
    for (final entry in pointNeighbors.entries) {
      if (entry.value.length != 2) {
        junctionOsmIds.add(entry.key);
      }
    }

    // Pastikan ujung setiap way juga masuk sebagai key node bila perlu memisahkan nama jalan.
    for (final way in ways) {
      final refs =
          (way['nodes'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      if (refs.isNotEmpty) {
        junctionOsmIds.add(refs.first);
        junctionOsmIds.add(refs.last);
      }
    }

    // Buat peta GraphNode dengan label yang ramah dibaca.
    final Map<String, GraphNode> graphNodes = {};
    final Map<String, List<GraphEdge>> adjacency = {};
    final Map<int, String> osmToRoadHint = {};

    for (final way in ways) {
      final tags = way['tags'] as Map<String, dynamic>? ?? const {};
      final rawName = (tags['name'] as String?)?.trim() ?? '';
      final highway = (tags['highway'] as String?) ?? 'road';
      final streetLabel =
          rawName.isNotEmpty ? rawName : _fallbackStreetName(highway);
      final refs =
          (way['nodes'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      for (final nid in refs) {
        if (!osmToRoadHint.containsKey(nid) || rawName.isNotEmpty) {
          osmToRoadHint[nid] = streetLabel;
        }
      }
    }

    var junctionCounter = 1;
    for (final nid in junctionOsmIds) {
      final pos = osmPoints[nid];
      if (pos == null) continue;
      final hint = osmToRoadHint[nid] ?? 'Jalan Kota Serang';
      final shortHint = _shortenStreetHint(hint);
      final nodeId = 'N$nid';
      graphNodes[nodeId] = GraphNode(
        id: nodeId,
        label: 'S$junctionCounter ($shortHint)',
        latitude: pos.latitude,
        longitude: pos.longitude,
        streetHint: hint,
        isIntersection: (pointNeighbors[nid]?.length ?? 0) >= 3,
      );
      adjacency[nodeId] = <GraphEdge>[];
      junctionCounter++;
    }

    // Kontraksi segmen antar-simpul persimpangan sepanjang setiap OSM way.
    var edgeSeq = 1;
    for (final way in ways) {
      final tags = way['tags'] as Map<String, dynamic>? ?? const {};
      final highway = (tags['highway'] as String?) ?? 'unclassified';
      final rawName = (tags['name'] as String?)?.trim() ?? '';
      final streetName =
          rawName.isNotEmpty ? rawName : _fallbackStreetName(highway);
      final onewayTag = (tags['oneway'] as String?)?.toLowerCase();
      final isOneWay = onewayTag == 'yes' || onewayTag == '1' || onewayTag == 'true';
      final isReverseOneWay = onewayTag == '-1';

      final refs =
          (way['nodes'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      final speedKmh = AppConstants.motorcycleSpeedKmh(highway);

      var segStartIdx = 0;
      for (var i = 1; i < refs.length; i++) {
        final isLast = i == refs.length - 1;
        if (!junctionOsmIds.contains(refs[i]) && !isLast) {
          continue;
        }

        final startOsmId = refs[segStartIdx];
        final endOsmId = refs[i];
        if (startOsmId != endOsmId &&
            graphNodes.containsKey('N$startOsmId') &&
            graphNodes.containsKey('N$endOsmId')) {
          final geometry = <LatLng>[];
          for (var k = segStartIdx; k <= i; k++) {
            final pt = osmPoints[refs[k]];
            if (pt != null) geometry.add(pt);
          }

          if (geometry.length >= 2) {
            final distMeters = AppHelpers.polylineDistanceMeters(geometry);
            final estMinutes = (distMeters / 1000.0) / speedKmh * 60.0;

            if (!isReverseOneWay) {
              final forwardId = 'E_${edgeSeq++}';
              adjacency['N$startOsmId']!.add(
                GraphEdge(
                  id: forwardId,
                  fromId: 'N$startOsmId',
                  toId: 'N$endOsmId',
                  streetName: streetName,
                  highwayType: highway,
                  distanceMeters: distMeters,
                  estimatedMinutes: estMinutes,
                  geometry: geometry,
                  isOneWay: isOneWay,
                ),
              );
            }

            if (!isOneWay) {
              final reverseId = 'E_${edgeSeq++}';
              adjacency['N$endOsmId']!.add(
                GraphEdge(
                  id: reverseId,
                  fromId: 'N$endOsmId',
                  toId: 'N$startOsmId',
                  streetName: streetName,
                  highwayType: highway,
                  distanceMeters: distMeters,
                  estimatedMinutes: estMinutes,
                  geometry: geometry.reversed.toList(),
                  isOneWay: isReverseOneWay,
                ),
              );
            }
          }
        }
        segStartIdx = i;
      }
    }

    return RoadGraph(
      nodes: graphNodes,
      adjacency: adjacency,
      sourceDescription: sourceDescription,
    );
  }

  /// Mencari alamat / tempat di sekitar Kota Serang menggunakan OpenStreetMap Nominatim.
  Future<List<LocationModel>> searchAddressNominatim(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.parse(AppConstants.nominatimSearchUrl).replace(
      queryParameters: {
        'q': '$trimmed, Serang, Banten',
        'format': 'json',
        'limit': '6',
        'countrycodes': 'id',
      },
    );

    final response = await _httpClient.get(
      uri,
      headers: const {'User-Agent': 'JalurKita-UNIBA-UCS/1.0'},
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Nominatim mengembalikan HTTP ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded.map((item) {
      final map = item as Map<String, dynamic>;
      final displayName = map['display_name'] as String? ?? trimmed;
      final shortName =
          (map['name'] as String?)?.trim().isNotEmpty == true
              ? map['name'] as String
              : displayName.split(',').first.trim();
      return LocationModel(
        id: 'osm_${map['place_id']}',
        name: shortName,
        address: displayName,
        latitude: double.parse(map['lat'] as String),
        longitude: double.parse(map['lon'] as String),
        isEditable: true,
      );
    }).toList();
  }

  String _fallbackStreetName(String highway) {
    switch (highway) {
      case 'trunk':
      case 'trunk_link':
        return 'Jl. Raya Serang–Jakarta (Arteri)';
      case 'primary':
      case 'primary_link':
        return 'Jalan Utama Kota Serang';
      case 'secondary':
      case 'secondary_link':
        return 'Jalan Penghubung Sekunder';
      case 'tertiary':
      case 'tertiary_link':
        return 'Jalan Kolektor Panancangan–Walantaka';
      case 'unclassified':
        return 'Jalan Penghubung Lokal';
      case 'service':
        return 'Jalan Akses Kampus / Layanan';
      case 'living_street':
        return 'Gang Pemukiman Panancangan';
      default:
        return 'Jalan Lingkungan';
    }
  }

  String _shortenStreetHint(String street) {
    if (street.length <= 16) return street;
    if (street.contains('Serang')) return 'Jl. Serang–Jkt';
    if (street.contains('Sudirman')) return 'Jl. Sudirman';
    if (street.contains('Nawawi')) return 'Jl. S. Nawawi';
    return '${street.substring(0, 14)}…';
  }
}
