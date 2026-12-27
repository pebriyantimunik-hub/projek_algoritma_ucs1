import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pencarian_rute_ucs/algorithms/priority_queue.dart';
import 'package:pencarian_rute_ucs/algorithms/ucs_algorithm.dart';
import 'package:pencarian_rute_ucs/app.dart';
import 'package:pencarian_rute_ucs/models/graph_edge.dart';
import 'package:pencarian_rute_ucs/models/graph_node.dart';
import 'package:pencarian_rute_ucs/models/location_model.dart';
import 'package:pencarian_rute_ucs/providers/navigation_provider.dart';
import 'package:pencarian_rute_ucs/services/google_routes_service.dart';
import 'package:pencarian_rute_ucs/services/location_service.dart';
import 'package:pencarian_rute_ucs/services/map_service.dart';
import 'package:pencarian_rute_ucs/services/routing_service.dart';
import 'package:pencarian_rute_ucs/utils/route_motion_helper.dart';

/// Membangun graf pengujian kecil 5 simpul (A..E) untuk membandingkan hasil UCS
/// dengan perhitungan manual di atas kertas:
/// A->B(2), A->C(5), B->C(1), B->D(4), C->D(2), C->E(7), D->E(3)
/// Optimal manual: A -> B -> C -> D -> E dengan total biaya = 2 + 1 + 2 + 3 = 8.
RoadGraph buildManualVerificationGraph({bool disconnectGoal = false}) {
  final nodes = <String, GraphNode>{
    'A': const GraphNode(id: 'A', label: 'A', latitude: -6.120, longitude: 106.190),
    'B': const GraphNode(id: 'B', label: 'B', latitude: -6.118, longitude: 106.195),
    'C': const GraphNode(id: 'C', label: 'C', latitude: -6.122, longitude: 106.195),
    'D': const GraphNode(id: 'D', label: 'D', latitude: -6.119, longitude: 106.200),
    'E': const GraphNode(id: 'E', label: 'E', latitude: -6.121, longitude: 106.205),
  };

  GraphEdge edge(String id, String from, String to, double minutes, String road) {
    return GraphEdge(
      id: id,
      fromId: from,
      toId: to,
      streetName: road,
      highwayType: 'secondary',
      distanceMeters: minutes * 400,
      estimatedMinutes: minutes,
      geometry: [nodes[from]!.latLng, nodes[to]!.latLng],
    );
  }

  final adjacency = <String, List<GraphEdge>>{
    'A': [
      edge('ab', 'A', 'B', 2, 'Jl. A-B'),
      edge('ac', 'A', 'C', 5, 'Jl. A-C'),
    ],
    'B': [
      edge('bc', 'B', 'C', 1, 'Jl. B-C'),
      edge('bd', 'B', 'D', 4, 'Jl. B-D'),
    ],
    'C': disconnectGoal
        ? [edge('cd', 'C', 'D', 2, 'Jl. C-D')]
        : [
            edge('cd', 'C', 'D', 2, 'Jl. C-D'),
            edge('ce', 'C', 'E', 7, 'Jl. C-E'),
          ],
    'D': disconnectGoal ? [] : [edge('de', 'D', 'E', 3, 'Jl. D-E')],
    'E': [],
  };

  return RoadGraph(nodes: nodes, adjacency: adjacency);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Pengujian Algoritma Uniform Cost Search (UCS)', () {
    test('1. PriorityQueue Min-Heap mengeluarkan biaya terkecil lebih dulu', () {
      final pq = PriorityQueue<int>((a, b) => a.compareTo(b));
      pq.enqueue(15);
      pq.enqueue(3);
      pq.enqueue(9);
      pq.enqueue(1);

      expect(pq.dequeue(), 1);
      expect(pq.dequeue(), 3);
      expect(pq.dequeue(), 9);
      expect(pq.dequeue(), 15);
      expect(pq.isEmpty, isTrue);
    });

    test('2. Pencarian jalur UCS cocok dengan perhitungan manual pada graf kecil', () {
      final graph = buildManualVerificationGraph();
      const start = LocationModel(
        id: 'A',
        name: 'Start A',
        address: 'A',
        latitude: -6.120,
        longitude: 106.190,
      );
      const goal = LocationModel(
        id: 'E',
        name: 'Goal E',
        address: 'E',
        latitude: -6.121,
        longitude: 106.205,
      );

      final result = UniformCostSearch.run(
        graph: graph,
        startNodeId: 'A',
        goalNodeId: 'E',
        startLocation: start,
        endLocation: goal,
        metric: CostMetric.travelTime,
      );

      expect(result.isReachable, isTrue);
      expect(result.nodeIds, ['A', 'B', 'C', 'D', 'E']);
      expect(result.totalCost, closeTo(8.0, 1e-6));
      expect(result.edges.length, 4);

      // Verifikasi kontinuitas rekonstruksi jalur dan snapshot Priority Queue
      for (var i = 0; i < result.edges.length - 1; i++) {
        expect(result.edges[i].toId, result.edges[i + 1].fromId);
      }
      for (final step in result.steps) {
        for (var i = 0; i < step.queueSnapshot.length - 1; i++) {
          expect(
            step.queueSnapshot[i].cost,
            lessThanOrEqualTo(step.queueSnapshot[i + 1].cost),
          );
        }
      }
      expect(
        result.steps.last.distanceMapSnapshot['E'],
        closeTo(result.totalDistanceMeters, 1e-6),
      );
      expect(result.instructions.isNotEmpty, isTrue);
    });

    test('3. Pencarian jalur alternatif menghasilkan rute lain yang valid', () {
      final graph = buildManualVerificationGraph();
      const start = LocationModel(
        id: 'A',
        name: 'Start A',
        address: 'A',
        latitude: -6.120,
        longitude: 106.190,
      );
      const goal = LocationModel(
        id: 'E',
        name: 'Goal E',
        address: 'E',
        latitude: -6.121,
        longitude: 106.205,
      );

      final routes = UniformCostSearch.findRoutesWithAlternatives(
        graph: graph,
        startNodeId: 'A',
        goalNodeId: 'E',
        startLocation: start,
        endLocation: goal,
        maxRoutes: 3,
      );

      expect(routes.length, greaterThanOrEqualTo(2));
      expect(routes.first.isOptimal, isTrue);
      expect(routes.first.nodeIds, ['A', 'B', 'C', 'D', 'E']);
      expect(routes[1].nodeIds, isNot(equals(routes.first.nodeIds)));
      expect(routes[1].totalCost, greaterThanOrEqualTo(routes.first.totalCost));
    });

    test('4. Pengujian ketika tujuan tidak dapat dijangkau pada graf', () {
      final graph = buildManualVerificationGraph(disconnectGoal: true);
      const start = LocationModel(
        id: 'A',
        name: 'Start A',
        address: 'A',
        latitude: -6.120,
        longitude: 106.190,
      );
      const goal = LocationModel(
        id: 'E',
        name: 'Goal E',
        address: 'E',
        latitude: -6.121,
        longitude: 106.205,
      );

      final result = UniformCostSearch.run(
        graph: graph,
        startNodeId: 'A',
        goalNodeId: 'E',
        startLocation: start,
        endLocation: goal,
      );

      expect(result.isReachable, isFalse);
      expect(result.nodeIds, isEmpty);
      expect(result.statusText, 'Tujuan Tidak Dapat Dijangkau');
    });

    test('5. Integrasi graf OpenStreetMap Kota Serang (UNIBA -> Rumah Kost Betah & UNPAM)', () async {
      final mapService = MapService();
      final serangGraph = await mapService.loadBundledSerangGraph();

      expect(serangGraph.nodes.length, greaterThan(50));
      expect(serangGraph.allEdges.length, greaterThan(100));

      final provider = NavigationProvider(mapService: mapService);
      await provider.initialize();

      final active = provider.activeRoute;
      expect(active, isNotNull);
      expect(active!.isReachable, isTrue);
      expect(provider.routes.length, greaterThanOrEqualTo(3));
      expect(active.endLocation.name, 'Rumah Kost Betah');
      expect(active.polylinePoints.length, greaterThan(4));
      expect(active.totalDistanceMeters, greaterThan(100));
      expect(active.estimatedMinutes, greaterThan(0.2));
      expect(active.instructions.length, greaterThanOrEqualTo(2));

      // Uji rute UNIBA menuju Kosan Depan UNPAM juga tetap berjalan
      final kosUnpam = LocationService.presetSerangLocations()
          .firstWhere((loc) => loc.id == 'kosan_depan_unpam');
      provider.setEndLocation(kosUnpam, recalculate: false);
      await provider.calculateRoute(saveToHistory: false);

      expect(provider.activeRoute!.isReachable, isTrue);
      expect(
        provider.activeRoute!.totalDistanceMeters,
        greaterThan(active.totalDistanceMeters),
      );

      // Uji perubahan lokasi tujuan (edit koordinat kosan)
      provider.updateGoalCoordinates(
        latitude: -6.120325,
        longitude: 106.201793,
        name: 'Kosan Kalodran Baru',
      );
      expect(provider.endLocation.name, 'Kosan Kalodran Baru');
      expect(provider.activeRoute!.isReachable, isTrue);
    });

    test('8. Validasi pergerakan motor sesuai urutan node UCS, jarak ruas, & Play/Pause/Reset',
        () async {
      final mapService = MapService();
      final provider = NavigationProvider(mapService: mapService);
      await provider.initialize();

      final route = provider.activeRoute!;
      expect(route.edges, isNotEmpty);

      // Pastikan total jarak sama persis dengan penjumlahan seluruh bobot edge UCS
      final edgeSum = route.edges.fold<double>(
        0.0,
        (sum, edge) => sum + edge.distanceMeters,
      );
      expect(route.totalDistanceMeters, closeTo(edgeSum, 1e-6));

      // Evaluasi posisi motor di awal (0.0), tengah (0.5), dan akhir (1.0)
      final startMotion = RouteMotionCalculator.evaluate(route: route, progress: 0.0);
      final midMotion = RouteMotionCalculator.evaluate(route: route, progress: 0.5);
      final endMotion = RouteMotionCalculator.evaluate(route: route, progress: 1.0);

      expect(startMotion.position, equals(route.edges.first.geometry.first));
      expect(startMotion.traveledMeters, closeTo(0.0, 1e-6));
      expect(startMotion.remainingMeters, closeTo(route.totalDistanceMeters, 1e-6));

      expect(midMotion.traveledMeters, closeTo(route.totalDistanceMeters * 0.5, 1e-6));
      expect(midMotion.remainingMeters, closeTo(route.totalDistanceMeters * 0.5, 1e-6));
      expect(midMotion.currentEdge, isNotNull);

      expect(endMotion.position, equals(route.edges.last.geometry.last));
      expect(endMotion.traveledMeters, closeTo(route.totalDistanceMeters, 1e-6));
      expect(endMotion.remainingMeters, closeTo(0.0, 1e-6));

      // Uji kontrol Play -> Pause -> Resume -> Reset
      expect(provider.rideStatus, RideNavigationStatus.ready);
      provider.startRideNavigation();
      expect(provider.rideStatus, RideNavigationStatus.navigating);

      provider.pauseRideNavigation();
      expect(provider.rideStatus, RideNavigationStatus.paused);

      provider.resumeRideNavigation();
      expect(provider.rideStatus, RideNavigationStatus.navigating);

      provider.resetRideNavigation();
      expect(provider.rideStatus, RideNavigationStatus.ready);
      expect(provider.rideProgress, 0.0);
    });
  });

  group('Pengujian Tampilan Responsif & Navigasi JalurKita', () {
    testWidgets('6. Tampilan Desktop (1440x900) dan perpindahan halaman berjalan mulus',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final provider = NavigationProvider(enableNetworkTiles: false);
      await tester.runAsync(() => provider.initialize());

      await tester.pumpWidget(JalurKitaApp(provider: provider));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('JalurKita'), findsWidgets);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Graf UCS'), findsOneWidget);
      expect(find.text('Mulai Simulasi'), findsOneWidget);
      expect(find.text('Semua Jalur'), findsOneWidget);
      expect(find.text('Kartu Ringkasan Hasil'), findsOneWidget);
      expect(find.text('TERCEPAT'), findsOneWidget);
      expect(find.text('TERPENDEK'), findsOneWidget);
      expect(find.text('Alasan Pemilihan Rute UCS & Kondisi Lalu Lintas'),
          findsOneWidget);
      expect(find.textContaining('Perhitungan Jarak Setiap Ruas Jalan'),
          findsOneWidget);

      // Pindah ke halaman Graf UCS dan uji mode layout terstruktur, geografis, serta panel Priority Queue
      await tester.tap(find.text('Graf UCS'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Mulai Simulasi'), findsOneWidget);
      expect(find.text('Langkah Berikutnya'), findsOneWidget);
      expect(find.text('Panel Priority Queue'), findsOneWidget);
      expect(find.text('Distances (Nilai g(n)):'), findsOneWidget);
      expect(find.text('Diagram Denah Dashboard'), findsOneWidget);
      expect(find.text('Koordinat Peta OSM'), findsOneWidget);
      expect(find.text('Tampilkan g(n)'), findsOneWidget);
      expect(find.text('Bobot Edge'), findsOneWidget);
      expect(find.textContaining('Verifikasi Σ Bobot Edge'), findsOneWidget);

      await tester.ensureVisible(find.text('Koordinat Peta OSM'));
      await tester.tap(find.text('Koordinat Peta OSM'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Diagram Denah Dashboard'));
      await tester.tap(find.text('Diagram Denah Dashboard'));
      await tester.pump(const Duration(milliseconds: 250));

      // Pindah ke Simulasi Algoritma
      await tester.tap(find.text('Simulasi Algoritma'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Uji Verifikasi Graf Kecil'), findsOneWidget);

      // Pindah ke Riwayat Perjalanan
      await tester.tap(find.text('Riwayat Perjalanan'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Lokasi Favorit Tersimpan'), findsOneWidget);

      // Pindah ke Tentang Aplikasi
      await tester.tap(find.text('Tentang Aplikasi'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Tahapan Algoritma Uniform Cost Search'),
          findsOneWidget);
    });

    testWidgets('7. Tampilan Mobile (390x844) tampil responsif tanpa error overflow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final provider = NavigationProvider(enableNetworkTiles: false);
      await tester.runAsync(() => provider.initialize());

      await tester.pumpWidget(JalurKitaApp(provider: provider));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Graf UCS'), findsOneWidget);

      await tester.tap(find.text('Graf UCS'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Mulai Simulasi'), findsOneWidget);
      expect(find.text('Panel Priority Queue'), findsOneWidget);
    });
  });

  group('Pengujian Integrasi Google Routes API ke Graf UCS', () {
    test('9. Respons Google Routes API TRAFFIC_AWARE membentuk graf UCS & memilih biaya terendah',
        () async {
      final mockResponse = {
        'routes': [
          {
            'distanceMeters': 900,
            'duration': '240s',
            'staticDuration': '120s', // Macet berat: rasio lalu lintas 2.0x -> 4.0 menit
            'legs': [
              {
                'steps': [
                  {
                    'distanceMeters': 450,
                    'staticDuration': '60s',
                    'endLocation': {
                      'latLng': {'latitude': -6.1200, 'longitude': 106.1925}
                    },
                    'navigationInstruction': {
                      'instructions': 'Jl. Raya Serang Padat'
                    },
                  },
                  {
                    'distanceMeters': 450,
                    'staticDuration': '60s',
                    'endLocation': {
                      'latLng': {'latitude': -6.1191356, 'longitude': 106.1939924}
                    },
                    'navigationInstruction': {
                      'instructions': 'Jl. Masuk Kost Betah'
                    },
                  },
                ]
              }
            ]
          },
          {
            'distanceMeters': 1050,
            'duration': '150s',
            'staticDuration': '150s', // Lancar: rasio 1.0x -> 2.5 menit (lebih cepat!)
            'legs': [
              {
                'steps': [
                  {
                    'distanceMeters': 520,
                    'staticDuration': '75s',
                    'endLocation': {
                      'latLng': {'latitude': -6.1195, 'longitude': 106.1922}
                    },
                    'navigationInstruction': {
                      'instructions': 'Jl. Alternatif Lancar'
                    },
                  },
                  {
                    'distanceMeters': 530,
                    'staticDuration': '75s',
                    'endLocation': {
                      'latLng': {'latitude': -6.1191356, 'longitude': 106.1939924}
                    },
                    'navigationInstruction': {
                      'instructions': 'Gang Penghubung Kost Betah'
                    },
                  },
                ]
              }
            ]
          }
        ]
      };

      final client = MockClient((request) async {
        expect(request.url.toString(), contains('computeRoutes'));
        return http.Response(jsonEncode(mockResponse), 200);
      });

      final googleService = GoogleRoutesService(httpClient: client);
      final start = LocationService.defaultStartLocation();
      final end = LocationService.defaultGoalLocation();

      final payload = await googleService.fetchRoutesAsUcsGraph(
        apiKey: 'TEST_KEY_MOCK',
        start: start,
        end: end,
      );

      expect(payload.trafficSummary.isLiveApi, isTrue);
      expect(payload.graph.nodes.length, greaterThanOrEqualTo(4));

      final routes = const RoutingService().calculateRoutes(
        graph: payload.graph,
        start: start.copyWith(snappedNodeId: payload.startNodeId),
        end: end.copyWith(snappedNodeId: payload.goalNodeId),
        metric: CostMetric.travelTime,
        maxAlternatives: 3,
      );

      expect(routes.length, greaterThanOrEqualTo(2));
      expect(routes.first.isOptimal, isTrue);
      // UCS memilih jalur kedua karena estimasi waktu (2.5 mnt) < jalur macet (4.0 mnt)
      expect(routes.first.estimatedMinutes, closeTo(2.5, 0.05));
      expect(routes.first.selectionReason, contains('Dipilih UCS'));
      expect(routes[1].selectionReason, contains('Tidak dipilih sebagai jalur utama'));
    });
  });
}
