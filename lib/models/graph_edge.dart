import 'package:latlong2/latlong.dart';

/// Jenis metrik bobot utama yang digunakan oleh algoritma Uniform Cost Search.
enum CostMetric {
  /// Bobot biaya berdasarkan estimasi waktu tempuh motor (menit).
  travelTime,

  /// Bobot biaya berdasarkan panjang ruas jalan nyata (meter).
  distance,
}

/// Sisi (Edge) berarah pada graf jaringan jalan OpenStreetMap.
/// Menyimpan jarak nyata, estimasi waktu motor, serta geometri polyline jalan.
class GraphEdge {
  const GraphEdge({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.streetName,
    required this.highwayType,
    required this.distanceMeters,
    required this.estimatedMinutes,
    required this.geometry,
    this.isOneWay = false,
  });

  final String id;
  final String fromId;
  final String toId;
  final String streetName;
  final String highwayType;
  final double distanceMeters;
  final double estimatedMinutes;

  /// Titik-titik koordinat kurva jalan asli dari OpenStreetMap.
  final List<LatLng> geometry;
  final bool isOneWay;

  /// Mengembalikan bobot biaya edge sesuai metrik UCS yang dipilih.
  double costFor(CostMetric metric, {double speedMultiplier = 1.0}) {
    switch (metric) {
      case CostMetric.distance:
        return distanceMeters;
      case CostMetric.travelTime:
        final safeMultiplier = speedMultiplier <= 0 ? 1.0 : speedMultiplier;
        return estimatedMinutes / safeMultiplier;
    }
  }
}
