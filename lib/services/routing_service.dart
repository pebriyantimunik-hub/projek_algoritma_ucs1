import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/location_model.dart';
import '../models/route_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Layanan routing UCS serta penyimpanan riwayat perjalanan & lokasi favorit
/// ke local storage browser (SharedPreferences).
class RoutingService {
  const RoutingService();

  /// Menghitung rute utama dan jalur alternatif dari [start] ke [end]
  /// pada [graph] menggunakan algoritma Uniform Cost Search (UCS).
  List<RouteModel> calculateRoutes({
    required RoadGraph graph,
    required LocationModel start,
    required LocationModel end,
    CostMetric metric = CostMetric.travelTime,
    double speedMultiplier = 1.0,
    int maxAlternatives = 3,
  }) {
    final startCandidates = <String>[
      if (start.snappedNodeId != null &&
          graph.nodes.containsKey(start.snappedNodeId))
        start.snappedNodeId!,
      ...graph.findNearestNodeIds(start.latLng, limit: 8).where((id) {
        final node = graph.nodes[id]!;
        return AppHelpers.haversineDistanceMeters(start.latLng, node.latLng) <=
            250.0;
      }),
    ];
    final goalCandidates = <String>[
      if (end.snappedNodeId != null && graph.nodes.containsKey(end.snappedNodeId))
        end.snappedNodeId!,
      ...graph.findNearestNodeIds(end.latLng, limit: 6).where((id) {
        final node = graph.nodes[id]!;
        return AppHelpers.haversineDistanceMeters(end.latLng, node.latLng) <=
            250.0;
      }),
    ];

    if (startCandidates.isEmpty || goalCandidates.isEmpty) {
      return [
        UniformCostSearch.run(
          graph: graph,
          startNodeId: '',
          goalNodeId: '',
          startLocation: start,
          endLocation: end,
          metric: metric,
          speedMultiplier: speedMultiplier,
        ),
      ];
    }

    // Cari pasangan simpul jalan terdekat (memperhitungkan lajur satu arah / dual carriageway).
    String chosenStart = startCandidates.first;
    String chosenGoal = goalCandidates.first;

    final firstTry = UniformCostSearch.run(
      graph: graph,
      startNodeId: chosenStart,
      goalNodeId: chosenGoal,
      startLocation: start,
      endLocation: end,
      metric: metric,
      speedMultiplier: speedMultiplier,
    );

    if (!firstTry.isReachable) {
      bool foundValidPair = false;
      for (final sId in startCandidates) {
        for (final gId in goalCandidates) {
          if (sId == chosenStart && gId == chosenGoal) continue;
          final probe = UniformCostSearch.run(
            graph: graph,
            startNodeId: sId,
            goalNodeId: gId,
            startLocation: start,
            endLocation: end,
            metric: metric,
            speedMultiplier: speedMultiplier,
          );
          if (probe.isReachable) {
            chosenStart = sId;
            chosenGoal = gId;
            foundValidPair = true;
            break;
          }
        }
        if (foundValidPair) break;
      }
    }

    final routes = UniformCostSearch.findRoutesWithAlternatives(
      graph: graph,
      startNodeId: chosenStart,
      goalNodeId: chosenGoal,
      startLocation: start.copyWith(snappedNodeId: chosenStart),
      endLocation: end.copyWith(snappedNodeId: chosenGoal),
      metric: metric,
      speedMultiplier: speedMultiplier,
      maxRoutes: maxAlternatives,
    );

    return _attachSelectionReasons(
      routes: routes,
      metric: metric,
      dataSourceLabel: graph.sourceDescription,
    );
  }

  /// Menyusun penjelasan mengapa jalur terbaik dipilih oleh UCS dibanding jalur alternatif.
  List<RouteModel> _attachSelectionReasons({
    required List<RouteModel> routes,
    required CostMetric metric,
    required String dataSourceLabel,
  }) {
    if (routes.isEmpty) return routes;
    final best = routes.first;
    final unit = metric == CostMetric.travelTime ? 'menit' : 'meter';

    final secondBest = routes.length > 1 ? routes[1] : null;
    return [
      for (var i = 0; i < routes.length; i++)
        _enrichRouteReason(
          route: routes[i],
          bestRoute: best,
          secondBest: secondBest,
          index: i,
          totalRoutes: routes.length,
          unit: unit,
          metric: metric,
          dataSourceLabel: dataSourceLabel,
        ),
    ];
  }

