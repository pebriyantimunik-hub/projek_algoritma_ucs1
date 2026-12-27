import 'package:latlong2/latlong.dart';

/// Model representasi titik lokasi awal, tujuan, atau lokasi favorit pengguna.
class LocationModel {
  const LocationModel({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.isEditable = false,
    this.isFavorite = false,
    this.snappedNodeId,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  /// Menandai apakah koordinat titik ini dapat diubah langsung (misal Kosan).
  final bool isEditable;

  /// Menandai apakah lokasi tersimpan sebagai favorit pengguna.
  final bool isFavorite;

  /// ID simpul graf OpenStreetMap terdekat tempat titik ini terhubung.
  final String? snappedNodeId;

  LatLng get latLng => LatLng(latitude, longitude);

  LocationModel copyWith({
    String? id,
    String? name,
    String? address,
    double? latitude,
    double? longitude,
    bool? isEditable,
    bool? isFavorite,
    String? snappedNodeId,
  }) {
    return LocationModel(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isEditable: isEditable ?? this.isEditable,
      isFavorite: isFavorite ?? this.isFavorite,
      snappedNodeId: snappedNodeId ?? this.snappedNodeId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'isEditable': isEditable,
      'isFavorite': isFavorite,
      'snappedNodeId': snappedNodeId,
    };
  }

  factory LocationModel.fromJson(Map<String, dynamic> json) {
    return LocationModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Lokasi',
      address: json['address'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      isEditable: json['isEditable'] as bool? ?? false,
      isFavorite: json['isFavorite'] as bool? ?? false,
      snappedNodeId: json['snappedNodeId'] as String?,
    );
  }
}
