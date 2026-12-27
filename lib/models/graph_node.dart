import 'package:latlong2/latlong.dart';

/// Simpul (Node/Vertex) pada graf jaringan jalan OpenStreetMap.
/// Setiap simpul mewakili persimpangan atau titik penting pada ruas jalan.
class GraphNode {
  const GraphNode({
    required this.id,
    required this.label,
    required this.latitude,
    required this.longitude,
    this.streetHint = '',
    this.isIntersection = true,
  });

  final String id;
  final String label;
  final double latitude;
  final double longitude;
  final String streetHint;
  final bool isIntersection;

  LatLng get latLng => LatLng(latitude, longitude);

  GraphNode copyWith({
    String? label,
    double? latitude,
    double? longitude,
    String? streetHint,
    bool? isIntersection,
  }) {
    return GraphNode(
      id: id,
      label: label ?? this.label,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      streetHint: streetHint ?? this.streetHint,
      isIntersection: isIntersection ?? this.isIntersection,
    );
  }
}