  RouteModel _enrichRouteReason({
    required RouteModel route,
    required RouteModel bestRoute,
    required RouteModel? secondBest,
    required int index,
    required int totalRoutes,
    required String unit,
    required CostMetric metric,
    required String dataSourceLabel,
  }) {
    if (!route.isReachable) {
      return route.copyWith(
        selectionReason:
            'Simpul tujuan tidak terhubung dengan titik awal pada graf aktif.',
        dataSourceLabel: dataSourceLabel,
      );
    }

    if (index == 0) {
      final metricName = metric == CostMetric.travelTime
          ? 'estimasi waktu tempuh tercepat'
          : 'total jarak terpendek';
      final comparisonNote = secondBest != null && secondBest.isReachable
          ? ' (lebih hemat +${AppHelpers.formatCost((secondBest.totalCost - route.totalCost).clamp(0.0, double.infinity))} $unit dibanding ${secondBest.title})'
          : '';
      return route.copyWith(
        selectionReason:
            'Dipilih UCS karena memiliki biaya kumulatif g(Goal) paling rendah '
            '(${AppHelpers.formatCost(route.totalCost)} $unit, jarak '
            '${AppHelpers.formatDistance(route.totalDistanceMeters)}) berdasarkan '
            '$metricName di antara $totalRoutes alternatif rute$comparisonNote.',
        dataSourceLabel: dataSourceLabel,
      );
    }

    final diffCost = (route.totalCost - bestRoute.totalCost).clamp(0.0, double.infinity);
    final diffDist =
        (route.totalDistanceMeters - bestRoute.totalDistanceMeters)
            .clamp(0.0, double.infinity);
    return route.copyWith(
      selectionReason:
          'Tidak dipilih sebagai jalur utama karena biaya g(Goal) lebih tinggi '
          '+${AppHelpers.formatCost(diffCost)} $unit '
          '(jarak +${AppHelpers.formatDistance(diffDist)}) dibanding Rute Utama UCS.',
      dataSourceLabel: dataSourceLabel,
    );
  }

  /// Simpan & muat API Key Google Maps dari local storage browser.
  Future<String> loadGoogleApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.googleApiKeyStorageKey) ?? '';
  }

  Future<void> saveGoogleApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(AppConstants.googleApiKeyStorageKey);
    } else {
      await prefs.setString(AppConstants.googleApiKeyStorageKey, trimmed);
    }
  }

  /// Memuat riwayat pencarian rute yang tersimpan di SharedPreferences.
  Future<List<RouteModel>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(AppConstants.historyStorageKey);
    if (rawList == null) return const [];

    final items = <RouteModel>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        items.add(RouteModel.fromHistoryJson(decoded));
      } catch (_) {
        // Abaikan entri riwayat yang rusak.
      }
    }
    return items;
  }

  /// Menyimpan hasil pencarian rute terbaru ke awal daftar riwayat lokal.
  Future<List<RouteModel>> saveHistoryItem(RouteModel route) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadHistory();
    final updated = [route, ...current].take(20).toList();
    final encoded =
        updated.map((r) => jsonEncode(r.toHistoryJson())).toList();
    await prefs.setStringList(AppConstants.historyStorageKey, encoded);
    return updated;
  }

  /// Menghapus seluruh riwayat pencarian rute.
  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.historyStorageKey);
  }

  /// Memuat daftar lokasi favorit yang tersimpan.
  Future<List<LocationModel>> loadFavorites(
    List<LocationModel> defaultFavorites,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(AppConstants.favoritesStorageKey);
    if (rawList == null) return defaultFavorites;

    final items = <LocationModel>[];
    for (final raw in rawList) {
      try {
        items.add(
          LocationModel.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    return items.isEmpty ? defaultFavorites : items;
  }

  /// Menyimpan daftar lokasi favorit ke local storage.
  Future<void> saveFavorites(List<LocationModel> favorites) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = favorites.map((loc) => jsonEncode(loc.toJson())).toList();
    await prefs.setStringList(AppConstants.favoritesStorageKey, encoded);
  }

  /// Membaca preferensi tema terang/gelap.
  Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.darkModeStorageKey) ?? false;
  }

  /// Menyimpan preferensi tema terang/gelap.
  Future<void> saveDarkMode(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.darkModeStorageKey, isDark);
  }
}
