import 'package:latlong2/latlong.dart';

import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/location_model.dart';
import '../models/route_model.dart';
import '../utils/helpers.dart';
import 'priority_queue.dart';

/// Representasi Graf Berbobot (Weighted Graph) untuk jaringan jalan.
///
/// - [nodes]: daftar seluruh simpul persimpangan/titik jalan berdasarkan ID.
/// - [adjacency]: daftar sisi (edge) keluar dari setiap simpul.
class RoadGraph {
  RoadGraph({
    required Map<String, GraphNode> nodes,
    required Map<String, List<GraphEdge>> adjacency,
    this.sourceDescription = 'OpenStreetMap Kota Serang',
  })  : nodes = Map.unmodifiable(nodes),
        adjacency = Map.unmodifiable(
          adjacency.map((k, v) => MapEntry(k, List<GraphEdge>.unmodifiable(v))),
        );

  final Map<String, GraphNode> nodes;
  final Map<String, List<GraphEdge>> adjacency;
  final String sourceDescription;

  /// Mengembalikan daftar seluruh edge unik dalam graf.
  List<GraphEdge> get allEdges {
    final list = <GraphEdge>[];
    for (final edges in adjacency.values) {
      list.addAll(edges);
    }
    return list;
  }

  /// Mencari ID simpul terdekat dari sebuah titik koordinat [target].
  String? findNearestNodeId(LatLng target) {
    final list = findNearestNodeIds(target, limit: 1);
    return list.isEmpty ? null : list.first;
  }

  /// Mengembalikan hingga [limit] simpul terdekat yang diurutkan dari jarak terdekat.
  List<String> findNearestNodeIds(LatLng target, {int limit = 6}) {
    if (nodes.isEmpty) return const [];
    final scored = <MapEntry<String, double>>[];
    for (final node in nodes.values) {
      final d = AppHelpers.haversineDistanceMeters(target, node.latLng);
      scored.add(MapEntry(node.id, d));
    }
    scored.sort((a, b) => a.value.compareTo(b.value));
    return scored.take(limit).map((e) => e.key).toList();
  }
}

/// Elemen internal yang dimasukkan ke dalam Priority Queue selama proses UCS.
class _QueueItem {
  const _QueueItem({
    required this.nodeId,
    required this.cumulativeCost,
  });

  final String nodeId;
  final double cumulativeCost;
}

/// Implementasi nyata algoritma **Uniform Cost Search (UCS)** menggunakan Dart.
///
/// Uniform Cost Search mencari jalur dengan total biaya kumulatif [g(n)]
/// paling kecil dari simpul awal menuju simpul tujuan pada graf berbobot
/// dengan biaya non-negatif.
class UniformCostSearch {
  const UniformCostSearch._();

