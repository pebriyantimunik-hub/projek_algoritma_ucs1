import 'package:latlong2/latlong.dart';

import 'graph_edge.dart';
import 'location_model.dart';

/// Status pewarnaan simpul pada halaman Visualisasi Graf UCS.
enum UcsNodeVisualStatus {
  /// Abu-abu: node belum dikunjungi / belum disentuh.
  unvisited,

  /// Oranye: node sedang berada di dalam Priority Queue (frontier).
  frontier,

  /// Hijau: node sudah diperiksa / dikunjungi (explored).
  explored,

  /// Biru: bagian dari jalur optimal yang ditemukan.
  optimal,

  /// Hijau tua: titik awal (Start).
  start,

  /// Kuning: titik tujuan (Goal).
  goal,
}

/// Representasi satu entri di dalam Priority Queue pada langkah tertentu UCS.
class PriorityQueueEntryRecord {
  const PriorityQueueEntryRecord({
    required this.nodeId,
    required this.nodeLabel,
    required this.streetHint,
    required this.cost,
    required this.distanceMeters,
    required this.parentId,
  });

  final String nodeId;
  final String nodeLabel;
  final String streetHint;
  final double cost;
  final double distanceMeters;
  final String? parentId;
}

/// Rekaman satu langkah iterasi eksekusi Uniform Cost Search
/// untuk tabel perhitungan (No | Node | Cost | Parent | Status),
/// panel Priority Queue, dan simulasi step-by-step.
class UcsStepRecord {
  const UcsStepRecord({
    required this.stepNumber,
    required this.nodeId,
    required this.nodeLabel,
    required this.cost,
    required this.distanceMeters,
    required this.parentId,
    required this.parentLabel,
    required this.status,
    required this.explanation,
    this.activeEdgeId,
    required this.visitedNodeIds,
    required this.frontierNodeIds,
    required this.rejectedNodeIds,
    required this.costMapSnapshot,
    required this.distanceMapSnapshot,
    required this.queueSnapshot,
    this.relaxedMessages = const [],
  });

  final int stepNumber;
  final String nodeId;
  final String nodeLabel;
  final double cost;
  final double distanceMeters;
  final String? parentId;
  final String parentLabel;
  final String status;
  final String explanation;
  final String? activeEdgeId;
  final Set<String> visitedNodeIds;
  final Set<String> frontierNodeIds;
  final Set<String> rejectedNodeIds;
  final Map<String, double> costMapSnapshot;
  final Map<String, double> distanceMapSnapshot;
  final List<PriorityQueueEntryRecord> queueSnapshot;
  final List<String> relaxedMessages;
}

/// Instruksi navigasi turn-by-turn yang diturunkan langsung dari segmen jalan graf UCS.
class RouteInstruction {
  const RouteInstruction({
    required this.stepIndex,
    required this.instructionText,
    required this.streetName,
    required this.distanceMeters,
    required this.durationMinutes,
    required this.position,
  });

  final int stepIndex;
  final String instructionText;
  final String streetName;
  final double distanceMeters;
  final double durationMinutes;
  final LatLng position;
}

/// Model hasil pencarian rute lengkap yang berisi jalur, biaya UCS,
/// instruksi perjalanan, dan riwayat langkah algoritma.
class RouteModel {
  const RouteModel({
    required this.id,
    required this.title,
    required this.nodeIds,
    required this.edges,
    required this.polylinePoints,
    required this.totalDistanceMeters,
    required this.estimatedMinutes,
    required this.totalCost,
    required this.nodesCheckedCount,
    required this.nodesVisitedCount,
    required this.isOptimal,
    required this.isReachable,
    required this.statusText,
    required this.costMetric,
    required this.instructions,
    required this.steps,
    required this.searchedAt,
    required this.startLocation,
    required this.endLocation,
    this.executionMicros = 0,
    this.selectionReason = '',
    this.dataSourceLabel = 'Graf Jaringan Jalan UCS',
  });

  final String id;
  final String title;
  final List<String> nodeIds;
  final List<GraphEdge> edges;
  final List<LatLng> polylinePoints;
  final double totalDistanceMeters;
  final double estimatedMinutes;
  final double totalCost;
  final int nodesCheckedCount;
  final int nodesVisitedCount;
  final bool isOptimal;
  final bool isReachable;
  final String statusText;
  final CostMetric costMetric;
  final List<RouteInstruction> instructions;
  final List<UcsStepRecord> steps;
  final DateTime searchedAt;
  final LocationModel startLocation;
  final LocationModel endLocation;
  final int executionMicros;

