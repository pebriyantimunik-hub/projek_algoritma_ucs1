import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/route_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/ucs_diagram_builder.dart';

/// Palet warna resmi status node dan edge untuk visualisasi Graf UCS.
class UcsGraphColors {
  UcsGraphColors._();

  static const Color startDarkGreen = Color(0xFF065F46);
  static const Color goalYellow = Color(0xFFFACC15);
  static const Color unvisitedGray = Color(0xFF94A3B8);
  static const Color frontierOrange = Color(0xFFF97316);
  static const Color exploredGreen = Color(0xFF22C55E);
  static const Color optimalBlue = Color(0xFF0755B8);
  static const Color roadThinGray = Color(0xFFCBD5E1);
  static const Color diagramArrowOrange = Color(0xFFE67E22);
  static const Color diagramActiveRed = Color(0xFFDC2626);
}

/// Filter status node yang ingin disorot pada grafik UCS.
enum UcsNodeStatusFilter {
  all,
  optimal,
  frontier,
  explored,
  unvisited,
}

/// Data posisi dan daftar edge deterministik hasil tata letak graf.
class ComputedGraphLayout {
  const ComputedGraphLayout({
    required this.nodePositions,
    required this.visibleNodeIds,
    required this.visibleEdges,
    required this.isDiagramStyle,
  });

  final Map<String, Offset> nodePositions;
  final Set<String> visibleNodeIds;
  final List<GraphEdge> visibleEdges;
  final bool isDiagramStyle;
}

/// CustomPainter deterministik untuk visualisasi algoritma Uniform Cost Search (UCS):
/// 1. Mode Diagram Denah Dashboard (lingkaran A, B, C, ..., START/END, panah terarah & bobot jelas).
/// 2. Mode Koordinat Peta OSM (posisi geografis nyata jaringan jalan Kota Serang).
class UcsGraphPainter extends CustomPainter {
  UcsGraphPainter({
    required this.graph,
    required this.routes,
    required this.selectedRouteIndex,
    required this.currentStep,
    required this.useDiagramMode,
    required this.nodeCodes,
    required this.statusFilter,
    required this.showGnLabels,
    required this.showEdgeWeights,
    required this.zoom,
    required this.panOffset,
    required this.pulseValue,
    required this.isDark,
    this.hoveredNodeId,
    this.selectedNodeId,
  });

  final RoadGraph graph;
  final List<RouteModel> routes;
  final int selectedRouteIndex;
  final UcsStepRecord? currentStep;
  final bool useDiagramMode;
  final Map<String, String> nodeCodes;
  final UcsNodeStatusFilter statusFilter;
  final bool showGnLabels;
  final bool showEdgeWeights;
  final double zoom;
  final Offset panOffset;
  final double pulseValue;
  final bool isDark;
  final String? hoveredNodeId;
  final String? selectedNodeId;

  @override
  void paint(Canvas canvas, Size size) {
    _drawBackgroundGrid(canvas, size);
    if (graph.nodes.isEmpty) return;

    final activeRoute = routes.isEmpty
        ? null
        : routes[selectedRouteIndex.clamp(0, routes.length - 1)];

    final layout = computeLayout(
      graph: graph,
      activeRoute: activeRoute,
      currentStep: currentStep,
      useDiagramMode: useDiagramMode,
      size: size,
      zoom: zoom,
      panOffset: panOffset,
    );

    if (layout.isDiagramStyle) {
      _paintTextbookDiagram(canvas, size, layout, activeRoute);
    } else {
      _paintGeographicGraph(canvas, size, layout, activeRoute);
    }
  }