  /// Menjalankan algoritma Uniform Cost Search pada [graph] dari [startNodeId]
  /// menuju [goalNodeId].
  ///
  /// Parameter opsional:
  /// - [metric]: menentukan apakah bobot biaya menggunakan waktu tempuh motor atau jarak.
  /// - [speedMultiplier]: faktor simulasi kecepatan berkendara motor (default 1.0).
  /// - [edgeCostMultipliers]: penalti khusus pada edge tertentu untuk mencari rute alternatif.
  /// - [excludedEdgeIds]: sisi yang dikecualikan sementara saat pencarian alternatif.
  static RouteModel run({
    required RoadGraph graph,
    required String startNodeId,
    required String goalNodeId,
    required LocationModel startLocation,
    required LocationModel endLocation,
    CostMetric metric = CostMetric.travelTime,
    double speedMultiplier = 1.0,
    Map<String, double> edgeCostMultipliers = const {},
    Set<String> excludedEdgeIds = const {},
    String routeTitle = 'Rute Optimal UCS',
    bool markAsOptimal = true,
  }) {
    final stopwatch = Stopwatch()..start();

    // Validasi keberadaan node awal dan tujuan di dalam graf.
    if (!graph.nodes.containsKey(startNodeId) ||
        !graph.nodes.containsKey(goalNodeId)) {
      stopwatch.stop();
      return _unreachableRoute(
        title: routeTitle,
        startLocation: startLocation,
        endLocation: endLocation,
        metric: metric,
        steps: const [],
        checkedCount: 0,
        visitedCount: 0,
        executionMicros: stopwatch.elapsedMicroseconds,
        reason: 'Simpul awal atau tujuan tidak ditemukan di dalam graf.',
      );
    }

    // Struktur Data Wajib UCS:
    // 1. Priority Queue / Min Heap berdasarkan total biaya terkecil.
    final PriorityQueue<_QueueItem> priorityQueue = PriorityQueue<_QueueItem>(
      (a, b) {
        final cmp = a.cumulativeCost.compareTo(b.cumulativeCost);
        if (cmp != 0) return cmp;
        return a.nodeId.compareTo(b.nodeId);
      },
    );

    // 2. Visited Set untuk menandai node yang biaya terpendeknya sudah final.
    final Set<String> visited = <String>{};

    // 3. Cost Map untuk menyimpan biaya kumulatif termurah sementara tiap node,
    // serta Distance Map untuk melacak akumulasi jarak (meter) dari Start.
    final Map<String, double> costMap = <String, double>{};
    final Map<String, double> distanceMap = <String, double>{};

    // 4. Parent Map untuk merekonstruksi jalur dari tujuan kembali ke awal.
    final Map<String, String?> parentMap = <String, String?>{};
    final Map<String, GraphEdge> parentEdgeMap = <String, GraphEdge>{};

    // Daftar riwayat langkah untuk visualisasi graf UCS dan tabel perhitungan.
    final List<UcsStepRecord> steps = <UcsStepRecord>[];
    final Set<String> rejectedNodes = <String>{};
    var stepCounter = 0;
    var checkedCount = 0;

    // Helper lokal untuk membentuk daftar Priority Queue terurut berdasarkan g(n) terkecil.
    List<PriorityQueueEntryRecord> buildQueueSnapshot() {
      final seen = <String>{};
      final list = <PriorityQueueEntryRecord>[];
      for (final item in priorityQueue.toSortedList()) {
        if (visited.contains(item.nodeId) || !seen.add(item.nodeId)) continue;
        final node = graph.nodes[item.nodeId];
        list.add(
          PriorityQueueEntryRecord(
            nodeId: item.nodeId,
            nodeLabel: node?.label ?? item.nodeId,
            streetHint: node?.streetHint ?? '',
            cost: costMap[item.nodeId] ?? item.cumulativeCost,
            distanceMeters: distanceMap[item.nodeId] ?? 0.0,
            parentId: parentMap[item.nodeId],
          ),
        );
      }
      return list;
    }

    // TAHAP 1: Masukkan node awal ke dalam priority queue dengan biaya 0.
    costMap[startNodeId] = 0.0;
    distanceMap[startNodeId] = 0.0;
    parentMap[startNodeId] = null;
    priorityQueue.enqueue(
      _QueueItem(nodeId: startNodeId, cumulativeCost: 0.0),
    );

    bool goalFound = false;

    // TAHAP 8: Ulangi sampai tujuan ditemukan atau priority queue kosong.
    while (priorityQueue.isNotEmpty) {
      // TAHAP 2: Ambil node dengan total biaya kumulatif terkecil dari min-heap.
      final current = priorityQueue.dequeue();
      final currentId = current.nodeId;

      // Abaikan entri usang di queue jika sudah ada biaya lebih murah / sudah visited.
      if (visited.contains(currentId)) {
        continue;
      }

      checkedCount++;
      stepCounter++;
      final currentNode = graph.nodes[currentId]!;
      final parentId = parentMap[currentId];
      final parentLabel =
          parentId == null ? '-' : (graph.nodes[parentId]?.label ?? parentId);

      // TAHAP 3: Periksa apakah node yang diambil merupakan tujuan.
      if (currentId == goalNodeId) {
        visited.add(currentId);
        goalFound = true;
        final goalDist = distanceMap[currentId] ?? 0.0;
        final queueSnap = buildQueueSnapshot();

        steps.add(
          UcsStepRecord(
            stepNumber: stepCounter,
            nodeId: currentId,
            nodeLabel: currentNode.label,
            cost: current.cumulativeCost,
            distanceMeters: goalDist,
            parentId: parentId,
            parentLabel: parentLabel,
            status: 'Tujuan Ditemukan',
            explanation:
                'Node tujuan "${currentNode.label}" dikeluarkan dari Priority Queue '
                'dengan biaya minimum g(Goal) = ${AppHelpers.formatCost(current.cumulativeCost)} '
                '(${AppHelpers.formatDistance(goalDist)}). Jalur optimal direkonstruksi.',
            activeEdgeId: parentEdgeMap[currentId]?.id,
            visitedNodeIds: Set<String>.from(visited),
            frontierNodeIds: queueSnap.map((e) => e.nodeId).toSet(),
            rejectedNodeIds: Set<String>.from(rejectedNodes),
            costMapSnapshot: Map<String, double>.from(costMap),
            distanceMapSnapshot: Map<String, double>.from(distanceMap),
            queueSnapshot: queueSnap,
          ),
        );
        break;
      }

      // Tandai node telah dikunjungi (biaya terpendek ke node ini sudah optimal).
      visited.add(currentId);
      final currentDist = distanceMap[currentId] ?? 0.0;
      final relaxedList = <String>[];

      // TAHAP 4: Jika bukan tujuan, periksa seluruh node tetangga.
      final neighbors = graph.adjacency[currentId] ?? const <GraphEdge>[];
      for (final edge in neighbors) {
        if (excludedEdgeIds.contains(edge.id)) continue;
        final neighborId = edge.toId;

        if (visited.contains(neighborId)) continue;

        // TAHAP 5: Hitung biaya kumulatif baru dari node awal melalui currentId.
        final baseEdgeCost = edge.costFor(
          metric,
          speedMultiplier: speedMultiplier,
        );
        final penalty = edgeCostMultipliers[edge.id] ?? 1.0;
        final newCost = current.cumulativeCost + (baseEdgeCost * penalty);
        final newDist = currentDist + edge.distanceMeters;

        final oldCost = costMap[neighborId];

        // TAHAP 6: Perbarui biaya jika tetangga belum punya biaya atau ditemukan jalur lebih murah.
        if (oldCost == null || newCost < oldCost) {
          if (oldCost != null) {
            final nLabel = graph.nodes[neighborId]?.label.split(' ').first ?? neighborId;
            relaxedList.add(
              '$nLabel diperbarui: ${AppHelpers.formatCost(oldCost)} → ${AppHelpers.formatCost(newCost)}',
            );
          }
          costMap[neighborId] = newCost;
          distanceMap[neighborId] = newDist;

          // TAHAP 7: Simpan parent untuk proses rekonstruksi jalur optimal.
          parentMap[neighborId] = currentId;
          parentEdgeMap[neighborId] = edge;

          priorityQueue.enqueue(
            _QueueItem(nodeId: neighborId, cumulativeCost: newCost),
          );
        } else {
          // Catat node tetangga yang memiliki jalur lain namun biayanya tidak lebih baik.
          rejectedNodes.add(neighborId);
        }
      }

      // Rekam snapshot Priority Queue aktif setelah tetangga dievaluasi.
      final queueSnap = buildQueueSnapshot();
      final activeFrontierIds = queueSnap.map((e) => e.nodeId).toSet();

      steps.add(
        UcsStepRecord(
          stepNumber: stepCounter,
          nodeId: currentId,
          nodeLabel: currentNode.label,
          cost: current.cumulativeCost,
          distanceMeters: currentDist,
          parentId: parentId,
          parentLabel: parentLabel,
          status: 'Diperiksa',
          explanation:
              'Mengambil node "${currentNode.label}" dari Priority Queue dengan '
              'g(n) = ${AppHelpers.formatCost(current.cumulativeCost)} '
              '(${AppHelpers.formatDistance(currentDist)}) dan mengevaluasi '
              '${neighbors.length} tetangganya.'
              '${relaxedList.isEmpty ? '' : ' Pembaruan jalur lebih murah: ${relaxedList.join('; ')}.'}',
          activeEdgeId: parentEdgeMap[currentId]?.id,
          visitedNodeIds: Set<String>.from(visited),
          frontierNodeIds: activeFrontierIds,
          rejectedNodeIds: Set<String>.from(rejectedNodes),
          costMapSnapshot: Map<String, double>.from(costMap),
          distanceMapSnapshot: Map<String, double>.from(distanceMap),
          queueSnapshot: queueSnap,
          relaxedMessages: relaxedList,
        ),
      );
    }

    stopwatch.stop();

    if (!goalFound) {
      return _unreachableRoute(
        title: routeTitle,
        startLocation: startLocation,
        endLocation: endLocation,
        metric: metric,
        steps: steps,
        checkedCount: checkedCount,
        visitedCount: visited.length,
        executionMicros: stopwatch.elapsedMicroseconds,
        reason:
            'Tidak ada jalur yang dapat menghubungkan titik awal ke tujuan pada graf ini.',
      );
    }

    // TAHAP 9: Rekonstruksi jalur optimal dari node tujuan menuju node awal.
    final List<String> pathNodeIds = <String>[];
    final List<GraphEdge> pathEdges = <GraphEdge>[];
    String? cursor = goalNodeId;

    while (cursor != null) {
      pathNodeIds.add(cursor);
      final edge = parentEdgeMap[cursor];
      if (edge != null) {
        pathEdges.add(edge);
      }
      cursor = parentMap[cursor];
    }

    final orderedNodeIds = pathNodeIds.reversed.toList();
    final orderedEdges = pathEdges.reversed.toList();

    // Gabungkan geometri jalan asli OpenStreetMap pada setiap edge menjadi polyline utuh.
    final List<LatLng> polylinePoints = _buildPolylinePoints(
      graph: graph,
      orderedNodeIds: orderedNodeIds,
      orderedEdges: orderedEdges,
      startLocation: startLocation,
      endLocation: endLocation,
    );

    // Hitung total jarak nyata (meter) dan estimasi waktu tempuh motor (menit).
    double totalDistanceMeters = 0.0;
    double totalMinutes = 0.0;
    for (final edge in orderedEdges) {
      totalDistanceMeters += edge.distanceMeters;
      final safeSpeed = speedMultiplier <= 0 ? 1.0 : speedMultiplier;
      totalMinutes += edge.estimatedMinutes / safeSpeed;
    }

    // Tambahkan langkah akhir berstatus Dikunjungi pada tabel jika perlu ringkasan.
    final optimalNodeSet = orderedNodeIds.toSet();
    final finalSteps = steps.map((step) {
      if (step.status == 'Tujuan Ditemukan') {
        return step;
      }
      if (optimalNodeSet.contains(step.nodeId) && step.stepNumber > 1) {
        return UcsStepRecord(
          stepNumber: step.stepNumber,
          nodeId: step.nodeId,
          nodeLabel: step.nodeLabel,
          cost: step.cost,
          distanceMeters: step.distanceMeters,
          parentId: step.parentId,
          parentLabel: step.parentLabel,
          status: 'Dikunjungi (Jalur Optimal)',
          explanation: step.explanation,
          activeEdgeId: step.activeEdgeId,
          visitedNodeIds: step.visitedNodeIds,
          frontierNodeIds: step.frontierNodeIds,
          rejectedNodeIds: step.rejectedNodeIds,
          costMapSnapshot: step.costMapSnapshot,
          distanceMapSnapshot: step.distanceMapSnapshot,
          queueSnapshot: step.queueSnapshot,
          relaxedMessages: step.relaxedMessages,
        );
      }
      return step;
    }).toList();

    final instructions = _generateInstructionsFromEdges(
      orderedEdges: orderedEdges,
      startLocation: startLocation,
      endLocation: endLocation,
      speedMultiplier: speedMultiplier,
    );

    return RouteModel(
      id: '${routeTitle.toLowerCase().replaceAll(' ', '_')}_${DateTime.now().microsecondsSinceEpoch}',
      title: routeTitle,
      nodeIds: orderedNodeIds,
      edges: orderedEdges,
      polylinePoints: polylinePoints,
      totalDistanceMeters: totalDistanceMeters,
      estimatedMinutes: totalMinutes,
      totalCost: costMap[goalNodeId] ?? 0.0,
      nodesCheckedCount: checkedCount,
      nodesVisitedCount: visited.length,
      isOptimal: markAsOptimal,
      isReachable: true,
      statusText: markAsOptimal
          ? 'Jalur Optimal Ditemukan (UCS)'
          : 'Jalur Alternatif (UCS)',
      costMetric: metric,
      instructions: instructions,
      steps: finalSteps,
      searchedAt: DateTime.now(),
      startLocation: startLocation,
      endLocation: endLocation,
      executionMicros: stopwatch.elapsedMicroseconds,
    );
  }

