import 'package:latlong2/latlong.dart';

import '../models/graph_edge.dart';
import '../models/route_model.dart';
import 'helpers.dart';

/// Status perjalanan simulasi navigasi motor di atas peta.
enum RideNavigationStatus {
  ready,
  navigating,
  paused,
  arrived,
}

/// Snapshot posisi dan metrik navigasi motor secara real-time di sepanjang rute UCS.
class RouteMotionSnapshot {
  const RouteMotionSnapshot({
    required this.position,
    required this.bearingDegrees,
    required this.currentEdgeIndex,
    required this.currentEdge,
    required this.currentStreetName,
    required this.currentSegmentDistanceMeters,
    required this.currentSegmentRemainingMeters,
    required this.traveledMeters,
    required this.remainingMeters,
    required this.totalDistanceMeters,
    required this.remainingMinutes,
    required this.primaryDirectionText,
    required this.turnActionLabel,
    required this.nextDirectionText,
    required this.progress,
  });

  final LatLng position;
  final double bearingDegrees;
  final int currentEdgeIndex;
  final GraphEdge? currentEdge;
  final String currentStreetName;
  final double currentSegmentDistanceMeters;
  final double currentSegmentRemainingMeters;
  final double traveledMeters;
  final double remainingMeters;
  final double totalDistanceMeters;
  final double remainingMinutes;
  final String primaryDirectionText;
  final String turnActionLabel;
  final String nextDirectionText;
  final double progress;
}

/// Menghitung posisi, sudut arah (bearing), jarak ruas jalan, dan petunjuk
/// navigasi dinamis berdasarkan data edge graf hasil UCS.
class RouteMotionCalculator {
  const RouteMotionCalculator._();

  static RouteMotionSnapshot evaluate({
    required RouteModel route,
    required double progress,
  }) {
    final clamped = progress.clamp(0.0, 1.0);
    final edges = route.edges;

    if (!route.isReachable || edges.isEmpty) {
      return RouteMotionSnapshot(
        position: route.startLocation.latLng,
        bearingDegrees: 0.0,
        currentEdgeIndex: 0,
        currentEdge: null,
        currentStreetName: route.startLocation.name,
        currentSegmentDistanceMeters: 0.0,
        currentSegmentRemainingMeters: 0.0,
        traveledMeters: 0.0,
        remainingMeters: 0.0,
        totalDistanceMeters: 0.0,
        remainingMinutes: 0.0,
        primaryDirectionText: 'Rute tidak tersedia',
        turnActionLabel: 'Berhenti',
        nextDirectionText: '',
        progress: 0.0,
      );
    }

    // Total jarak dihitung langsung dari penjumlahan bobot jarak seluruh edge UCS.
    double totalEdgeMeters = 0.0;
    for (final edge in edges) {
      totalEdgeMeters += edge.distanceMeters;
    }

    final traveledMeters = totalEdgeMeters * clamped;
    final remainingMeters = (totalEdgeMeters - traveledMeters).clamp(0.0, totalEdgeMeters);
    final remainingMinutes = route.estimatedMinutes * (1.0 - clamped);

    // Cari edge yang sedang dilalui motor saat ini berdasarkan jarak kumulatif.
    double cumulativeStart = 0.0;
    int activeIdx = edges.length - 1;
    for (var i = 0; i < edges.length; i++) {
      final endDist = cumulativeStart + edges[i].distanceMeters;
      if (traveledMeters <= endDist || i == edges.length - 1) {
        activeIdx = i;
        break;
      }
      cumulativeStart = endDist;
    }

    final currentEdge = edges[activeIdx];
    final localTraveled =
        (traveledMeters - cumulativeStart).clamp(0.0, currentEdge.distanceMeters);
    final localFraction = currentEdge.distanceMeters <= 1e-6
        ? 1.0
        : (localTraveled / currentEdge.distanceMeters).clamp(0.0, 1.0);

    final interpolated = _interpolateAlongPolyline(
      currentEdge.geometry,
      localFraction,
    );

    final segmentRemaining =
        (currentEdge.distanceMeters - localTraveled).clamp(0.0, currentEdge.distanceMeters);

    // Hitung petunjuk belok dinamis menuju segmen berikutnya berdasarkan geometri edge.
    String turnLabel;
    String primaryText;
    String nextText = '';

    if (clamped >= 0.999) {
      turnLabel = 'Tiba di Tujuan';
      primaryText = 'Anda telah tiba di ${route.endLocation.name}';
      nextText = 'Perjalanan selesai (${AppHelpers.formatDistance(totalEdgeMeters)})';
    } else if (activeIdx == 0 && localFraction < 0.25) {
      final compass = AppHelpers.compassDirectionIndonesian(interpolated.$2);
      turnLabel = 'Mulai ke arah $compass';
      primaryText =
          'Mulai perjalanan ke arah $compass melalui ${currentEdge.streetName} (${AppHelpers.formatDistance(currentEdge.distanceMeters)})';
      nextText = _describeUpcomingTurn(edges, activeIdx, route.endLocation.name);
    } else {
      turnLabel = 'Lurus ${AppHelpers.formatDistance(segmentRemaining)}';
      primaryText =
          'Ikuti ${currentEdge.streetName} sejauh ${AppHelpers.formatDistance(segmentRemaining)}';
      nextText = _describeUpcomingTurn(edges, activeIdx, route.endLocation.name);
    }

    return RouteMotionSnapshot(
      position: interpolated.$1,
      bearingDegrees: interpolated.$2,
      currentEdgeIndex: activeIdx,
      currentEdge: currentEdge,
      currentStreetName: currentEdge.streetName,
      currentSegmentDistanceMeters: currentEdge.distanceMeters,
      currentSegmentRemainingMeters: segmentRemaining,
      traveledMeters: traveledMeters,
      remainingMeters: remainingMeters,
      totalDistanceMeters: totalEdgeMeters,
      remainingMinutes: remainingMinutes,
      primaryDirectionText: primaryText,
      turnActionLabel: turnLabel,
      nextDirectionText: nextText,
      progress: clamped,
    );
  }

