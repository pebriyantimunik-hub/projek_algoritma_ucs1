import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/route_model.dart';
import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/route_motion_helper.dart';
import 'google_api_dialog.dart';
import 'motorcycle_marker.dart';

/// Peta navigasi motor interaktif Kota Serang dengan dukungan ganda:
/// - **Google Maps API** (`google_maps_flutter` + layer lalu lintas real-time)
///   saat API Key Google tersedia & SDK JS siap
/// - **OpenStreetMap (`flutter_map`)** sebagai fallback instan saat offline / testing
///
/// Menampilkan seluruh alternatif jalur UCS dengan warna berbeda, jalur utama
/// hasil UCS yang ditonjolkan, marker START/FINISH, serta simulasi pergerakan kendaraan.
class MapWidget extends StatefulWidget {
  const MapWidget({
    super.key,
    this.height,
    this.compact = false,
  });

  final double? height;
  final bool compact;

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  final MapController _mapController = MapController();
  gmaps.GoogleMapController? _googleMapController;
  bool _showRoadGraphOverlay = true;
  bool _showStreetBadges = true;
  bool _followMotorcycle = true;
  double _currentZoom = 16.5;

  @override
  void dispose() {
    _googleMapController?.dispose();
    super.dispose();
  }

  void _zoomIn(NavigationProvider provider) {
    _currentZoom = (_currentZoom + 0.7).clamp(12.0, 18.5);
    if (provider.isUsingGoogleMapsBasemap && _googleMapController != null) {
      _googleMapController!.animateCamera(gmaps.CameraUpdate.zoomTo(_currentZoom));
    } else {
      _mapController.move(_mapController.camera.center, _currentZoom);
    }
  }

  void _zoomOut(NavigationProvider provider) {
    _currentZoom = (_currentZoom - 0.7).clamp(12.0, 18.5);
    if (provider.isUsingGoogleMapsBasemap && _googleMapController != null) {
      _googleMapController!.animateCamera(gmaps.CameraUpdate.zoomTo(_currentZoom));
    } else {
      _mapController.move(_mapController.camera.center, _currentZoom);
    }
  }