  /// Mencari hingga [maxRoutes] jalur berbeda (rute utama + rute alternatif nyata)
  /// dengan kombinasi penalti segmen kumulatif dan pengecualian ruas tunggal (gaya Yen K-Shortest),
  /// sehingga setiap alternatif tetap dihitung murni oleh algoritma UCS pada graf jalan nyata.
  static List<RouteModel> findRoutesWithAlternatives({
    required RoadGraph graph,
    required String startNodeId,
    required String goalNodeId,
    required LocationModel startLocation,
    required LocationModel endLocation,
    CostMetric metric = CostMetric.travelTime,
    double speedMultiplier = 1.0,
    int maxRoutes = 3,
  }) {
    final primary = run(
      graph: graph,
      startNodeId: startNodeId,
      goalNodeId: goalNodeId,
      startLocation: startLocation,
      endLocation: endLocation,
      metric: metric,
      speedMultiplier: speedMultiplier,
      routeTitle: 'Rute Utama (Optimal UCS)',
      markAsOptimal: true,
    );

    if (!primary.isReachable || maxRoutes <= 1) {
      return [primary];
    }

    final seenSignatures = <String>{primary.nodeIds.join('->')};
    final candidateAlternatives = <RouteModel>[];

    RouteModel withTrueCost(RouteModel alt) {
      double trueCost = 0.0;
      for (final edge in alt.edges) {
        trueCost += edge.costFor(metric, speedMultiplier: speedMultiplier);
      }
      return RouteModel(
        id: alt.id,
        title: alt.title,
        nodeIds: alt.nodeIds,
        edges: alt.edges,
        polylinePoints: alt.polylinePoints,
        totalDistanceMeters: alt.totalDistanceMeters,
        estimatedMinutes: alt.estimatedMinutes,
        totalCost: trueCost,
        nodesCheckedCount: alt.nodesCheckedCount,
        nodesVisitedCount: alt.nodesVisitedCount,
        isOptimal: false,
        isReachable: true,
        statusText: alt.statusText,
        costMetric: metric,
        instructions: alt.instructions,
        steps: alt.steps,
        searchedAt: alt.searchedAt,
        startLocation: startLocation,
        endLocation: endLocation,
        executionMicros: alt.executionMicros,
      );
    }

    // 1. Penalti bertahap pada koridor rute sebelumnya untuk menemukan cabang berbeda.
    final penalizedEdges = <String, double>{};
    var referenceRoute = primary;
    for (var attempt = 1; attempt <= maxRoutes * 3; attempt++) {
      if (referenceRoute.edges.length >= 3) {
        final startIdx = (referenceRoute.edges.length * 0.15).floor().clamp(0, referenceRoute.edges.length - 1);
        final endIdx = (referenceRoute.edges.length * 0.85).ceil().clamp(startIdx + 1, referenceRoute.edges.length);
        for (var i = startIdx; i < endIdx; i++) {
          final edgeId = referenceRoute.edges[i].id;
          penalizedEdges[edgeId] = (penalizedEdges[edgeId] ?? 1.0) * 3.2;
        }
      } else {
        for (final edge in referenceRoute.edges) {
          penalizedEdges[edge.id] = (penalizedEdges[edge.id] ?? 1.0) * 3.5;
        }
      }

      final alt = run(
        graph: graph,
        startNodeId: startNodeId,
        goalNodeId: goalNodeId,
        startLocation: startLocation,
        endLocation: endLocation,
        metric: metric,
        speedMultiplier: speedMultiplier,
        edgeCostMultipliers: penalizedEdges,
        routeTitle: 'Kandidat Alternatif',
        markAsOptimal: false,
      );

      if (!alt.isReachable) break;
      final sig = alt.nodeIds.join('->');
      if (seenSignatures.add(sig)) {
        final evaluated = withTrueCost(alt);
        candidateAlternatives.add(evaluated);
        referenceRoute = evaluated;
      }
    }

    // 2. Sapuan pengecualian ruas tunggal pada rute utama (menemukan jalan sejajar/gang alternatif).
    final sweepTargets = <GraphEdge>[
      ...primary.edges,
      if (candidateAlternatives.isNotEmpty) ...candidateAlternatives.first.edges,
    ];
    final testedEdgeIds = <String>{};
    for (final edge in sweepTargets) {
      if (!testedEdgeIds.add(edge.id)) continue;
      if (testedEdgeIds.length > 18) break;

      final alt = run(
        graph: graph,
        startNodeId: startNodeId,
        goalNodeId: goalNodeId,
        startLocation: startLocation,
        endLocation: endLocation,
        metric: metric,
        speedMultiplier: speedMultiplier,
        excludedEdgeIds: {edge.id},
        routeTitle: 'Kandidat Alternatif',
        markAsOptimal: false,
      );

      if (alt.isReachable) {
        final sig = alt.nodeIds.join('->');
        if (seenSignatures.add(sig)) {
          candidateAlternatives.add(withTrueCost(alt));
        }
      }
    }

    // Urutkan seluruh kandidat alternatif berdasarkan biaya UCS sejati (terendah ke tertinggi).
    candidateAlternatives.sort((a, b) => a.totalCost.compareTo(b.totalCost));

    final results = <RouteModel>[primary];
    final seenCorridors = <String>{primary.streetNames.join('>')};
    final remainingPool = <RouteModel>[];

    // Prioritaskan alternatif dengan koridor nama jalan berbeda agar bervariasi secara visual.
    for (final candidate in candidateAlternatives) {
      if (results.length >= maxRoutes) break;
      final corridorKey = candidate.streetNames.join('>');
      if (seenCorridors.add(corridorKey)) {
        final idx = results.length;
        results.add(
          candidate.copyWith(
            title: 'Jalur Alternatif $idx',
            statusText: 'Jalur Alternatif $idx',
          ),
        );
      } else {
        remainingPool.add(candidate);
      }
    }

    // Lengkapi bila masih kurang dari maxRoutes dengan rute berbeda node meski nama jalannya sama.
    for (final candidate in remainingPool) {
      if (results.length >= maxRoutes) break;
      final idx = results.length;
      results.add(
        candidate.copyWith(
          title: 'Jalur Alternatif $idx',
          statusText: 'Jalur Alternatif $idx',
        ),
      );
    }

    return results;
  }