  static String _describeUpcomingTurn(
    List<GraphEdge> edges,
    int currentIdx,
    String goalName,
  ) {
    final currentEdge = edges[currentIdx];
    // Cari ruas jalan berikutnya dengan nama berbeda atau tujuan akhir.
    for (var j = currentIdx + 1; j < edges.length; j++) {
      final nextEdge = edges[j];
      if (nextEdge.streetName != currentEdge.streetName) {
        final prevBearing = currentEdge.geometry.length >= 2
            ? AppHelpers.calculateBearingDegrees(
                currentEdge.geometry[currentEdge.geometry.length - 2],
                currentEdge.geometry.last,
              )
            : 0.0;
        final nextBearing = nextEdge.geometry.length >= 2
            ? AppHelpers.calculateBearingDegrees(
                nextEdge.geometry.first,
                nextEdge.geometry[1],
              )
            : prevBearing;
        final turn = AppHelpers.turnDirectionIndonesian(prevBearing, nextBearing);
        return 'Lalu $turn ke ${nextEdge.streetName} (${AppHelpers.formatDistance(nextEdge.distanceMeters)})';
      }
    }
    return 'Selanjutnya tiba di $goalName';
  }

  static (LatLng, double) _interpolateAlongPolyline(
    List<LatLng> points,
    double fraction,
  ) {
    if (points.isEmpty) {
      return (const LatLng(0, 0), 0.0);
    }
    if (points.length == 1) {
      return (points.first, 0.0);
    }

    final segLengths = <double>[];
    double total = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      final d = AppHelpers.haversineDistanceMeters(points[i], points[i + 1]);
      segLengths.add(d);
      total += d;
    }

    if (total <= 1e-6) {
      return (
        points.first,
        AppHelpers.calculateBearingDegrees(points.first, points.last),
      );
    }

    final target = total * fraction.clamp(0.0, 1.0);
    double acc = 0.0;
    for (var i = 0; i < segLengths.length; i++) {
      final len = segLengths[i];
      if (target <= acc + len || i == segLengths.length - 1) {
        final localT = len <= 1e-6 ? 1.0 : ((target - acc) / len).clamp(0.0, 1.0);
        final a = points[i];
        final b = points[i + 1];
        final lat = a.latitude + (b.latitude - a.latitude) * localT;
        final lon = a.longitude + (b.longitude - a.longitude) * localT;
        final bearing = AppHelpers.calculateBearingDegrees(a, b);
        return (LatLng(lat, lon), bearing);
      }
      acc += len;
    }

    return (
      points.last,
      AppHelpers.calculateBearingDegrees(points[points.length - 2], points.last),
    );
  }
}