  void _centerOnRoute(NavigationProvider provider) {
    final start = provider.startLocation.latLng;
    final end = provider.endLocation.latLng;
    final distMeters = AppHelpers.haversineDistanceMeters(start, end);
    final midLat = (start.latitude + end.latitude) / 2;
    final midLon = (start.longitude + end.longitude) / 2;
    _currentZoom = distMeters < 700 ? 16.7 : (distMeters < 1400 ? 15.6 : 14.8);
    if (provider.isUsingGoogleMapsBasemap && _googleMapController != null) {
      _googleMapController!.animateCamera(
        gmaps.CameraUpdate.newLatLngZoom(gmaps.LatLng(midLat, midLon), _currentZoom),
      );
    } else {
      _mapController.move(LatLng(midLat, midLon), _currentZoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;
    final activeRoute = provider.activeRoute;
    final graph = provider.roadGraph;
    final motion = provider.currentRideMotion;
    final rideStatus = provider.rideStatus;

    final startLatLng = provider.startLocation.latLng;
    final endLatLng = provider.endLocation.latLng;
    final initialCenter = LatLng(
      (startLatLng.latitude + endLatLng.latitude) / 2,
      (startLatLng.longitude + endLatLng.longitude) / 2,
    );

    // Ikuti posisi motor secara halus saat simulasi berjalan bila opsi ikuti aktif.
    if (_followMotorcycle &&
        rideStatus == RideNavigationStatus.navigating &&
        motion != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (provider.isUsingGoogleMapsBasemap && _googleMapController != null) {
          try {
            _googleMapController!.moveCamera(
              gmaps.CameraUpdate.newLatLng(
                gmaps.LatLng(motion.position.latitude, motion.position.longitude),
              ),
            );
          } catch (_) {}
        } else {
          try {
            _mapController.move(motion.position, _currentZoom);
          } catch (_) {}
        }
      });
    }

    final polylines = <Polyline>[];

    // 1. Seluruh jaringan jalan graf OSM dengan garis tipis abu-abu.
    if (_showRoadGraphOverlay && graph != null) {
      for (final edge in graph.allEdges) {
        if (edge.geometry.length < 2) continue;
        polylines.add(
          Polyline(
            points: edge.geometry,
            strokeWidth: 1.8,
            color: const Color(0xFF94A3B8).withValues(alpha: 0.42),
          ),
        );
      }
    }

    // 2. Layer seluruh alternatif jalur dengan warna berbeda (saat Semua Jalur aktif).
    if (provider.showAllRoutesOnMap) {
      for (var i = 0; i < provider.routes.length; i++) {
        if (i == provider.selectedRouteIndex) continue;
        final alt = provider.routes[i];
        if (alt.polylinePoints.length < 2) continue;
        final routeColor = AppConstants.alternativeRouteColors[
            i % AppConstants.alternativeRouteColors.length];
        polylines.add(
          Polyline(
            points: alt.polylinePoints,
            strokeWidth: 4.6,
            color: routeColor.withValues(alpha: 0.85),
          ),
        );
      }
    }

    // 3. Layer jalur utama pilihan UCS yang ditonjolkan dengan warna paling jelas.
    if (activeRoute != null && activeRoute.polylinePoints.length >= 2) {
      final selectedColor = AppConstants.alternativeRouteColors[
          provider.selectedRouteIndex % AppConstants.alternativeRouteColors.length];
      polylines.add(
        Polyline(
          points: activeRoute.polylinePoints,
          strokeWidth: 6.8,
          color: selectedColor,
          borderStrokeWidth: 2.2,
          borderColor: AppConstants.navyBlue,
        ),
      );
    }

    final markers = <Marker>[
      // Marker START (Titik Awal UNIBA - Hijau Tua)
      Marker(
        point: startLatLng,
        width: 155,
        height: 62,
        alignment: Alignment.topCenter,
        child: _buildStartFinishMarker(
          icon: Icons.play_circle_filled_rounded,
          bgColor: const Color(0xFF065F46),
          borderColor: AppConstants.white,
          title: 'START: ${provider.startLocation.name}',
          textColor: AppConstants.white,
        ),
      ),

      // Marker FINISH (Titik Tujuan - Kuning / Emas)
      Marker(
        point: endLatLng,
        width: 160,
        height: 62,
        alignment: Alignment.topCenter,
        child: _buildStartFinishMarker(
          icon: Icons.sports_score_rounded,
          bgColor: const Color(0xFFFACC15),
          borderColor: AppConstants.navyBlue,
          title: 'FINISH: ${provider.endLocation.name}',
          textColor: AppConstants.navyBlue,
        ),
      ),

      // Marker Referensi Kampus UNPAM Serang
      const Marker(
        point: AppConstants.unpamCampusLatLng,
        width: 165,
        height: 48,
        alignment: Alignment.topCenter,
        child: _LandmarkBadge(
          label: 'UNPAM Serang',
          icon: Icons.account_balance_rounded,
        ),
      ),
    ];

    // Marker Posisi GPS Pengguna jika tersedia
    if (provider.userGpsLocation != null) {
      markers.add(
        Marker(
          point: provider.userGpsLocation!.latLng,
          width: 44,
          height: 44,
          child: Container(
            decoration: BoxDecoration(
              color: AppConstants.primaryBlue.withValues(alpha: 0.25),
              shape: BoxShape.circle,
              border: Border.all(color: AppConstants.white, width: 2),
            ),
            child: const Center(
              child: Icon(
                Icons.my_location_rounded,
                color: AppConstants.primaryBlue,
                size: 20,
              ),
            ),
          ),
        ),
      );
    }

    // Label nama jalan + jarak pada setiap segmen jalan di sepanjang rute UCS
    if (_showStreetBadges && activeRoute != null && activeRoute.isReachable) {
      markers.addAll(_buildRouteStreetMarkers(activeRoute));
    }

    // Marker Motor Bergerak di atas rute UCS (selalu paling atas)
    if (activeRoute != null && activeRoute.isReachable && motion != null) {
      markers.add(
        Marker(
          point: motion.position,
          width: 64,
          height: 64,
          alignment: Alignment.center,
          child: MotorcycleMarker(
            bearingDegrees: motion.bearingDegrees,
            isMoving: rideStatus == RideNavigationStatus.navigating,
            size: 46,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkCard : AppConstants.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: provider.mapPickTarget != MapPickTarget.none
              ? AppConstants.primaryBlue
              : (isDark ? AppConstants.darkBorder : const Color(0xFFCEDCF2)),
          width: provider.mapPickTarget != MapPickTarget.none ? 2.4 : 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mapStack = Stack(
            children: [
              if (provider.isUsingGoogleMapsBasemap)
                _buildGoogleMapCanvas(
                  provider: provider,
                  initialCenter: initialCenter,
                  motion: motion,
                  rideStatus: rideStatus,
                )
              else
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: _currentZoom,
                    minZoom: 12.0,
                    maxZoom: 18.5,
                    onPositionChanged: (camera, _) {
                      _currentZoom = camera.zoom;
                    },
                    onTap: (_, latLng) => provider.handleMapTap(latLng),
                  ),
                  children: [
                    if (provider.enableNetworkTiles)
                      TileLayer(
                        urlTemplate: AppConstants.osmTileUrl,
                        userAgentPackageName: 'com.jalurkita.uniba_ucs',
                        tileDimension: 256,
                      ),
                    PolylineLayer(polylines: polylines),
                    MarkerLayer(markers: markers),
                  ],
                ),

              // Banner Mode Pilih Lokasi Lewat Peta
              if (provider.mapPickTarget != MapPickTarget.none)
                Positioned(
                  top: 12,
                  left: 12,
                  right: 68,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.navyBlue.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppConstants.warningAmber,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.touch_app_rounded,
                          color: AppConstants.warningAmber,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            provider.mapPickTarget == MapPickTarget.start
                                ? 'Klik pada peta Kota Serang untuk menentukan Lokasi Awal baru.'
                                : 'Klik pada peta Kota Serang untuk menentukan Lokasi Kosan / Tujuan baru.',
                            style: const TextStyle(
                              color: AppConstants.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              provider.setMapPickTarget(MapPickTarget.none),
                          child: const Text(
                            'Batal',
                            style: TextStyle(color: AppConstants.warningAmber),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // HUD Navigasi Hijau Ala Google Maps + Kontrol Layer (Kiri Atas)
              if (provider.mapPickTarget == MapPickTarget.none)
                Positioned(
                  top: 12,
                  left: 12,
                  right: 64,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (activeRoute != null &&
                          activeRoute.isReachable &&
                          motion != null)
                        _buildGoogleMapsGreenTurnBanner(motion, rideStatus),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _mapToggleChip(
                            label: provider.isGoogleMapsSdkReady
                                ? (provider.preferGoogleMaps
                                    ? 'Google Maps'
                                    : 'OpenStreetMap')
                                : 'Google Maps API',
                            icon: provider.isGoogleMapsSdkReady
                                ? Icons.map_rounded
                                : Icons.key_rounded,
                            active: provider.isUsingGoogleMapsBasemap,
                            onTap: () {
                              if (provider.isGoogleMapsSdkReady) {
                                provider.setPreferGoogleMaps(
                                  !provider.preferGoogleMaps,
                                );
                              } else {
                                GoogleApiConfigDialog.show(context);
                              }
                            },
                          ),
                          if (provider.isUsingGoogleMapsBasemap)
                            _mapToggleChip(
                              label: 'Traffic Real-Time',
                              icon: Icons.traffic_rounded,
                              active: provider.showGoogleTrafficLayer,
                              onTap: () => provider.setShowGoogleTrafficLayer(
                                !provider.showGoogleTrafficLayer,
                              ),
                            )
                          else
                            _mapToggleChip(
                              label: 'Jaringan Jalan',
                              icon: Icons.hub_outlined,
                              active: _showRoadGraphOverlay,
                              onTap: () => setState(
                                () => _showRoadGraphOverlay =
                                    !_showRoadGraphOverlay,
                              ),
                            ),
                          if (!provider.isUsingGoogleMapsBasemap)
                            _mapToggleChip(
                              label: 'Nama Jalan',
                              icon: Icons.signpost_outlined,
                              active: _showStreetBadges,
                              onTap: () => setState(
                                  () => _showStreetBadges = !_showStreetBadges),
                            ),
                          _mapToggleChip(
                            label: 'Ikuti Motor',
                            icon: Icons.my_location_rounded,
                            active: _followMotorcycle,
                            onTap: () => setState(
                                () => _followMotorcycle = !_followMotorcycle),
                          ),
                          _mapToggleChip(
                            label: provider.isFetchingGoogleRoutes
                                ? 'Memuat...'
                                : 'Update Traffic',
                            icon: Icons.refresh_rounded,
                            active: provider.trafficSummary.isLiveApi,
                            onTap: provider.isFetchingGoogleRoutes
                                ? () {}
                                : () => provider
                                    .refreshLiveTrafficAndRecalculate(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // Kontrol Zoom In, Zoom Out, dan Pusatkan Rute (Kanan Atas)
              Positioned(
                top: 12,
                right: 12,
                child: Column(
                  children: [
                    _zoomButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Perbesar Peta (Zoom In)',
                      onTap: () => _zoomIn(provider),
                    ),
                    const SizedBox(height: 6),
                    _zoomButton(
                      icon: Icons.remove_rounded,
                      tooltip: 'Perkecil Peta (Zoom Out)',
                      onTap: () => _zoomOut(provider),
                    ),
                    const SizedBox(height: 6),
                    _zoomButton(
                      icon: Icons.center_focus_strong_rounded,
                      tooltip: 'Pusatkan ke Rute UNIBA → Rumah Kost Betah',
                      onTap: () => _centerOnRoute(provider),
                    ),
                    const SizedBox(height: 6),
                    _zoomButton(
                      icon: Icons.api_rounded,
                      tooltip: 'Pengaturan Google Maps & Routes API Key',
                      onTap: () => GoogleApiConfigDialog.show(context),
                    ),
                  ],
                ),
              ),

              // Atribusi Peta (Kanan Bawah Peta)
              Positioned(
                bottom: 8,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppConstants.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFD0DDF0)),
                  ),
                  child: Text(
                    provider.isUsingGoogleMapsBasemap
                        ? 'Google Maps Platform + Routes API • JalurKita UCS'
                        : '© OpenStreetMap contributors • JalurKita Serang',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.navyBlue,
                    ),
                  ),
                ),
              ),
            ],
          );

          final hasFixedOuterHeight = constraints.hasBoundedHeight;
          return Column(
            mainAxisSize:
                hasFixedOuterHeight ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (hasFixedOuterHeight)
                Expanded(child: mapStack)
              else
                SizedBox(
                  height: widget.height ?? 450,
                  child: mapStack,
                ),
              if (provider.routes.isNotEmpty)
                _buildMapsRouteLegendStrip(provider, isDark),
              if (activeRoute != null &&
                  activeRoute.isReachable &&
                  motion != null)
                _buildBottomRideHudBar(provider, motion, rideStatus, isDark),
            ],
          );
        },
      ),
    );
  }

  /// Banner hijau di atas peta menyerupai Google Maps Navigation.
  Widget _buildGoogleMapsGreenTurnBanner(
    RouteMotionSnapshot motion,
    RideNavigationStatus status,
  ) {
    final IconData turnIcon;
    if (status == RideNavigationStatus.arrived) {
      turnIcon = Icons.sports_score_rounded;
    } else if (motion.primaryDirectionText.toLowerCase().contains('kanan')) {
      turnIcon = Icons.turn_right_rounded;
    } else if (motion.primaryDirectionText.toLowerCase().contains('kiri')) {
      turnIcon = Icons.turn_left_rounded;
    } else {
      turnIcon = Icons.straight_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      constraints: const BoxConstraints(maxWidth: 480),
      decoration: BoxDecoration(
        color: const Color(0xFF0F7A52),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppConstants.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(turnIcon, color: AppConstants.white, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        motion.turnActionLabel,
                        style: const TextStyle(
                          color: Color(0xFFD1FAE5),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        motion.primaryDirectionText,
                        style: const TextStyle(
                          color: AppConstants.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (motion.nextDirectionText.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: const BoxDecoration(
                color: Color(0xFF0B5D3E),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(14),
                ),
              ),
              child: Text(
                motion.nextDirectionText,
                style: const TextStyle(
                  color: Color(0xFFECFDF5),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  /// Kanvas Google Maps interaktif (Maps JavaScript API + Traffic Layer + Polyline UCS).
  Widget _buildGoogleMapCanvas({
    required NavigationProvider provider,
    required LatLng initialCenter,
    required RouteMotionSnapshot? motion,
    required RideNavigationStatus rideStatus,
  }) {
    final gPolylines = <gmaps.Polyline>{};
    for (var i = 0; i < provider.routes.length; i++) {
      final isSelected = i == provider.selectedRouteIndex;
      if (!provider.showAllRoutesOnMap && !isSelected) continue;
      final route = provider.routes[i];
      if (route.polylinePoints.length < 2) continue;
      final color = AppConstants
          .alternativeRouteColors[i % AppConstants.alternativeRouteColors.length];
      gPolylines.add(
        gmaps.Polyline(
          polylineId: gmaps.PolylineId('ucs_route_${route.id}_$i'),
          points: route.polylinePoints
              .map((p) => gmaps.LatLng(p.latitude, p.longitude))
              .toList(),
          color: isSelected ? color : color.withValues(alpha: 0.85),
          width: isSelected ? 7 : 5,
          zIndex: isSelected ? 10 : 2,
          onTap: () => provider.selectRouteIndex(i),
        ),
      );
    }

    final gMarkers = <gmaps.Marker>{
      gmaps.Marker(
        markerId: const gmaps.MarkerId('start_loc'),
        position: gmaps.LatLng(
          provider.startLocation.latitude,
          provider.startLocation.longitude,
        ),
        icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
          gmaps.BitmapDescriptor.hueGreen,
        ),
        infoWindow: gmaps.InfoWindow(
          title: 'START: ${provider.startLocation.name}',
          snippet: provider.startLocation.address,
        ),
      ),
      gmaps.Marker(
        markerId: const gmaps.MarkerId('goal_loc'),
        position: gmaps.LatLng(
          provider.endLocation.latitude,
          provider.endLocation.longitude,
        ),
        icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
          gmaps.BitmapDescriptor.hueYellow,
        ),
        infoWindow: gmaps.InfoWindow(
          title: 'FINISH: ${provider.endLocation.name}',
          snippet: provider.endLocation.address,
        ),
      ),
    };

    if (provider.activeRoute?.isReachable == true && motion != null) {
      gMarkers.add(
        gmaps.Marker(
          markerId: const gmaps.MarkerId('sim_vehicle'),
          position: gmaps.LatLng(
            motion.position.latitude,
            motion.position.longitude,
          ),
          rotation: motion.bearingDegrees,
          flat: true,
          zIndexInt: 20,
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueAzure,
          ),
          infoWindow: gmaps.InfoWindow(
            title: 'Simulasi Motor (${(motion.progress * 100).round()}%)',
            snippet:
                '${motion.currentStreetName} • Sisa ${AppHelpers.formatDistance(motion.remainingMeters)}',
          ),
        ),
      );
    }

    return gmaps.GoogleMap(
      initialCameraPosition: gmaps.CameraPosition(
        target: gmaps.LatLng(initialCenter.latitude, initialCenter.longitude),
        zoom: _currentZoom,
      ),
      polylines: gPolylines,
      markers: gMarkers,
      trafficEnabled: provider.showGoogleTrafficLayer,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      onMapCreated: (controller) {
        _googleMapController = controller;
      },
      onCameraMove: (position) {
        _currentZoom = position.zoom;
      },
      onTap: (gPos) =>
          provider.handleMapTap(LatLng(gPos.latitude, gPos.longitude)),
    );
  }

  /// Strip legenda interaktif alternatif rute dari Maps (ala screenshot referensi)
  /// yang menampilkan titik warna, nama rute, jarak, estimasi waktu, dan toggle "Semua Jalur".
  Widget _buildMapsRouteLegendStrip(NavigationProvider provider, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkSurface : const Color(0xFFF8FAFC),
        border: Border(
          top: BorderSide(
            color: isDark ? AppConstants.darkBorder : const Color(0xFFE2E8F0),
          ),
          bottom: BorderSide(
            color: isDark ? AppConstants.darkBorder : const Color(0xFFE2E8F0),
          ),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < provider.routes.length; i++)
            Builder(
              builder: (context) {
                final r = provider.routes[i];
                final color = AppConstants.alternativeRouteColors[
                    i % AppConstants.alternativeRouteColors.length];
                final selected = i == provider.selectedRouteIndex;
                final shortName = i == 0 ? 'Rute Utama (UCS)' : 'Alternatif $i';
                return InkWell(
                  onTap: () => provider.selectRouteIndex(i),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? color.withValues(alpha: 0.14)
                          : (isDark ? AppConstants.darkCard : AppConstants.white),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected
                            ? color
                            : (isDark
                                ? AppConstants.darkBorder
                                : const Color(0xFFCBD5E1)),
                        width: selected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '$shortName • ${AppHelpers.formatDistance(r.totalDistanceMeters)} • ${AppHelpers.formatDuration(r.estimatedMinutes)}',
                            style: TextStyle(
                              fontSize: 11.2,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: isDark
                                  ? AppConstants.white
                                  : AppConstants.navyBlue,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          InkWell(
            onTap: () => provider.setShowAllRoutesOnMap(
              !provider.showAllRoutesOnMap,
            ),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: provider.showAllRoutesOnMap
                    ? AppConstants.navyBlue
                    : (isDark ? AppConstants.darkCard : AppConstants.white),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: provider.showAllRoutesOnMap
                      ? AppConstants.navyBlue
                      : const Color(0xFFCBD5E1),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.layers_rounded,
                    size: 13,
                    color: provider.showAllRoutesOnMap
                        ? AppConstants.white
                        : (isDark ? AppConstants.white : AppConstants.navyBlue),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Semua Jalur',
                    style: TextStyle(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w700,
                      color: provider.showAllRoutesOnMap
                          ? AppConstants.white
                          : (isDark
                              ? AppConstants.white
                              : AppConstants.navyBlue),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Panel kontrol simulasi perjalanan ala referensi:
  /// [Mulai Simulasi / Pause / Lanjutkan] [Reset] Kecepatan [0.5x][1x][2x][3x] + [XX% Slider].
  Widget _buildBottomRideHudBar(
    NavigationProvider provider,
    RouteMotionSnapshot motion,
    RideNavigationStatus status,
    bool isDark,
  ) {
    final statusLabel = switch (status) {
      RideNavigationStatus.ready => 'Siap Simulasi',
      RideNavigationStatus.navigating => 'Simulasi Berjalan',
      RideNavigationStatus.paused => 'Dijeda',
      RideNavigationStatus.arrived => 'Tiba di Tujuan',
    };
    final percent = (motion.progress * 100).clamp(0, 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: isDark ? AppConstants.darkCard : AppConstants.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (status == RideNavigationStatus.ready ||
                  status == RideNavigationStatus.arrived)
                ElevatedButton.icon(
                  onPressed: provider.startRideNavigation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryBlue,
                    foregroundColor: AppConstants.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: Text(
                    status == RideNavigationStatus.arrived
                        ? 'Ulangi Simulasi'
                        : 'Mulai Simulasi',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (status == RideNavigationStatus.navigating)
                ElevatedButton.icon(
                  onPressed: provider.pauseRideNavigation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.warningAmber,
                    foregroundColor: AppConstants.navyBlue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.pause_rounded, size: 16),
                  label: const Text('Pause', style: TextStyle(fontSize: 12)),
                ),
              if (status == RideNavigationStatus.paused)
                ElevatedButton.icon(
                  onPressed: provider.resumeRideNavigation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryBlue,
                    foregroundColor: AppConstants.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text('Lanjutkan', style: TextStyle(fontSize: 12)),
                ),
              OutlinedButton.icon(
                onPressed: provider.resetRideNavigation,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: const Text('Reset', style: TextStyle(fontSize: 12)),
              ),
              Text(
                'Kecepatan:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFFA7BCDF)
                      : const Color(0xFF475569),
                ),
              ),
              for (final spd in [0.5, 1.0, 2.0, 3.0])
                ChoiceChip(
                  label: Text(
                    spd == 0.5 ? '0.5×' : '${spd.toInt()}×',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  selected: (provider.rideAnimationSpeed - spd).abs() < 0.01,
                  onSelected: (_) => provider.setRideAnimationSpeed(spd),
                ),
              SizedBox(
                width: 175,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$percent%',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppConstants.white
                            : AppConstants.navyBlue,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                        ),
                        child: Slider(
                          value: motion.progress.clamp(0.0, 1.0),
                          onChanged: provider.seekRideProgress,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ruas saat ini: ${motion.currentStreetName} '
            '(${AppHelpers.formatDistance(motion.currentSegmentDistanceMeters)}) • '
            'Tempuh ${AppHelpers.formatDistance(motion.traveledMeters)} • '
            'Sisa ${AppHelpers.formatDistance(motion.remainingMeters)} '
            '(${AppHelpers.formatDuration(motion.remainingMinutes)}) • $statusLabel',
            style: TextStyle(
              color: isDark
                  ? const Color(0xFFAAC0E4)
                  : const Color(0xFF475569),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Membangun badge nama jalan beserta jaraknya di setiap segmen jalan
  /// (dan setiap ~350 meter pada ruas jalan panjang) di sepanjang rute aktif.
  List<Marker> _buildRouteStreetMarkers(RouteModel route) {
    final result = <Marker>[];
    final shownPositions = <LatLng>[];

    bool tooClose(LatLng pt) {
      for (final existing in shownPositions) {
        if (AppHelpers.haversineDistanceMeters(existing, pt) < 75.0) {
          return true;
        }
      }
      return false;
    }

    double segmentDist = 0.0;
    String currentStreet = '';
    final segmentPoints = <LatLng>[];

    void flushSegment() {
      if (segmentPoints.length < 2 || currentStreet.isEmpty) return;
      final mid = segmentPoints[segmentPoints.length ~/ 2];
      if (tooClose(mid)) return;
      shownPositions.add(mid);
      result.add(
        _streetLabelMarker(
          point: mid,
          label: '$currentStreet (${AppHelpers.formatDistance(segmentDist)})',
          isPrimaryRoute: true,
        ),
      );
    }

    for (final edge in route.edges) {
      if (edge.streetName != currentStreet || segmentDist >= 350.0) {
        flushSegment();
        currentStreet = edge.streetName;
        segmentDist = 0.0;
        segmentPoints.clear();
      }
      segmentDist += edge.distanceMeters;
      segmentPoints.addAll(edge.geometry);
    }
    flushSegment();

    const corridorLabels = <(LatLng, String)>[
      (LatLng(-6.12028, 106.18830), 'Jl. Jenderal Sudirman (Kemang)'),
      (LatLng(-6.11978, 106.19720), 'Jl. Raya Serang–Jakarta (Pakupatan)'),
      (LatLng(-6.12390, 106.20170), 'Jl. Syekh Mohammad Nawawi Albantani'),
    ];

    for (final item in corridorLabels) {
      if (!tooClose(item.$1)) {
        result.add(
          _streetLabelMarker(
            point: item.$1,
            label: item.$2,
            isPrimaryRoute: false,
          ),
        );
      }
    }

    return result;
  }

  Marker _streetLabelMarker({
    required LatLng point,
    required String label,
    required bool isPrimaryRoute,
  }) {
    return Marker(
      point: point,
      width: 195,
      height: 26,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isPrimaryRoute
              ? AppConstants.white.withValues(alpha: 0.96)
              : AppConstants.lightBlue.withValues(alpha: 0.90),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isPrimaryRoute
                ? AppConstants.primaryBlue
                : const Color(0xFF8AA4CF),
            width: isPrimaryRoute ? 1.2 : 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 4,
            ),
          ],
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.8,
              fontWeight: isPrimaryRoute ? FontWeight.w800 : FontWeight.w600,
              color: AppConstants.navyBlue,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _mapToggleChip({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active
          ? AppConstants.navyBlue
          : AppConstants.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(999),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: active ? AppConstants.white : AppConstants.navyBlue,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active ? AppConstants.white : AppConstants.navyBlue,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _zoomButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppConstants.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(10),
      elevation: 3,
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: AppConstants.navyBlue, size: 20),
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      ),
    );
  }

  Widget _buildStartFinishMarker({
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required String title,
    required Color textColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 4,
              ),
            ],
          ),
          child: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 2.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
              ),
            ],
          ),
          child: Icon(icon, color: textColor, size: 16),
        ),
      ],
    );
  }
}

class _LandmarkBadge extends StatelessWidget {
  const _LandmarkBadge({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AppConstants.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppConstants.navyBlue),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 11, color: AppConstants.navyBlue),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: AppConstants.navyBlue,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: AppConstants.warningAmber,
            shape: BoxShape.circle,
            border: Border.all(color: AppConstants.navyBlue, width: 1.5),
          ),
        ),
      ],
    );
  }
}