  static List<LatLng> _buildPolylinePoints({
    required RoadGraph graph,
    required List<String> orderedNodeIds,
    required List<GraphEdge> orderedEdges,
    required LocationModel startLocation,
    required LocationModel endLocation,
  }) {
    final points = <LatLng>[];
    if (orderedNodeIds.isEmpty) return points;

    // Sambungkan titik awal yang dipilih pengguna ke node jalan terdekat jika berjarak > 4 m.
    final firstNodePos = graph.nodes[orderedNodeIds.first]?.latLng;
    if (firstNodePos != null &&
        AppHelpers.haversineDistanceMeters(startLocation.latLng, firstNodePos) >
            4.0) {
      points.add(startLocation.latLng);
    }

    for (final edge in orderedEdges) {
      for (final pt in edge.geometry) {
        if (points.isEmpty ||
            AppHelpers.haversineDistanceMeters(points.last, pt) > 0.5) {
          points.add(pt);
        }
      }
    }

    final lastNodePos = graph.nodes[orderedNodeIds.last]?.latLng;
    if (lastNodePos != null &&
        AppHelpers.haversineDistanceMeters(lastNodePos, endLocation.latLng) >
            4.0) {
      points.add(endLocation.latLng);
    }

    return points;
  }

  /// Menghasilkan instruksi navigasi turn-by-turn yang diturunkan langsung
  /// dari ruas jalan graf dan perubahan sudut arah (bearing) antar segmen.
  static List<RouteInstruction> _generateInstructionsFromEdges({
    required List<GraphEdge> orderedEdges,
    required LocationModel startLocation,
    required LocationModel endLocation,
    required double speedMultiplier,
  }) {
    final instructions = <RouteInstruction>[];
    final safeSpeed = speedMultiplier <= 0 ? 1.0 : speedMultiplier;

    if (orderedEdges.isEmpty) {
      instructions.add(
        RouteInstruction(
          stepIndex: 1,
          instructionText:
              'Anda sudah berada di lokasi tujuan (${endLocation.name}).',
          streetName: endLocation.name,
          distanceMeters: 0,
          durationMinutes: 0,
          position: endLocation.latLng,
        ),
      );
      return instructions;
    }

    // Gabungkan segmen berurutan yang memiliki nama jalan sama agar instruksi natural & jelas.
    final grouped = <_StreetSegmentGroup>[];
    for (final edge in orderedEdges) {
      final startBearing = edge.geometry.length >= 2
          ? AppHelpers.calculateBearingDegrees(
              edge.geometry.first,
              edge.geometry[1],
            )
          : 0.0;
      final endBearing = edge.geometry.length >= 2
          ? AppHelpers.calculateBearingDegrees(
              edge.geometry[edge.geometry.length - 2],
              edge.geometry.last,
            )
          : 0.0;

      if (grouped.isNotEmpty && grouped.last.streetName == edge.streetName) {
        grouped.last.distanceMeters += edge.distanceMeters;
        grouped.last.durationMinutes += edge.estimatedMinutes / safeSpeed;
        grouped.last.endBearing = endBearing;
      } else {
        grouped.add(
          _StreetSegmentGroup(
            streetName: edge.streetName,
            distanceMeters: edge.distanceMeters,
            durationMinutes: edge.estimatedMinutes / safeSpeed,
            startBearing: startBearing,
            endBearing: endBearing,
            startPosition: edge.geometry.isNotEmpty
                ? edge.geometry.first
                : startLocation.latLng,
          ),
        );
      }
    }

    // Instruksi 1: Mulai dari lokasi awal.
    final firstSeg = grouped.first;
    final compass =
        AppHelpers.compassDirectionIndonesian(firstSeg.startBearing);
    instructions.add(
      RouteInstruction(
        stepIndex: 1,
        instructionText:
            'Mulai dari ${startLocation.name}, arahkan motor ke $compass '
            'melalui ${firstSeg.streetName} sejauh '
            '${AppHelpers.formatDistance(firstSeg.distanceMeters)}.',
        streetName: firstSeg.streetName,
        distanceMeters: firstSeg.distanceMeters,
        durationMinutes: firstSeg.durationMinutes,
        position: firstSeg.startPosition,
      ),
    );

    // Instruksi segmen lanjutan berdasarkan perubahan sudut arah sebenarnya.
    for (var i = 1; i < grouped.length; i++) {
      final prev = grouped[i - 1];
      final curr = grouped[i];
      final turnText = AppHelpers.turnDirectionIndonesian(
        prev.endBearing,
        curr.startBearing,
      );
      instructions.add(
        RouteInstruction(
          stepIndex: i + 1,
          instructionText:
              '$turnText ke ${curr.streetName} sejauh '
              '${AppHelpers.formatDistance(curr.distanceMeters)} '
              '(${AppHelpers.formatDuration(curr.durationMinutes)}).',
          streetName: curr.streetName,
          distanceMeters: curr.distanceMeters,
          durationMinutes: curr.durationMinutes,
          position: curr.startPosition,
        ),
      );
    }

    // Instruksi akhir: Tiba di tujuan.
    instructions.add(
      RouteInstruction(
        stepIndex: grouped.length + 1,
        instructionText:
            'Tiba di tujuan: ${endLocation.name} (${endLocation.address}).',
        streetName: endLocation.name,
        distanceMeters: 0,
        durationMinutes: 0,
        position: endLocation.latLng,
      ),
    );

    return instructions;
  }