  /// Menggambar diagram graf bersih bergaya buku teks / presentasi akademik:
  /// Lingkaran besar berlabel huruf (A, B, C, ..., G), label START & END,
  /// panah oranye terarah + garis merah untuk edge aktif/diperbarui + biru untuk jalur optimal.
  void _paintTextbookDiagram(
    Canvas canvas,
    Size size,
    ComputedGraphLayout layout,
    RouteModel? activeRoute,
  ) {
    final startNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.first
        : null;
    final goalNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.last
        : null;

    final optimalEdgeIds = <String>{};
    final optimalNodeIds = <String>{};
    if (activeRoute != null && activeRoute.isReachable) {
      for (final edge in activeRoute.edges) {
        optimalEdgeIds.add(edge.id);
      }
      optimalNodeIds.addAll(activeRoute.nodeIds);
    }

    final bool reachedGoal = currentStep == null ||
        currentStep!.status == 'Tujuan Ditemukan' ||
        (activeRoute != null &&
            activeRoute.steps.isNotEmpty &&
            currentStep!.stepNumber >= activeRoute.steps.last.stepNumber);

    final visitedSet = currentStep?.visitedNodeIds ?? const <String>{};
    final frontierSet = currentStep?.frontierNodeIds ?? const <String>{};
    final checkingId = currentStep?.nodeId;
    final distSnapshot =
        currentStep?.distanceMapSnapshot ?? const <String, double>{};
    final costSnapshot =
        currentStep?.costMapSnapshot ?? const <String, double>{};

    const double nodeRadius = 24.0;
    final occupiedLabelRects = <Rect>[];

    // 1. Gambar semua edge berarah dengan panah rapi dan bobot di tengah garis.
    for (final edge in layout.visibleEdges) {
      final pFrom = layout.nodePositions[edge.fromId];
      final pTo = layout.nodePositions[edge.toId];
      if (pFrom == null || pTo == null) continue;

      final vec = pTo - pFrom;
      final dist = vec.distance;
      if (dist < nodeRadius * 2 + 4) continue;
      final unit = vec / dist;

      final lineStart = pFrom + unit * (nodeRadius + 2);
      final lineEnd = pTo - unit * (nodeRadius + 3);

      final isOptimalEdge = reachedGoal && optimalEdgeIds.contains(edge.id);
      final isActiveEdge = currentStep?.activeEdgeId == edge.id;

      Color edgeColor;
      double strokeWidth;
      if (isOptimalEdge) {
        edgeColor = UcsGraphColors.optimalBlue;
        strokeWidth = 3.8;
      } else if (isActiveEdge) {
        edgeColor = UcsGraphColors.diagramActiveRed;
        strokeWidth = 3.2;
      } else {
        edgeColor = UcsGraphColors.diagramArrowOrange;
        strokeWidth = 2.2;
      }

      if (isOptimalEdge) {
        canvas.drawLine(
          lineStart,
          lineEnd,
          Paint()
            ..color = UcsGraphColors.optimalBlue.withValues(alpha: 0.16)
            ..strokeWidth = 9.0
            ..strokeCap = StrokeCap.round,
        );
      }

      canvas.drawLine(
        lineStart,
        lineEnd,
        Paint()
          ..color = edgeColor
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );

      _drawArrowTip(
        canvas: canvas,
        tip: lineEnd,
        unit: unit,
        color: edgeColor,
        size: isOptimalEdge ? 10.5 : 8.5,
      );

      if (showEdgeWeights) {
        final mid = Offset(
          (lineStart.dx + lineEnd.dx) / 2,
          (lineStart.dy + lineEnd.dy) / 2,
        );
        // Geser sedikit tegak lurus garis agar angka bobot tepat di sebelah garis, tidak menimpa panah.
        final normal = Offset(-unit.dy, unit.dx);
        final labelCenter = mid + normal * 13.0;
        final weightText = activeRoute?.costMetric == CostMetric.distance
            ? AppHelpers.formatDistance(edge.distanceMeters)
            : AppHelpers.formatDistance(edge.distanceMeters);

        _drawDiagramEdgeWeight(
          canvas: canvas,
          center: labelCenter,
          text: weightText,
          color: isOptimalEdge
              ? UcsGraphColors.optimalBlue
              : (isActiveEdge
                  ? UcsGraphColors.diagramActiveRed
                  : AppConstants.navyBlue),
          occupiedRects: occupiedLabelRects,
        );
      }
    }

    // 2. Gambar seluruh node berbentuk lingkaran besar dengan kode huruf (A, B, C...) di tengahnya.
    for (final nodeId in layout.visibleNodeIds) {
      final pos = layout.nodePositions[nodeId];
      if (pos == null) continue;

      final isStart = nodeId == startNodeId;
      final isGoal = nodeId == goalNodeId;
      final isChecking = nodeId == checkingId;
      final isOptimal = reachedGoal && optimalNodeIds.contains(nodeId);
      final isFrontier = frontierSet.contains(nodeId);
      final isVisited = visitedSet.contains(nodeId);
      final isHighlighted = nodeId == hoveredNodeId || nodeId == selectedNodeId;

      Color statusRingColor;
      Color circleFill;
      Color letterColor;
      UcsNodeStatusFilter category;

      if (isStart) {
        statusRingColor = UcsGraphColors.startDarkGreen;
        circleFill = AppConstants.white;
        letterColor = UcsGraphColors.startDarkGreen;
        category = UcsNodeStatusFilter.optimal;
      } else if (isGoal) {
        statusRingColor = UcsGraphColors.goalYellow;
        circleFill = const Color(0xFFFEF9C3);
        letterColor = AppConstants.navyBlue;
        category = UcsNodeStatusFilter.optimal;
      } else if (isOptimal) {
        statusRingColor = UcsGraphColors.optimalBlue;
        circleFill = const Color(0xFFEFF6FF);
        letterColor = UcsGraphColors.optimalBlue;
        category = UcsNodeStatusFilter.optimal;
      } else if (isFrontier) {
        statusRingColor = UcsGraphColors.frontierOrange;
        circleFill = const Color(0xFFFFF7ED);
        letterColor = const Color(0xFFC2410C);
        category = UcsNodeStatusFilter.frontier;
      } else if (isVisited) {
        statusRingColor = UcsGraphColors.exploredGreen;
        circleFill = const Color(0xFFF0FDF4);
        letterColor = const Color(0xFF15803D);
        category = UcsNodeStatusFilter.explored;
      } else {
        statusRingColor = UcsGraphColors.unvisitedGray;
        circleFill = AppConstants.white;
        letterColor = const Color(0xFF475569);
        category = UcsNodeStatusFilter.unvisited;
      }

      if (isChecking) {
        letterColor = UcsGraphColors.diagramActiveRed;
      }

      final matchesFilter = statusFilter == UcsNodeStatusFilter.all ||
          statusFilter == category ||
          isStart ||
          isGoal;
      final alpha = matchesFilter ? 1.0 : 0.22;

      if ((isChecking || isHighlighted) && matchesFilter) {
        canvas.drawCircle(
          pos,
          nodeRadius + 5 + pulseValue * 5,
          Paint()
            ..color = UcsGraphColors.frontierOrange
                .withValues(alpha: 0.28 - pulseValue * 0.14),
        );
      }

      // Lingkaran utama putih + border tebal biru/status seperti contoh diagram.
      canvas.drawCircle(
        pos,
        nodeRadius,
        Paint()..color = circleFill.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        pos,
        nodeRadius,
        Paint()
          ..color = (isGoal ? const Color(0xFFEAB308) : statusRingColor)
              .withValues(alpha: alpha)
          ..strokeWidth = (isOptimal || isStart || isGoal || isChecking) ? 3.4 : 2.6
          ..style = PaintingStyle.stroke,
      );

      final code = nodeCodes[nodeId] ??
          (graph.nodes[nodeId]?.label.split(' ').first ?? nodeId);
      final codePainter = TextPainter(
        text: TextSpan(
          text: code,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: letterColor.withValues(alpha: alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      codePainter.paint(
        canvas,
        Offset(pos.dx - codePainter.width / 2, pos.dy - codePainter.height / 2),
      );

      // Label START di sebelah kiri node A, dan END di sebelah kanan node Goal.
      if (isStart) {
        _drawPlainText(
          canvas: canvas,
          text: 'START',
          center: pos + const Offset(-nodeRadius - 26, 0),
          color: isDark ? AppConstants.white : UcsGraphColors.startDarkGreen,
          fontSize: 12.5,
          weight: FontWeight.w900,
        );
      } else if (isGoal) {
        _drawPlainText(
          canvas: canvas,
          text: 'END',
          center: pos + const Offset(nodeRadius + 22, 0),
          color: isDark ? UcsGraphColors.goalYellow : AppConstants.navyBlue,
          fontSize: 12.5,
          weight: FontWeight.w900,
        );
      }

      // Nilai g(n) kecil rapi di bawah node bila toggle aktif.
      if (showGnLabels && matchesFilter) {
        final distVal = distSnapshot[nodeId];
        final costVal = costSnapshot[nodeId];
        if (distVal != null || costVal != null) {
          final text = distVal != null
              ? 'g=${AppHelpers.formatDistance(distVal)}'
              : 'g=${AppHelpers.formatCost(costVal!)}';
          _drawDiagramGnTag(
            canvas: canvas,
            center: pos + const Offset(0, nodeRadius + 13),
            text: text,
            isHighlight: isChecking || isOptimal,
            color: isChecking
                ? UcsGraphColors.diagramActiveRed
                : (isOptimal
                    ? UcsGraphColors.optimalBlue
                    : AppConstants.navyBlue),
          );
        }
      }
    }
  }

  /// Menggambar graf geografis menggunakan koordinat asli OpenStreetMap.
  void _paintGeographicGraph(
    Canvas canvas,
    Size size,
    ComputedGraphLayout layout,
    RouteModel? activeRoute,
  ) {
    final optimalEdgeIds = <String>{};
    final optimalNodeIds = <String>{};
    if (activeRoute != null && activeRoute.isReachable) {
      for (final edge in activeRoute.edges) {
        optimalEdgeIds.add(edge.id);
      }
      optimalNodeIds.addAll(activeRoute.nodeIds);
    }

    final startNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.first
        : null;
    final goalNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.last
        : null;

    final bool reachedGoal = currentStep == null ||
        currentStep!.status == 'Tujuan Ditemukan' ||
        (activeRoute != null &&
            activeRoute.steps.isNotEmpty &&
            currentStep!.stepNumber >= activeRoute.steps.last.stepNumber);

    final visitedSet = currentStep?.visitedNodeIds ?? const <String>{};
    final frontierSet = currentStep?.frontierNodeIds ?? const <String>{};
    final checkingId = currentStep?.nodeId;
    final distSnapshot =
        currentStep?.distanceMapSnapshot ?? const <String, double>{};
    final occupiedLabelRects = <Rect>[];

    // 1. Garis jaringan jalan tipis abu-abu
    for (final edge in layout.visibleEdges) {
      if (optimalEdgeIds.contains(edge.id) && reachedGoal) continue;
      if (edge.id == currentStep?.activeEdgeId) continue;
      final pts = _projectGeoGeometry(
        edge: edge,
        graph: graph,
        nodePositions: layout.nodePositions,
      );
      _drawPolyline(
        canvas: canvas,
        points: pts,
        color: isDark ? const Color(0xFF334155) : UcsGraphColors.roadThinGray,
        strokeWidth: 1.4,
      );
    }

    // 2. Jalur optimal UCS biru tebal
    if (reachedGoal && activeRoute != null) {
      for (final edge in activeRoute.edges) {
        final pts = _projectGeoGeometry(
          edge: edge,
          graph: graph,
          nodePositions: layout.nodePositions,
        );
        _drawPolyline(
          canvas: canvas,
          points: pts,
          color: UcsGraphColors.optimalBlue.withValues(alpha: 0.2),
          strokeWidth: 9.5,
        );
        _drawPolyline(
          canvas: canvas,
          points: pts,
          color: UcsGraphColors.optimalBlue,
          strokeWidth: 4.6,
        );
        if (showEdgeWeights && pts.length >= 2) {
          _drawDiagramEdgeWeight(
            canvas: canvas,
            center: pts[pts.length ~/ 2] + const Offset(0, -12),
            text: AppHelpers.formatDistance(edge.distanceMeters),
            color: UcsGraphColors.optimalBlue,
            occupiedRects: occupiedLabelRects,
          );
        }
      }
    }

    // 3. Edge aktif (oranye)
    if (currentStep?.activeEdgeId != null) {
      for (final edge in layout.visibleEdges) {
        if (edge.id == currentStep!.activeEdgeId) {
          final pts = _projectGeoGeometry(
            edge: edge,
            graph: graph,
            nodePositions: layout.nodePositions,
          );
          _drawPolyline(
            canvas: canvas,
            points: pts,
            color: UcsGraphColors.frontierOrange,
            strokeWidth: 4.2,
          );
          break;
        }
      }
    }

    // 4. Node lingkaran
    for (final nodeId in layout.visibleNodeIds) {
      final pos = layout.nodePositions[nodeId];
      if (pos == null) continue;
      final isStart = nodeId == startNodeId;
      final isGoal = nodeId == goalNodeId;
      final isChecking = nodeId == checkingId;
      final isOptimal = reachedGoal && optimalNodeIds.contains(nodeId);
      final isFrontier = frontierSet.contains(nodeId);
      final isVisited = visitedSet.contains(nodeId);
      final isHighlighted = nodeId == hoveredNodeId || nodeId == selectedNodeId;

      Color fillColor;
      UcsNodeStatusFilter cat;
      if (isStart) {
        fillColor = UcsGraphColors.startDarkGreen;
        cat = UcsNodeStatusFilter.optimal;
      } else if (isGoal) {
        fillColor = UcsGraphColors.goalYellow;
        cat = UcsNodeStatusFilter.optimal;
      } else if (isOptimal) {
        fillColor = UcsGraphColors.optimalBlue;
        cat = UcsNodeStatusFilter.optimal;
      } else if (isFrontier) {
        fillColor = UcsGraphColors.frontierOrange;
        cat = UcsNodeStatusFilter.frontier;
      } else if (isVisited) {
        fillColor = UcsGraphColors.exploredGreen;
        cat = UcsNodeStatusFilter.explored;
      } else {
        fillColor = UcsGraphColors.unvisitedGray;
        cat = UcsNodeStatusFilter.unvisited;
      }

      final matches = statusFilter == UcsNodeStatusFilter.all ||
          statusFilter == cat ||
          isStart ||
          isGoal;
      final alpha = matches ? 1.0 : 0.18;
      final radius = (isStart || isGoal)
          ? 9.5
          : (isChecking || isHighlighted ? 8.0 : (isOptimal ? 6.5 : 4.0));

      canvas.drawCircle(
        pos,
        radius,
        Paint()..color = fillColor.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        pos,
        radius,
        Paint()
          ..color = AppConstants.white.withValues(alpha: alpha)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );

      if (isStart || isGoal || isChecking || isHighlighted) {
        final distVal = distSnapshot[nodeId];
        final gn = (showGnLabels && distVal != null)
            ? ' (${AppHelpers.formatDistance(distVal)})'
            : '';
        final label = isStart
            ? 'START: UNIBA'
            : (isGoal
                ? 'END$gn'
                : '${graph.nodes[nodeId]?.label.split(' ').first ?? nodeId}$gn');
        _drawDiagramEdgeWeight(
          canvas: canvas,
          center: pos + const Offset(0, -18),
          text: label,
          color: AppConstants.navyBlue,
          occupiedRects: occupiedLabelRects,
        );
      }
    }
  }

  List<Offset> _projectGeoGeometry({
    required GraphEdge edge,
    required RoadGraph graph,
    required Map<String, Offset> nodePositions,
  }) {
    final pStart = nodePositions[edge.fromId];
    final pEnd = nodePositions[edge.toId];
    if (pStart == null || pEnd == null) return const [];
    if (edge.geometry.length <= 2) return [pStart, pEnd];

    final nStart = graph.nodes[edge.fromId]!;
    final nEnd = graph.nodes[edge.toId]!;
    final dLat = nEnd.latitude - nStart.latitude;
    final dLon = nEnd.longitude - nStart.longitude;
    final denom = dLat * dLat + dLon * dLon;
    if (denom < 1e-12) return [pStart, pEnd];

    final pts = <Offset>[pStart];
    for (var i = 1; i < edge.geometry.length - 1; i++) {
      final pt = edge.geometry[i];
      final t = ((pt.latitude - nStart.latitude) * dLat +
              (pt.longitude - nStart.longitude) * dLon) /
          denom;
      final perp = ((pt.longitude - nStart.longitude) * dLat -
              (pt.latitude - nStart.latitude) * dLon) /
          denom;
      final vec = pEnd - pStart;
      final normal = Offset(-vec.dy, vec.dx);
      pts.add(pStart + vec * t + normal * perp);
    }
    pts.add(pEnd);
    return pts;
  }

  void _drawArrowTip({
    required Canvas canvas,
    required Offset tip,
    required Offset unit,
    required Color color,
    required double size,
  }) {
    final normal = Offset(-unit.dy, unit.dx);
    final base = tip - unit * size;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(base.dx + normal.dx * (size * 0.52), base.dy + normal.dy * (size * 0.52))
      ..lineTo(base.dx - normal.dx * (size * 0.52), base.dy - normal.dy * (size * 0.52))
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawPlainText({
    required Canvas canvas,
    required String text,
    required Offset center,
    required Color color,
    required double fontSize,
    required FontWeight weight,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, fontWeight: weight, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  void _drawDiagramGnTag({
    required Canvas canvas,
    required Offset center,
    required String text,
    required bool isHighlight,
    required Color color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: isHighlight ? color : AppConstants.navyBlue,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(
      center: center,
      width: tp.width + 8,
      height: tp.height + 3,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(5));
    canvas.drawRRect(rrect, Paint()..color = AppConstants.white);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    tp.paint(canvas, Offset(rect.left + 4, rect.top + 1.5));
  }

  void _drawDiagramEdgeWeight({
    required Canvas canvas,
    required Offset center,
    required String text,
    required Color color,
    required List<Rect> occupiedRects,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = Rect.fromCenter(
      center: center,
      width: tp.width + 8,
      height: tp.height + 4,
    );
    if (occupiedRects.any((r) => r.overlaps(rect.inflate(2)))) return;
    occupiedRects.add(rect);

    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(5));
    canvas.drawRRect(rrect, Paint()..color = AppConstants.white);
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  void _drawBackgroundGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? AppConstants.white : AppConstants.navyBlue)
          .withValues(alpha: 0.03)
      ..strokeWidth = 1.0;

    const step = 36.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  void _drawPolyline({
    required Canvas canvas,
    required List<Offset> points,
    required Color color,
    required double strokeWidth,
  }) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  /// Menghitung posisi deterministik seluruh node sesuai mode layout aktif.
  static ComputedGraphLayout computeLayout({
    required RoadGraph graph,
    required RouteModel? activeRoute,
    required UcsStepRecord? currentStep,
    required bool useDiagramMode,
    required Size size,
    required double zoom,
    required Offset panOffset,
  }) {
    if (!useDiagramMode) {
      return _computeGeographicLayout(
        graph: graph,
        activeRoute: activeRoute,
        currentStep: currentStep,
        size: size,
        zoom: zoom,
        panOffset: panOffset,
      );
    }

    return _computeTextbookDiagramLayout(
      graph: graph,
      activeRoute: activeRoute,
      size: size,
      zoom: zoom,
      panOffset: panOffset,
    );
  }

  /// Tata letak diagram hierarki bersih dari Start (kiri) menuju Goal (kanan)
  /// berdasarkan graf denah rute Dashboard yang sudah dikontraksi.
  static ComputedGraphLayout _computeTextbookDiagramLayout({
    required RoadGraph graph,
    required RouteModel? activeRoute,
    required Size size,
    required double zoom,
    required Offset panOffset,
  }) {
    final visibleIds = graph.nodes.keys.toSet();
    if (visibleIds.isEmpty) {
      return const ComputedGraphLayout(
        nodePositions: {},
        visibleNodeIds: {},
        visibleEdges: [],
        isDiagramStyle: true,
      );
    }

    final startId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.first
        : visibleIds.first;
    final goalId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.last
        : visibleIds.last;

    // Hitung kedalaman lapisan (layer) dengan BFS dari Start; paksa Goal di kolom paling kanan.
    final layers = <String, int>{startId: 0};
    final queue = Queue<String>()..add(startId);
    while (queue.isNotEmpty) {
      final u = queue.removeFirst();
      final nextLayer = layers[u]! + 1;
      for (final edge in graph.adjacency[u] ?? const <GraphEdge>[]) {
        if (!visibleIds.contains(edge.toId)) continue;
        if (!layers.containsKey(edge.toId)) {
          layers[edge.toId] = nextLayer;
          queue.add(edge.toId);
        }
      }
    }

    var maxNonGoalLayer = 1;
    for (final id in visibleIds) {
      if (id != goalId) {
        layers.putIfAbsent(id, () => 1);
        maxNonGoalLayer = math.max(maxNonGoalLayer, layers[id]!);
      }
    }
    if (goalId != startId) {
      layers[goalId] = math.max(layers[goalId] ?? 1, maxNonGoalLayer + 1);
    }

    final maxLayer = layers.values.fold<int>(1, math.max);
    final columns = <int, List<String>>{};
    for (final id in visibleIds) {
      columns.putIfAbsent(layers[id]!, () => <String>[]).add(id);
    }
    for (final colList in columns.values) {
      colList.sort((a, b) {
        final latA = graph.nodes[a]?.latitude ?? 0;
        final latB = graph.nodes[b]?.latitude ?? 0;
        final cmp = latB.compareTo(latA);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    }

    const padX = 95.0;
    const padY = 66.0;
    final usableW = math.max(200.0, size.width - padX * 2);
    final usableH = math.max(150.0, size.height - padY * 2);

    final basePositions = <String, Offset>{};
    for (final entry in columns.entries) {
      final col = entry.key;
      final list = entry.value;
      final x = padX + (col / math.max(1, maxLayer)) * usableW;
      for (var row = 0; row < list.length; row++) {
        final y = list.length == 1
            ? size.height / 2
            : padY + (row / (list.length - 1)) * usableH;
        basePositions[list[row]] = Offset(x, y);
      }
    }

    final center = Offset(size.width / 2, size.height / 2);
    final finalPositions = <String, Offset>{
      for (final e in basePositions.entries)
        e.key: center + (e.value - center) * zoom + panOffset,
    };

    return ComputedGraphLayout(
      nodePositions: finalPositions,
      visibleNodeIds: visibleIds,
      visibleEdges: graph.allEdges,
      isDiagramStyle: true,
    );
  }

  /// Layout geografis nyata dari koordinat OpenStreetMap Kota Serang.
  static ComputedGraphLayout _computeGeographicLayout({
    required RoadGraph graph,
    required RouteModel? activeRoute,
    required UcsStepRecord? currentStep,
    required Size size,
    required double zoom,
    required Offset panOffset,
  }) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLon = double.infinity;
    double maxLon = -double.infinity;

    final focusIds = <String>{};
    if (activeRoute != null) focusIds.addAll(activeRoute.nodeIds);
    if (currentStep != null) {
      focusIds.add(currentStep.nodeId);
      focusIds.addAll(currentStep.visitedNodeIds);
      focusIds.addAll(currentStep.frontierNodeIds);
    }

    final targetNodes = focusIds.length >= 2
        ? focusIds.map((id) => graph.nodes[id]).whereType<GraphNode>()
        : graph.nodes.values;

    for (final node in targetNodes) {
      minLat = math.min(minLat, node.latitude);
      maxLat = math.max(maxLat, node.latitude);
      minLon = math.min(minLon, node.longitude);
      maxLon = math.max(maxLon, node.longitude);
    }

    final rawLatSpan = math.max(0.0012, maxLat - minLat);
    final rawLonSpan = math.max(0.0012, maxLon - minLon);
    minLat -= rawLatSpan * 0.35;
    maxLat += rawLatSpan * 0.35;
    minLon -= rawLonSpan * 0.35;
    maxLon += rawLonSpan * 0.35;

    final latSpan = math.max(0.0008, maxLat - minLat);
    final lonSpan = math.max(0.0008, maxLon - minLon);
    const padX = 64.0;
    const padY = 56.0;
    final usableW = math.max(100.0, size.width - padX * 2);
    final usableH = math.max(100.0, size.height - padY * 2);
    final center = Offset(size.width / 2, size.height / 2);

    final nodePositions = <String, Offset>{};
    for (final node in graph.nodes.values) {
      final nx = (node.longitude - minLon) / lonSpan;
      final ny = 1.0 - ((node.latitude - minLat) / latSpan);
      final base = Offset(padX + nx * usableW, padY + ny * usableH);
      nodePositions[node.id] = center + (base - center) * zoom + panOffset;
    }

    return ComputedGraphLayout(
      nodePositions: nodePositions,
      visibleNodeIds: graph.nodes.keys.toSet(),
      visibleEdges: graph.allEdges,
      isDiagramStyle: false,
    );
  }

  @override
  bool shouldRepaint(covariant UcsGraphPainter oldDelegate) {
    return oldDelegate.graph != graph ||
        oldDelegate.routes != routes ||
        oldDelegate.selectedRouteIndex != selectedRouteIndex ||
        oldDelegate.currentStep != currentStep ||
        oldDelegate.useDiagramMode != useDiagramMode ||
        oldDelegate.statusFilter != statusFilter ||
        oldDelegate.showGnLabels != showGnLabels ||
        oldDelegate.showEdgeWeights != showEdgeWeights ||
        oldDelegate.zoom != zoom ||
        oldDelegate.panOffset != panOffset ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.isDark != isDark ||
        oldDelegate.hoveredNodeId != hoveredNodeId ||
        oldDelegate.selectedNodeId != selectedNodeId;
  }
}

/// Widget interaktif Graf UCS yang menampilkan:
/// - Diagram Graf UCS bersih sesuai denah rute Dashboard (lingkaran A, B, C... + panah & bobot)
/// - Pilihan beralih ke Koordinat Peta OSM penuh
/// - Kontrol Zoom, Drag, Reset, Filter Node, Toggle g(n) & Bobot Edge, serta Tooltip Node
class UcsGraphWidget extends StatefulWidget {
  const UcsGraphWidget({
    super.key,
    required this.fullGraph,
    required this.dashboardRoutes,
    required this.selectedRouteIndex,
    required this.diagramBundle,
    required this.useDiagramMode,
    required this.onToggleDiagramMode,
    required this.currentStep,
    this.isDark = false,
    this.height = 420,
  });

  final RoadGraph fullGraph;
  final List<RouteModel> dashboardRoutes;
  final int selectedRouteIndex;
  final UcsDiagramBundle? diagramBundle;
  final bool useDiagramMode;
  final ValueChanged<bool> onToggleDiagramMode;
  final UcsStepRecord? currentStep;
  final bool isDark;
  final double height;

  @override
  State<UcsGraphWidget> createState() => _UcsGraphWidgetState();
}

class _UcsGraphWidgetState extends State<UcsGraphWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  UcsNodeStatusFilter _statusFilter = UcsNodeStatusFilter.all;
  bool _showGnLabels = true;
  bool _showEdgeWeights = true;
  double _zoom = 1.0;
  Offset _panOffset = Offset.zero;
  String? _hoveredNodeId;
  String? _selectedNodeId;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  RoadGraph get _activeGraph =>
      (widget.useDiagramMode && widget.diagramBundle != null)
          ? widget.diagramBundle!.diagramGraph
          : widget.fullGraph;

  List<RouteModel> get _activeRoutes =>
      (widget.useDiagramMode && widget.diagramBundle != null)
          ? [widget.diagramBundle!.diagramRoute]
          : widget.dashboardRoutes;

  int get _activeRouteIndex =>
      (widget.useDiagramMode && widget.diagramBundle != null)
          ? 0
          : widget.selectedRouteIndex;

  Map<String, String> get _nodeCodes =>
      widget.diagramBundle?.nodeCodes ?? const {};

  void _zoomIn() => setState(() => _zoom = (_zoom * 1.25).clamp(0.65, 4.5));
  void _zoomOut() => setState(() => _zoom = (_zoom / 1.25).clamp(0.65, 4.5));
  void _resetView() => setState(() {
        _zoom = 1.0;
        _panOffset = Offset.zero;
        _selectedNodeId = null;
      });

  String? _hitTestNode(Offset localPosition, Size canvasSize) {
    final activeRoute = _activeRoutes.isEmpty
        ? null
        : _activeRoutes[_activeRouteIndex.clamp(0, _activeRoutes.length - 1)];

    final layout = UcsGraphPainter.computeLayout(
      graph: _activeGraph,
      activeRoute: activeRoute,
      currentStep: widget.currentStep,
      useDiagramMode: widget.useDiagramMode && widget.diagramBundle != null,
      size: canvasSize,
      zoom: _zoom,
      panOffset: _panOffset,
    );

    String? bestId;
    double bestDist = widget.useDiagramMode ? 28.0 : 18.0;
    for (final nodeId in layout.visibleNodeIds) {
      final pos = layout.nodePositions[nodeId];
      if (pos == null) continue;
      final d = (localPosition - pos).distance;
      if (d < bestDist) {
        bestDist = d;
        bestId = nodeId;
      }
    }
    return bestId;
  }

  String _describeNodeStatus(String nodeId) {
    final activeRoute = _activeRoutes.isEmpty
        ? null
        : _activeRoutes[_activeRouteIndex.clamp(0, _activeRoutes.length - 1)];
    final startId =
        activeRoute?.nodeIds.isNotEmpty == true ? activeRoute!.nodeIds.first : null;
    final goalId =
        activeRoute?.nodeIds.isNotEmpty == true ? activeRoute!.nodeIds.last : null;

    if (nodeId == startId) return 'Start (Titik Awal)';
    if (nodeId == goalId) return 'Goal (Titik Tujuan)';
    final reachedGoal = widget.currentStep == null ||
        widget.currentStep!.status == 'Tujuan Ditemukan';
    if (reachedGoal && activeRoute != null && activeRoute.nodeIds.contains(nodeId)) {
      return 'Optimal Path (Jalur Terbaik UCS)';
    }
    if (widget.currentStep?.frontierNodeIds.contains(nodeId) == true) {
      return 'Frontier (Dalam Priority Queue)';
    }
    if (widget.currentStep?.visitedNodeIds.contains(nodeId) == true) {
      return 'Explored (Sudah Diperiksa)';
    }
    return 'Unvisited (Belum Dikunjungi)';
  }

  @override
  Widget build(BuildContext context) {
    final inspectId = _hoveredNodeId ?? _selectedNodeId;
    final inspectedNode =
        inspectId == null ? null : _activeGraph.nodes[inspectId];
    final inspectedDist = inspectId == null
        ? null
        : widget.currentStep?.distanceMapSnapshot[inspectId];
    final inspectedCost = inspectId == null
        ? null
        : widget.currentStep?.costMapSnapshot[inspectId];
    final isDiagram = widget.useDiagramMode && widget.diagramBundle != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Legenda Warna Selalu Terlihat
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.isDark
                ? AppConstants.darkSurface
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.isDark
                  ? AppConstants.darkBorder
                  : const Color(0xFFD6E2F5),
            ),
          ),
          child: _buildLegendBar(),
        ),
        const SizedBox(height: 10),

        // Pilihan Mode Layout, Toggle g(n), Bobot Edge, & Filter Node Status
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text(
                    'Diagram Denah Dashboard',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  selected: isDiagram,
                  onSelected: (_) {
                    _resetView();
                    widget.onToggleDiagramMode(true);
                  },
                ),
                ChoiceChip(
                  label: const Text(
                    'Koordinat Peta OSM',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  selected: !isDiagram,
                  onSelected: (_) {
                    _resetView();
                    widget.onToggleDiagramMode(false);
                  },
                ),
                FilterChip(
                  label: const Text(
                    'Tampilkan g(n)',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  selected: _showGnLabels,
                  onSelected: (v) => setState(() => _showGnLabels = v),
                ),
                FilterChip(
                  label: const Text(
                    'Bobot Edge',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  selected: _showEdgeWeights,
                  onSelected: (v) => setState(() => _showEdgeWeights = v),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? AppConstants.darkSurface
                    : AppConstants.lightBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: widget.isDark
                      ? AppConstants.darkBorder
                      : const Color(0xFFC5DAF8),
                ),
              ),
              child: DropdownButton<UcsNodeStatusFilter>(
                value: _statusFilter,
                isDense: true,
                underline: const SizedBox.shrink(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color:
                      widget.isDark ? AppConstants.white : AppConstants.navyBlue,
                ),
                items: const [
                  DropdownMenuItem(
                    value: UcsNodeStatusFilter.all,
                    child: Text('Filter: Semua Node'),
                  ),
                  DropdownMenuItem(
                    value: UcsNodeStatusFilter.optimal,
                    child: Text('Filter: Optimal Path'),
                  ),
                  DropdownMenuItem(
                    value: UcsNodeStatusFilter.frontier,
                    child: Text('Filter: Frontier'),
                  ),
                  DropdownMenuItem(
                    value: UcsNodeStatusFilter.explored,
                    child: Text('Filter: Explored'),
                  ),
                  DropdownMenuItem(
                    value: UcsNodeStatusFilter.unvisited,
                    child: Text('Filter: Unvisited'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _statusFilter = val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Canvas Graf UCS Interaktif
        Container(
          height: widget.height,
          decoration: BoxDecoration(
            color:
                widget.isDark ? AppConstants.darkSurface : AppConstants.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.isDark
                  ? AppConstants.darkBorder
                  : const Color(0xFFD0DDF0),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final canvasSize = Size(constraints.maxWidth, widget.height);

              return Stack(
                children: [
                  MouseRegion(
                    onHover: (event) {
                      final hit = _hitTestNode(event.localPosition, canvasSize);
                      if (hit != _hoveredNodeId) {
                        setState(() => _hoveredNodeId = hit);
                      }
                    },
                    onExit: (_) {
                      if (_hoveredNodeId != null) {
                        setState(() => _hoveredNodeId = null);
                      }
                    },
                    child: GestureDetector(
                      onTapDown: (details) {
                        final hit = _hitTestNode(details.localPosition, canvasSize);
                        setState(() {
                          _selectedNodeId = hit == _selectedNodeId ? null : hit;
                        });
                      },
                      onPanUpdate: (details) {
                        setState(() => _panOffset += details.delta);
                      },
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          return CustomPaint(
                            size: canvasSize,
                            painter: UcsGraphPainter(
                              graph: _activeGraph,
                              routes: _activeRoutes,
                              selectedRouteIndex: _activeRouteIndex,
                              currentStep: widget.currentStep,
                              useDiagramMode: isDiagram,
                              nodeCodes: _nodeCodes,
                              statusFilter: _statusFilter,
                              showGnLabels: _showGnLabels,
                              showEdgeWeights: _showEdgeWeights,
                              zoom: _zoom,
                              panOffset: _panOffset,
                              pulseValue: _pulseController.value,
                              isDark: widget.isDark,
                              hoveredNodeId: _hoveredNodeId,
                              selectedNodeId: _selectedNodeId,
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Tombol Zoom In, Zoom Out, & Reset View
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Column(
                      children: [
                        _canvasBtn(
                          icon: Icons.zoom_in_rounded,
                          tooltip: 'Zoom In Grafik',
                          onTap: _zoomIn,
                        ),
                        const SizedBox(height: 6),
                        _canvasBtn(
                          icon: Icons.zoom_out_rounded,
                          tooltip: 'Zoom Out Grafik',
                          onTap: _zoomOut,
                        ),
                        const SizedBox(height: 6),
                        _canvasBtn(
                          icon: Icons.center_focus_strong_rounded,
                          tooltip: 'Reset Tampilan',
                          onTap: _resetView,
                        ),
                      ],
                    ),
                  ),

                  // Info Interaksi
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD0DDF0)),
                      ),
                      child: Text(
                        'Drag untuk menggeser • Klik / arahkan kursor ke node • Zoom ${(_zoom * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppConstants.navyBlue,
                        ),
                      ),
                    ),
                  ),

                  // Tooltip Detail Node
                  if (inspectedNode != null)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 330),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppConstants.navyBlue.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Simpul ${inspectedNode.label} (${inspectedNode.id})',
                              style: const TextStyle(
                                color: AppConstants.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Status: ${_describeNodeStatus(inspectedNode.id)}',
                              style: const TextStyle(
                                color: UcsGraphColors.goalYellow,
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                              ),
                            ),
                            if (inspectedNode.streetHint.isNotEmpty)
                              Text(
                                'Lokasi/Jalan: ${inspectedNode.streetHint}',
                                style: const TextStyle(
                                  color: Color(0xFFD5E4FA),
                                  fontSize: 11,
                                ),
                              ),
                            Text(
                              inspectedDist != null
                                  ? 'Nilai g(n): ${AppHelpers.formatDistance(inspectedDist)}'
                                      '${inspectedCost != null ? ' (Biaya UCS: ${AppHelpers.formatCost(inspectedCost)})' : ''}'
                                  : 'Nilai g(n): Belum dievaluasi (∞)',
                              style: const TextStyle(
                                color: AppConstants.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _canvasBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppConstants.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(9),
      elevation: 2,
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: AppConstants.navyBlue, size: 19),
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
    );
  }

  Widget _buildLegendBar() {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        _legendDot(UcsGraphColors.startDarkGreen, 'Start (Hijau Tua)'),
        _legendDot(UcsGraphColors.goalYellow, 'Goal (Kuning)'),
        _legendDot(UcsGraphColors.unvisitedGray, 'Unvisited (Abu-abu)'),
        _legendDot(UcsGraphColors.frontierOrange, 'Frontier / Queue (Oranye)'),
        _legendDot(UcsGraphColors.exploredGreen, 'Explored (Hijau)'),
        _legendDot(UcsGraphColors.optimalBlue, 'Optimal Path (Biru)'),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppConstants.navyBlue.withValues(alpha: 0.35),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              color: widget.isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
        ),
      ],
    );
  }
}
