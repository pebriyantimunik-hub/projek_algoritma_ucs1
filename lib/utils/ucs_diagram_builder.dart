import 'dart:collection';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/location_model.dart';
import '../models/route_model.dart';

/// Hasil penyederhanaan topologi rute Dashboard menjadi graf UCS bersih
/// bergaya diagram akademik (Node A, B, C, ..., Goal dengan bobot jarak nyata).
class UcsDiagramBundle {
  const UcsDiagramBundle({
    required this.diagramGraph,
    required this.diagramRoute,
    required this.nodeCodes,
    required this.orderedNodeIds,
  });

  final RoadGraph diagramGraph;
  final RouteModel diagramRoute;

  /// Pemetaan ID simpul asli -> kode singkat huruf (A, B, C, ..., G).
  final Map<String, String> nodeCodes;

  /// Urutan deterministik seluruh simpul untuk panel Distances (A, B, C, ...).
  final List<String> orderedNodeIds;
}

/// Membangun graf topologi ringkas dan terstruktur langsung dari rute Dashboard
/// (Rute Utama + Jalur Alternatif) tanpa mengubah bobot jarak maupun hasil UCS.
class UcsDiagramBuilder {
  const UcsDiagramBuilder._();

  static UcsDiagramBundle? buildFromDashboardRoutes({
    required RoadGraph fullGraph,
    required List<RouteModel> dashboardRoutes,
    required LocationModel startLocation,
    required LocationModel endLocation,
    required CostMetric metric,
    required double speedMultiplier,
  }) {
    final validRoutes =
        dashboardRoutes.where((r) => r.isReachable && r.edges.isNotEmpty).toList();
    if (validRoutes.isEmpty) return null;

    final startId = validRoutes.first.nodeIds.first;
    final goalId = validRoutes.first.nodeIds.last;

    // 1. Hitung jumlah rute yang melewati setiap simpul untuk menemukan titik cabang/temu.
    final nodeRouteFreq = <String, int>{};
    for (final route in validRoutes) {
      for (final nid in route.nodeIds.toSet()) {
        nodeRouteFreq[nid] = (nodeRouteFreq[nid] ?? 0) + 1;
      }
    }

    // 2. Kontraksi setiap rute pada perubahan nama jalan atau persimpangan cabang antar rute.
    final keptNodes = <String, GraphNode>{};
    final edgeMap = <String, GraphEdge>{};

    void ensureNode(String id) {
      if (!keptNodes.containsKey(id) && fullGraph.nodes.containsKey(id)) {
        keptNodes[id] = fullGraph.nodes[id]!;
      }
    }

    ensureNode(startId);
    ensureNode(goalId);

    for (final route in validRoutes) {
      var segFromId = route.edges.first.fromId;
      ensureNode(segFromId);

      double segDist = 0.0;
      double segMinutes = 0.0;
      var currentStreet = route.edges.first.streetName;
      final segPoints = <dynamic>[];
      var edgeCounter = 0;

      for (var i = 0; i < route.edges.length; i++) {
        final edge = route.edges[i];
        segDist += edge.distanceMeters;
        segMinutes += edge.estimatedMinutes;
        segPoints.addAll(edge.geometry);

        final isLastEdge = i == route.edges.length - 1;
        final nextNodeId = edge.toId;
        final isBranchOrMerge = (nodeRouteFreq[nextNodeId] ?? 0) > 1;
        final nextStreetChanges =
            !isLastEdge && route.edges[i + 1].streetName != currentStreet;

        // Pertahankan simpul jika merupakan tujuan, titik cabang antar-rute,
        // atau pergantian nama jalan utama dengan panjang segmen cukup berarti (>= 30 m).
        final shouldSplit = isLastEdge ||
            isBranchOrMerge ||
            (nextStreetChanges && segDist >= 30.0);

        if (shouldSplit && nextNodeId != segFromId) {
          ensureNode(nextNodeId);
          final key = '${segFromId}_to_$nextNodeId';
          final existing = edgeMap[key];
          if (existing == null || segDist < existing.distanceMeters) {
            edgeMap[key] = GraphEdge(
              id: 'diag_${route.id}_${edgeCounter++}_$key',
              fromId: segFromId,
              toId: nextNodeId,
              streetName: currentStreet,
              highwayType: edge.highwayType,
              distanceMeters: segDist,
              estimatedMinutes: segMinutes,
              geometry: [
                keptNodes[segFromId]!.latLng,
                keptNodes[nextNodeId]!.latLng,
              ],
              isOneWay: true,
            );
          }

          segFromId = nextNodeId;
          segDist = 0.0;
          segMinutes = 0.0;
          segPoints.clear();
          if (!isLastEdge) {
            currentStreet = route.edges[i + 1].streetName;
          }
        }
      }
    }

    // 3. Beri kode huruf bersih (A = Start, B, C, ..., terakhir = Goal) sesuai urutan BFS.
    final adjacency = <String, List<GraphEdge>>{
      for (final id in keptNodes.keys) id: <GraphEdge>[],
    };
    for (final edge in edgeMap.values) {
      adjacency[edge.fromId]?.add(edge);
    }

    final bfsOrder = <String>[];
    final visitedBfs = <String>{startId};
    final q = Queue<String>()..add(startId);
    while (q.isNotEmpty) {
      final u = q.removeFirst();
      if (u != goalId) bfsOrder.add(u);
      final nbrs = List<GraphEdge>.from(adjacency[u] ?? const <GraphEdge>[])
        ..sort((a, b) {
          final latA = keptNodes[a.toId]?.latitude ?? 0;
          final latB = keptNodes[b.toId]?.latitude ?? 0;
          return latB.compareTo(latA);
        });
      for (final edge in nbrs) {
        if (visitedBfs.add(edge.toId)) {
          q.add(edge.toId);
        }
      }
    }
    for (final id in keptNodes.keys) {
      if (id != goalId && !bfsOrder.contains(id)) {
        bfsOrder.add(id);
      }
    }
    if (keptNodes.containsKey(goalId)) {
      bfsOrder.add(goalId);
    }

    final nodeCodes = <String, String>{};
    for (var i = 0; i < bfsOrder.length; i++) {
      final code = i < 26
          ? String.fromCharCode(65 + i)
          : 'N${i + 1}';
      nodeCodes[bfsOrder[i]] = code;
    }

    final labeledNodes = <String, GraphNode>{
      for (final id in bfsOrder)
        id: keptNodes[id]!.copyWith(
          label: id == startId
              ? '${nodeCodes[id]} (${startLocation.name.split('(').first.trim()})'
              : (id == goalId
                  ? '${nodeCodes[id]} (${endLocation.name})'
                  : '${nodeCodes[id]} (${keptNodes[id]!.streetHint})'),
        ),
    };

    final diagramGraph = RoadGraph(
      nodes: labeledNodes,
      adjacency: adjacency,
      sourceDescription: 'Denah Graf Rute Dashboard (OpenStreetMap Kota Serang)',
    );

    final diagramRoute = UniformCostSearch.run(
      graph: diagramGraph,
      startNodeId: startId,
      goalNodeId: goalId,
      startLocation: startLocation,
      endLocation: endLocation,
      metric: metric,
      speedMultiplier: speedMultiplier,
      routeTitle: 'Diagram UCS Denah Dashboard',
    );

    return UcsDiagramBundle(
      diagramGraph: diagramGraph,
      diagramRoute: diagramRoute,
      nodeCodes: nodeCodes,
      orderedNodeIds: bfsOrder,
    );
  }
}