  static RouteModel _unreachableRoute({
    required String title,
    required LocationModel startLocation,
    required LocationModel endLocation,
    required CostMetric metric,
    required List<UcsStepRecord> steps,
    required int checkedCount,
    required int visitedCount,
    required int executionMicros,
    required String reason,
  }) {
    return RouteModel(
      id: 'unreachable_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      nodeIds: const [],
      edges: const [],
      polylinePoints: const [],
      totalDistanceMeters: 0,
      estimatedMinutes: 0,
      totalCost: double.infinity,
      nodesCheckedCount: checkedCount,
      nodesVisitedCount: visitedCount,
      isOptimal: false,
      isReachable: false,
      statusText: 'Tujuan Tidak Dapat Dijangkau',
      costMetric: metric,
      instructions: [
        RouteInstruction(
          stepIndex: 1,
          instructionText: reason,
          streetName: '-',
          distanceMeters: 0,
          durationMinutes: 0,
          position: startLocation.latLng,
        ),
      ],
      steps: steps,
      searchedAt: DateTime.now(),
      startLocation: startLocation,
      endLocation: endLocation,
      executionMicros: executionMicros,
    );
  }
}

class _StreetSegmentGroup {
  _StreetSegmentGroup({
    required this.streetName,
    required this.distanceMeters,
    required this.durationMinutes,
    required this.startBearing,
    required this.endBearing,
    required this.startPosition,
  });

  final String streetName;
  double distanceMeters;
  double durationMinutes;
  final double startBearing;
  double endBearing;
  final LatLng startPosition;
}