  /// Penjelasan akademik mengapa jalur ini dipilih atau dibanding dengan alternatif.
  final String selectionReason;

  /// Sumber data bobot jalur (Google Routes API Real-Time Traffic / OSM Graf).
  final String dataSourceLabel;

  RouteModel copyWith({
    String? title,
    bool? isOptimal,
    String? statusText,
    String? selectionReason,
    String? dataSourceLabel,
  }) {
    return RouteModel(
      id: id,
      title: title ?? this.title,
      nodeIds: nodeIds,
      edges: edges,
      polylinePoints: polylinePoints,
      totalDistanceMeters: totalDistanceMeters,
      estimatedMinutes: estimatedMinutes,
      totalCost: totalCost,
      nodesCheckedCount: nodesCheckedCount,
      nodesVisitedCount: nodesVisitedCount,
      isOptimal: isOptimal ?? this.isOptimal,
      isReachable: isReachable,
      statusText: statusText ?? this.statusText,
      costMetric: costMetric,
      instructions: instructions,
      steps: steps,
      searchedAt: searchedAt,
      startLocation: startLocation,
      endLocation: endLocation,
      executionMicros: executionMicros,
      selectionReason: selectionReason ?? this.selectionReason,
      dataSourceLabel: dataSourceLabel ?? this.dataSourceLabel,
    );
  }

  /// Ringkasan daftar nama jalan unik yang dilalui rute ini.
  List<String> get streetNames {
    final seen = <String>{};
    final result = <String>[];
    for (final edge in edges) {
      if (edge.streetName.isNotEmpty && seen.add(edge.streetName)) {
        result.add(edge.streetName);
      }
    }
    return result;
  }

  Map<String, dynamic> toHistoryJson() {
    return {
      'id': id,
      'title': title,
      'nodeIds': nodeIds,
      'totalDistanceMeters': totalDistanceMeters,
      'estimatedMinutes': estimatedMinutes,
      'totalCost': totalCost,
      'nodesCheckedCount': nodesCheckedCount,
      'nodesVisitedCount': nodesVisitedCount,
      'isOptimal': isOptimal,
      'isReachable': isReachable,
      'statusText': statusText,
      'costMetric': costMetric.name,
      'streetNames': streetNames,
      'searchedAt': searchedAt.toIso8601String(),
      'startLocation': startLocation.toJson(),
      'endLocation': endLocation.toJson(),
      'executionMicros': executionMicros,
    };
  }

  factory RouteModel.fromHistoryJson(Map<String, dynamic> json) {
    final metricName = json['costMetric'] as String? ?? 'travelTime';
    final metric = CostMetric.values.firstWhere(
      (m) => m.name == metricName,
      orElse: () => CostMetric.travelTime,
    );
    return RouteModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Rute UCS',
      nodeIds: (json['nodeIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      edges: const [],
      polylinePoints: const [],
      totalDistanceMeters:
          (json['totalDistanceMeters'] as num?)?.toDouble() ?? 0.0,
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toDouble() ?? 0.0,
      totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0.0,
      nodesCheckedCount: (json['nodesCheckedCount'] as num?)?.toInt() ?? 0,
      nodesVisitedCount: (json['nodesVisitedCount'] as num?)?.toInt() ?? 0,
      isOptimal: json['isOptimal'] as bool? ?? true,
      isReachable: json['isReachable'] as bool? ?? true,
      statusText: json['statusText'] as String? ?? 'Selesai',
      costMetric: metric,
      instructions: const [],
      steps: const [],
      searchedAt: DateTime.tryParse(json['searchedAt'] as String? ?? '') ??
          DateTime.now(),
      startLocation: LocationModel.fromJson(
        json['startLocation'] as Map<String, dynamic>,
      ),
      endLocation: LocationModel.fromJson(
        json['endLocation'] as Map<String, dynamic>,
      ),
      executionMicros: (json['executionMicros'] as num?)?.toInt() ?? 0,
    );
  }
}
