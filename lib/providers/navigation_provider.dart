import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/location_model.dart';
import '../models/route_model.dart';
import '../services/google_routes_service.dart';
import '../services/location_service.dart';
import '../services/map_service.dart';
import '../services/routing_service.dart';
import '../utils/google_maps_loader.dart' as gmaps_loader;
import '../utils/helpers.dart';
import '../utils/route_motion_helper.dart';
import '../utils/ucs_diagram_builder.dart';

/// Target mode pemilihan titik langsung dengan mengklik peta interaktif.
enum MapPickTarget {
  none,
  start,
  end,
}

/// State Management utama JalurKita menggunakan ChangeNotifier (Provider).
/// Mengelola graf OpenStreetMap, pencarian rute UCS, simulasi step-by-step,
/// lokasi GPS, riwayat perjalanan, lokasi favorit, dan tema terang/gelap.
class NavigationProvider extends ChangeNotifier {
  NavigationProvider({
    MapService? mapService,
    RoutingService? routingService,
    LocationService? locationService,
    GoogleRoutesService? googleRoutesService,
    this.enableNetworkTiles = true,
  })  : _mapService = mapService ?? MapService(),
        _routingService = routingService ?? const RoutingService(),
        _locationService = locationService ?? const LocationService(),
        _googleRoutesService = googleRoutesService ?? GoogleRoutesService() {
    _startLocation = LocationService.defaultStartLocation();
    _endLocation = LocationService.defaultGoalLocation();
    _favorites = LocationService.presetSerangLocations()
        .where((e) => e.isFavorite)
        .toList();
    _trafficSummary = RealTimeTrafficSummary(
      isLiveApi: false,
      conditionLabel: 'Graf Lokal / Simulasi Kecepatan (1.0×)',
      delayFactor: 1.0,
      sourceLabel: 'OpenStreetMap Lokal (Belum Terhubung Google API)',
      updatedAt: DateTime.now(),
      notes:
          'Tambahkan Google Maps API Key untuk mengaktifkan peta Google Maps & lalu lintas real-time.',
    );
  }

  final MapService _mapService;
  final RoutingService _routingService;
  final LocationService _locationService;
  final GoogleRoutesService _googleRoutesService;

  /// Dapat dimatikan saat widget testing agar tidak melakukan request tile HTTP.
  final bool enableNetworkTiles;

  int _selectedNavIndex = 0;
  bool _isDarkMode = false;
  bool _isLoadingGraph = true;
  bool _isSyncingOsm = false;
  bool _isLocatingUser = false;
  bool _isSearchingAddress = false;
  bool _isFetchingGoogleRoutes = false;
  String? _statusMessage;
  String? _errorMessage;

  String _googleApiKey = '';
  bool _isGoogleMapsSdkReady = false;
  bool _preferGoogleMaps = true;
  bool _showGoogleTrafficLayer = true;
  late RealTimeTrafficSummary _trafficSummary;

  RoadGraph? _bundledFallbackGraph;
  RoadGraph? _roadGraph;
  late LocationModel _startLocation;
  late LocationModel _endLocation;
  LocationModel? _userGpsLocation;
  MapPickTarget _mapPickTarget = MapPickTarget.none;

  CostMetric _costMetric = CostMetric.travelTime;
  double _speedMultiplier = 1.0;
  List<RouteModel> _routes = const [];
  int _selectedRouteIndex = 0;
  UcsDiagramBundle? _diagramBundle;
  bool _useDiagramMode = true;

  List<RouteModel> _history = const [];
  List<LocationModel> _favorites = const [];
  List<LocationModel> _addressSearchResults = const [];

  // Kontrol simulasi step-by-step untuk halaman Graf UCS & Simulasi
  Timer? _simulationTimer;
  int _simulationStepIndex = 0;
  bool _isSimulating = false;
  int _simulationDelayMs = 700;

  // Kontrol animasi simulasi navigasi motor di atas peta
  Timer? _rideTimer;
  double _rideProgress = 0.0;
  RideNavigationStatus _rideStatus = RideNavigationStatus.ready;
  double _rideAnimationSpeed = 1.0;

  // Getters
  int get selectedNavIndex => _selectedNavIndex;
  bool _showAllRoutesOnMap = true;

  bool get isDarkMode => _isDarkMode;
  bool get isLoadingGraph => _isLoadingGraph;
  bool get isSyncingOsm => _isSyncingOsm;
  bool get isLocatingUser => _isLocatingUser;
  bool get isSearchingAddress => _isSearchingAddress;
  bool get isFetchingGoogleRoutes => _isFetchingGoogleRoutes;
  String? get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  String get googleApiKey => _googleApiKey;
  bool get hasGoogleApiKey => _googleApiKey.trim().isNotEmpty;
  bool get isGoogleMapsSdkReady => _isGoogleMapsSdkReady;
  bool get preferGoogleMaps => _preferGoogleMaps;
  bool get showGoogleTrafficLayer => _showGoogleTrafficLayer;
  bool get showAllRoutesOnMap => _showAllRoutesOnMap;
  bool get isUsingGoogleMapsBasemap =>
      _preferGoogleMaps && _isGoogleMapsSdkReady && enableNetworkTiles;
  RealTimeTrafficSummary get trafficSummary => _trafficSummary;

  RoadGraph? get roadGraph => _roadGraph;
  LocationModel get startLocation => _startLocation;
  LocationModel get endLocation => _endLocation;
  LocationModel? get userGpsLocation => _userGpsLocation;
  MapPickTarget get mapPickTarget => _mapPickTarget;

  CostMetric get costMetric => _costMetric;
  double get speedMultiplier => _speedMultiplier;
  List<RouteModel> get routes => _routes;
  int get selectedRouteIndex => _selectedRouteIndex;
  RouteModel? get activeRoute =>
      _routes.isEmpty ? null : _routes[_selectedRouteIndex.clamp(0, _routes.length - 1)];
  UcsDiagramBundle? get diagramBundle => _diagramBundle;
  bool get useDiagramMode => _useDiagramMode;

  List<UcsStepRecord> get activeSimulationSteps {
    if (_useDiagramMode && _diagramBundle != null) {
      return _diagramBundle!.diagramRoute.steps;
    }
    return activeRoute?.steps ?? const <UcsStepRecord>[];
  }

  void setUseDiagramMode(bool value) {
    if (_useDiagramMode == value) return;
    _pauseTimerOnly();
    _isSimulating = false;
    _useDiagramMode = value;
    final steps = activeSimulationSteps;
    _simulationStepIndex = steps.isEmpty ? 0 : steps.length - 1;
    notifyListeners();
  }

  List<RouteModel> get history => _history;
  List<LocationModel> get favorites => _favorites;
  List<LocationModel> get addressSearchResults => _addressSearchResults;

  int get simulationStepIndex => _simulationStepIndex;
  bool get isSimulating => _isSimulating;
  int get simulationDelayMs => _simulationDelayMs;

  double get rideProgress => _rideProgress;
  RideNavigationStatus get rideStatus => _rideStatus;
  double get rideAnimationSpeed => _rideAnimationSpeed;

  RouteMotionSnapshot? get currentRideMotion {
    final route = activeRoute;
    if (route == null) return null;
    return RouteMotionCalculator.evaluate(
      route: route,
      progress: _rideProgress,
    );
  }

  UcsStepRecord? get currentSimulationStep {
    final steps = activeSimulationSteps;
    if (steps.isEmpty) return null;
    return steps[_simulationStepIndex.clamp(0, steps.length - 1)];
  }

  /// Inisialisasi data graf Kota Serang, konfigurasi Google Maps API, dan preferensi lokal.
  Future<void> initialize() async {
    _isLoadingGraph = true;
    notifyListeners();

    try {
      _isDarkMode = await _routingService.loadDarkMode();
      _history = await _routingService.loadHistory();
      _favorites = await _routingService.loadFavorites(_favorites);

      // Muat graf jalan Kota Serang sebagai fondasi & fallback offline-ready.
      _bundledFallbackGraph = await _mapService.loadBundledSerangGraph();
      _roadGraph = _bundledFallbackGraph;

      // Periksa API Key Google Maps dari web/index.html atau SharedPreferences.
      final bundledKey = gmaps_loader.getBundledGoogleApiKey();
      final savedKey = await _routingService.loadGoogleApiKey();
      _googleApiKey = bundledKey.isNotEmpty ? bundledKey : savedKey;

      if (enableNetworkTiles && _googleApiKey.isNotEmpty) {
        _isGoogleMapsSdkReady =
            await gmaps_loader.loadGoogleMapsSdk(_googleApiKey);
      } else {
        _isGoogleMapsSdkReady = gmaps_loader.isGoogleMapsSdkReady();
      }

      _snapEndpointsToGraph();
      _runRoutingInternal(saveHistory: false);

      // Jika Google API Key aktif, coba sinkronkan rute & lalu lintas real-time dari Routes API.
      if (enableNetworkTiles && _googleApiKey.isNotEmpty) {
        await _tryEnrichWithGoogleRoutesApi(silentError: true);
      }

      _statusMessage =
          'Graf jalan Kota Serang (${_roadGraph!.nodes.length} simpul, '
          '${_roadGraph!.allEdges.length} segmen jalan) siap digunakan.';
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Gagal memuat graf awal: $e';
    } finally {
      _isLoadingGraph = false;
      notifyListeners();
    }
  }

  /// Menyimpan & mengaktifkan Google Maps API Key secara langsung dari UI aplikasi.
  Future<bool> configureGoogleApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    _googleApiKey = trimmed;
    await _routingService.saveGoogleApiKey(trimmed);

    if (trimmed.isEmpty) {
      _isGoogleMapsSdkReady = false;
      _roadGraph = _bundledFallbackGraph ?? _roadGraph;
      _snapEndpointsToGraph();
      _updateOfflineTrafficSummary();
      _runRoutingInternal(saveHistory: false);
      _statusMessage =
          'API Key Google Maps dihapus. Peta kembali menggunakan OpenStreetMap & graf lokal.';
      notifyListeners();
      return false;
    }

    _isFetchingGoogleRoutes = true;
    _statusMessage = 'Memuat Google Maps JavaScript API & menguji Routes API...';
    notifyListeners();

    final sdkLoaded = enableNetworkTiles
        ? await gmaps_loader.loadGoogleMapsSdk(trimmed)
        : false;
    _isGoogleMapsSdkReady = sdkLoaded;

    final routesOk = await _tryEnrichWithGoogleRoutesApi(silentError: false);
    _isFetchingGoogleRoutes = false;

    if (sdkLoaded || routesOk) {
      _preferGoogleMaps = true;
      _errorMessage = null;
      _statusMessage = sdkLoaded && routesOk
          ? 'Google Maps API & Routes API aktif! Rute UCS diperbarui dengan lalu lintas real-time.'
          : (sdkLoaded
              ? 'Google Maps API aktif. Cek izin Routes API di Google Cloud Console.'
              : 'Google Routes API terhubung ke graf UCS.');
    }
    notifyListeners();
    return sdkLoaded || routesOk;
  }

  void setPreferGoogleMaps(bool value) {
    if (_preferGoogleMaps == value) return;
    _preferGoogleMaps = value;
    notifyListeners();
  }

  void setShowGoogleTrafficLayer(bool value) {
    if (_showGoogleTrafficLayer == value) return;
    _showGoogleTrafficLayer = value;
    notifyListeners();
  }

  void setShowAllRoutesOnMap(bool value) {
    if (_showAllRoutesOnMap == value) return;
    _showAllRoutesOnMap = value;
    notifyListeners();
  }

  /// Mengganti halaman aktif pada sidebar/navbar dashboard.
  void setNavIndex(int index) {
    _selectedNavIndex = index;
    notifyListeners();
  }

  /// Mengaktifkan atau menonaktifkan mode gelap.
  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    await _routingService.saveDarkMode(_isDarkMode);
  }

  /// Mengubah mode pemilihan titik lewat klik peta.
  void setMapPickTarget(MapPickTarget target) {
    _mapPickTarget = _mapPickTarget == target ? MapPickTarget.none : target;
    if (_mapPickTarget == MapPickTarget.start) {
      _statusMessage = 'Klik titik mana saja pada peta untuk menentukan Lokasi Awal.';
    } else if (_mapPickTarget == MapPickTarget.end) {
      _statusMessage = 'Klik titik mana saja pada peta untuk menentukan Lokasi Tujuan (Kosan).';
    } else {
      _statusMessage = null;
    }
    notifyListeners();
  }

  /// Menangani klik pada peta untuk memilih lokasi awal/tujuan dan memperbarui rute UCS.
  void handleMapTap(LatLng tappedLatLng) {
    if (_mapPickTarget == MapPickTarget.none) return;

    final snappedId = _roadGraph?.findNearestNodeId(tappedLatLng);
    final snappedNode = snappedId != null ? _roadGraph?.nodes[snappedId] : null;
    final streetDesc = snappedNode?.streetHint.isNotEmpty == true
        ? 'dekat ${snappedNode!.streetHint}'
        : 'Titik Peta Kota Serang';

    if (_mapPickTarget == MapPickTarget.start) {
      _startLocation = LocationModel(
        id: 'map_start_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Titik Awal Peta ($streetDesc)',
        address: 'Koordinat ${AppHelpers.formatCoord(tappedLatLng)}',
        latitude: tappedLatLng.latitude,
        longitude: tappedLatLng.longitude,
        isEditable: true,
        snappedNodeId: snappedId,
      );
      _statusMessage = 'Lokasi awal diperbarui melalui peta ($streetDesc).';
    } else {
      _endLocation = LocationModel(
        id: 'map_end_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Kosan / Tujuan ($streetDesc)',
        address: 'Koordinat ${AppHelpers.formatCoord(tappedLatLng)} (Dapat diedit)',
        latitude: tappedLatLng.latitude,
        longitude: tappedLatLng.longitude,
        isEditable: true,
        snappedNodeId: snappedId,
      );
      _statusMessage = 'Lokasi tujuan diperbarui melalui peta ($streetDesc).';
    }

    _mapPickTarget = MapPickTarget.none;
    calculateRoute(saveToHistory: true);
  }

  /// Memperbarui lokasi awal dari pilihan alamat/preset.
  void setStartLocation(LocationModel location, {bool recalculate = true}) {
    _startLocation = location;
    _snapEndpointsToGraph();
    if (recalculate) {
      calculateRoute(saveToHistory: true);
    } else {
      notifyListeners();
    }
  }

  /// Memperbarui lokasi tujuan (termasuk koordinat kosan yang dapat diedit).
  void setEndLocation(LocationModel location, {bool recalculate = true}) {
    _endLocation = location;
    _snapEndpointsToGraph();
    if (recalculate) {
      calculateRoute(saveToHistory: true);
    } else {
      notifyListeners();
    }
  }

  /// Memperbarui koordinat kosan / tujuan secara manual.
  void updateGoalCoordinates({
    required double latitude,
    required double longitude,
    String? name,
    String? address,
  }) {
    _endLocation = _endLocation.copyWith(
      name: (name != null && name.trim().isNotEmpty) ? name.trim() : null,
      address: (address != null && address.trim().isNotEmpty)
          ? address.trim()
          : 'Koordinat khusus (${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)})',
      latitude: latitude,
      longitude: longitude,
      isEditable: true,
      snappedNodeId: _roadGraph?.findNearestNodeId(LatLng(latitude, longitude)),
    );
    _statusMessage = 'Koordinat tujuan (Kosan) berhasil diperbarui.';
    calculateRoute(saveToHistory: true);
  }

  /// Menukar posisi titik awal dan tujuan.
  void swapLocations() {
    final oldStart = _startLocation;
    _startLocation = _endLocation;
    _endLocation = oldStart;
    _snapEndpointsToGraph();
    _statusMessage = 'Lokasi awal dan tujuan ditukar.';
    calculateRoute(saveToHistory: true);
  }

  /// Mengubah metrik bobot biaya UCS (Waktu Tempuh Motor vs Jarak).
  void setCostMetric(CostMetric metric) {
    if (_costMetric == metric) return;
    _costMetric = metric;
    calculateRoute(saveToHistory: false);
  }

  /// Mengubah faktor kondisi lalu lintas / simulasi kecepatan berkendara motor.
  void setSpeedMultiplier(double multiplier) {
    _speedMultiplier = multiplier;
    if (!_trafficSummary.isLiveApi) {
      _updateOfflineTrafficSummary();
    }
    calculateRoute(saveToHistory: false);
  }

  void _updateOfflineTrafficSummary() {
    final condition = _speedMultiplier < 0.9
        ? 'Padat / Macet (Simulasi $_speedMultiplier×)'
        : (_speedMultiplier > 1.1
            ? 'Lancar (Simulasi $_speedMultiplier×)'
            : 'Normal (Simulasi $_speedMultiplier×)');
    _trafficSummary = RealTimeTrafficSummary(
      isLiveApi: false,
      conditionLabel: condition,
      delayFactor: 1.0 / (_speedMultiplier <= 0 ? 1.0 : _speedMultiplier),
      sourceLabel: _googleApiKey.isEmpty
          ? 'Graf Lokal OSM (Simulasi Kondisi Lalu Lintas)'
          : 'Fallback Graf Lokal (Routes API Offline/Terbatas)',
      updatedAt: DateTime.now(),
      notes:
          'Bobot jalan dihitung dari panjang ruas & kecepatan berkendara. '
          'Tambahkan Google API Key untuk lalu lintas real-time TRAFFIC_AWARE.',
    );
  }

  /// Memperbarui data lalu lintas (Google Routes API bila API Key tersedia)
  /// dan menjalankan ulang perhitungan algoritma UCS.
  Future<void> refreshLiveTrafficAndRecalculate() async {
    if (_googleApiKey.isNotEmpty && enableNetworkTiles) {
      _isFetchingGoogleRoutes = true;
      _statusMessage =
          'Memperbarui kondisi lalu lintas real-time dari Google Routes API...';
      notifyListeners();

      await _tryEnrichWithGoogleRoutesApi(silentError: false);
      _isFetchingGoogleRoutes = false;
      notifyListeners();
      return;
    }

    _updateOfflineTrafficSummary();
    await calculateRoute(saveToHistory: false);
    _statusMessage =
        'Rute UCS diperbarui dengan kondisi lalu lintas lokal (${_trafficSummary.conditionLabel}).';
    notifyListeners();
  }

  Future<bool> _tryEnrichWithGoogleRoutesApi({bool silentError = false}) async {
    if (_googleApiKey.trim().isEmpty) return false;
    try {
      final payload = await _googleRoutesService.fetchRoutesAsUcsGraph(
        apiKey: _googleApiKey,
        start: _startLocation,
        end: _endLocation,
      );
      _roadGraph = payload.graph;
      _trafficSummary = payload.trafficSummary;
      _startLocation = _startLocation.copyWith(snappedNodeId: payload.startNodeId);
      _endLocation = _endLocation.copyWith(snappedNodeId: payload.goalNodeId);
      _runRoutingInternal(saveHistory: false);
      return true;
    } catch (e) {
      if (_bundledFallbackGraph != null) {
        _roadGraph = _bundledFallbackGraph;
        _snapEndpointsToGraph();
        _updateOfflineTrafficSummary();
        _runRoutingInternal(saveHistory: false);
      }
      if (!silentError) {
        _errorMessage =
            'Routes API tidak dapat dijangkau ($e). Menggunakan graf jalan lokal + UCS.';
      }
      return false;
    }
  }

  /// Memilih rute alternatif tertentu dari daftar rute.
  void selectRouteIndex(int index) {
    if (index < 0 || index >= _routes.length) return;
    _selectedRouteIndex = index;
    resetSimulation();
    resetRideNavigation();
    notifyListeners();
  }

  /// Menjalankan perhitungan rute UCS (dengan Routes API jika aktif) dan opsional menyimpan ke riwayat.
  Future<void> calculateRoute({bool saveToHistory = true}) async {
    if (_roadGraph == null) return;

    if (enableNetworkTiles && _googleApiKey.isNotEmpty) {
      _isFetchingGoogleRoutes = true;
      notifyListeners();
      await _tryEnrichWithGoogleRoutesApi(silentError: true);
      _isFetchingGoogleRoutes = false;
    } else {
      // Pastikan menggunakan graf jalan lengkap jika sebelumnya pakai graf API sementara.
      if (_bundledFallbackGraph != null &&
          _roadGraph!.sourceDescription.contains('Google Routes API')) {
        _roadGraph = _bundledFallbackGraph;
        _snapEndpointsToGraph();
      }
      _runRoutingInternal(saveHistory: saveToHistory);
    }
    notifyListeners();

    if (saveToHistory && activeRoute != null && activeRoute!.isReachable) {
      _history = await _routingService.saveHistoryItem(activeRoute!);
      notifyListeners();
    }
  }

  void _runRoutingInternal({required bool saveHistory}) {
    if (_roadGraph == null) return;
    _pauseTimerOnly();
    _stopRideTimerOnly();

    _routes = _routingService.calculateRoutes(
      graph: _roadGraph!,
      start: _startLocation,
      end: _endLocation,
      metric: _costMetric,
      speedMultiplier: _speedMultiplier,
      maxAlternatives: 3,
    );
    _selectedRouteIndex = 0;

    _diagramBundle = UcsDiagramBuilder.buildFromDashboardRoutes(
      fullGraph: _roadGraph!,
      dashboardRoutes: _routes,
      startLocation: _startLocation,
      endLocation: _endLocation,
      metric: _costMetric,
      speedMultiplier: _speedMultiplier,
    );

    final steps = activeSimulationSteps;
    _simulationStepIndex = steps.isEmpty ? 0 : steps.length - 1;
    _isSimulating = false;
    _rideProgress = 0.0;
    _rideStatus = RideNavigationStatus.ready;
    _errorMessage = null;
  }

  void _snapEndpointsToGraph() {
    if (_roadGraph == null) return;
    final startSnap = _roadGraph!.findNearestNodeId(_startLocation.latLng);
    final endSnap = _roadGraph!.findNearestNodeId(_endLocation.latLng);
    _startLocation = _startLocation.copyWith(snappedNodeId: startSnap);
    _endLocation = _endLocation.copyWith(snappedNodeId: endSnap);
  }

  /// Mengambil posisi GPS pengguna saat ini melalui Geolocator dan menjadikannya lokasi awal.
  Future<void> useCurrentLocationAsStart() async {
    _isLocatingUser = true;
    _errorMessage = null;
    notifyListeners();

    final result = await _locationService.getCurrentLocation();
    _isLocatingUser = false;

    if (result.isSuccess && result.location != null) {
      _userGpsLocation = result.location;
      _startLocation = result.location!;
      _snapEndpointsToGraph();
      _statusMessage = 'Lokasi GPS saat ini berhasil digunakan sebagai titik awal.';
      await calculateRoute(saveToHistory: true);
    } else {
      _errorMessage = result.errorMessage;
      notifyListeners();
    }
  }

  /// Mengambil data jaringan jalan terbaru dari OpenStreetMap Overpass API.
  Future<void> syncLiveOpenStreetMapData() async {
    _isSyncingOsm = true;
    _errorMessage = null;
    _statusMessage = 'Mengambil jaringan jalan terbaru dari Overpass API OpenStreetMap...';
    notifyListeners();

    try {
      final liveGraph = await _mapService.fetchLiveOverpassSerangGraph();
      _roadGraph = liveGraph;
      _snapEndpointsToGraph();
      _runRoutingInternal(saveHistory: false);
      _statusMessage =
          'Berhasil sinkronisasi Overpass API: ${liveGraph.nodes.length} simpul jalan.';
    } catch (e) {
      _errorMessage =
          'Overpass API sedang sibuk atau offline ($e). Menggunakan graf lokal terbundel.';
    } finally {
      _isSyncingOsm = false;
      notifyListeners();
    }
  }

  /// Mengimpor data JSON OpenStreetMap kustom yang ditempel pengguna.
  Future<bool> importCustomOsmJson(String rawJson) async {
    try {
      final imported = _mapService.parseOverpassJson(
        rawJson,
        sourceDescription: 'Data Impor OpenStreetMap Pengguna',
      );
      _roadGraph = imported;
      _snapEndpointsToGraph();
      _runRoutingInternal(saveHistory: false);
      _statusMessage =
          'Berhasil mengimpor graf OSM (${imported.nodes.length} simpul, '
          '${imported.allEdges.length} segmen).';
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal mengimpor JSON OSM: $e';
      notifyListeners();
      return false;
    }
  }

  /// Mencari alamat di sekitar Kota Serang (Nominatim + fallback preset lokal).
  Future<void> searchAddress(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _addressSearchResults = const [];
      notifyListeners();
      return;
    }

    _isSearchingAddress = true;
    notifyListeners();

    final lower = trimmed.toLowerCase();
    final localMatches = LocationService.presetSerangLocations()
        .where(
          (loc) =>
              loc.name.toLowerCase().contains(lower) ||
              loc.address.toLowerCase().contains(lower),
        )
        .toList();

    try {
      List<LocationModel> remote = const [];
      if (_googleApiKey.isNotEmpty && enableNetworkTiles) {
        try {
          remote = await _googleRoutesService.searchPlaces(
            apiKey: _googleApiKey,
            query: trimmed,
          );
        } catch (_) {
          remote = const [];
        }
      }
      if (remote.isEmpty) {
        remote = await _mapService.searchAddressNominatim(trimmed);
      }
      final combined = <LocationModel>[...localMatches];
      for (final item in remote) {
        if (!combined.any((c) => c.name == item.name)) {
          combined.add(item);
        }
      }
      _addressSearchResults = combined;
    } catch (_) {
      _addressSearchResults = localMatches;
    } finally {
      _isSearchingAddress = false;
      notifyListeners();
    }
  }

  void clearAddressResults() {
    _addressSearchResults = const [];
    notifyListeners();
  }

  /// Menyimpan atau menghapus suatu lokasi dari daftar favorit.
  Future<void> toggleFavoriteLocation(LocationModel location) async {
    final existingIdx =
        _favorites.indexWhere((f) => f.id == location.id || f.name == location.name);
    if (existingIdx >= 0) {
      _favorites = List<LocationModel>.from(_favorites)..removeAt(existingIdx);
      _statusMessage = '"${location.name}" dihapus dari favorit.';
    } else {
      _favorites = [
        location.copyWith(isFavorite: true),
        ..._favorites,
      ];
      _statusMessage = '"${location.name}" disimpan ke lokasi favorit.';
    }
    notifyListeners();
    await _routingService.saveFavorites(_favorites);
  }

  bool isLocationFavorited(LocationModel location) {
    return _favorites.any(
      (f) => f.id == location.id || f.name == location.name,
    );
  }

  /// Menghapus seluruh riwayat pencarian rute.
  Future<void> clearHistory() async {
    await _routingService.clearHistory();
    _history = const [];
    _statusMessage = 'Riwayat perjalanan telah dibersihkan.';
    notifyListeners();
  }

  /// Memuat ulang perjalanan dari riwayat ke peta utama & menjalankan UCS.
  void replayHistoryItem(RouteModel item) {
    _startLocation = item.startLocation;
    _endLocation = item.endLocation;
    _costMetric = item.costMetric;
    _snapEndpointsToGraph();
    _runRoutingInternal(saveHistory: false);
    _selectedNavIndex = 0;
    _statusMessage =
        'Memuat ulang rute ${item.startLocation.name} → ${item.endLocation.name}.';
    notifyListeners();
  }

  /// Mengembalikan lokasi awal, tujuan, kecepatan, dan graf ke default UNIBA -> Kosan Depan UNPAM.
  Future<void> resetJourney() async {
    _pauseTimerOnly();
    _startLocation = LocationService.defaultStartLocation();
    _endLocation = LocationService.defaultGoalLocation();
    _speedMultiplier = 1.0;
    _costMetric = CostMetric.travelTime;
    _mapPickTarget = MapPickTarget.none;
    _addressSearchResults = const [];
    _roadGraph = await _mapService.loadBundledSerangGraph();
    _snapEndpointsToGraph();
    _runRoutingInternal(saveHistory: false);
    _statusMessage =
        'Perjalanan direset ke rute default: UNIBA → Rumah Kost Betah.';
    _errorMessage = null;
    notifyListeners();
  }

  // ==================== KONTROL SIMULASI GRAF UCS ====================

  void startSimulation() {
    final steps = activeSimulationSteps;
    if (steps.isEmpty) return;

    _pauseTimerOnly();
    _simulationStepIndex = 0;
    _isSimulating = true;
    notifyListeners();

    _startSimulationTimer();
  }

  void pauseSimulation() {
    _pauseTimerOnly();
    _isSimulating = false;
    notifyListeners();
  }

  void resumeSimulation() {
    final steps = activeSimulationSteps;
    if (steps.isEmpty) return;
    if (_simulationStepIndex >= steps.length - 1) {
      _simulationStepIndex = 0;
    }
    _isSimulating = true;
    notifyListeners();
    _startSimulationTimer();
  }

  void resetSimulation() {
    _pauseTimerOnly();
    _simulationStepIndex = 0;
    _isSimulating = false;
    notifyListeners();
  }

  void nextSimulationStep() {
    final steps = activeSimulationSteps;
    if (steps.isEmpty) return;
    _pauseTimerOnly();
    _isSimulating = false;
    if (_simulationStepIndex < steps.length - 1) {
      _simulationStepIndex++;
    }
    notifyListeners();
  }

  void jumpToSimulationStep(int index) {
    final steps = activeSimulationSteps;
    if (steps.isEmpty) return;
    _pauseTimerOnly();
    _isSimulating = false;
    _simulationStepIndex = index.clamp(0, steps.length - 1);
    notifyListeners();
  }

  void setSimulationDelayMs(int delayMs) {
    _simulationDelayMs = delayMs;
    if (_isSimulating) {
      _pauseTimerOnly();
      _startSimulationTimer();
    }
    notifyListeners();
  }

  void _startSimulationTimer() {
    _simulationTimer = Timer.periodic(
      Duration(milliseconds: _simulationDelayMs),
      (timer) {
        final steps = activeSimulationSteps;
        if (steps.isEmpty || _simulationStepIndex >= steps.length - 1) {
          timer.cancel();
          _isSimulating = false;
          notifyListeners();
          return;
        }
        _simulationStepIndex++;
        notifyListeners();
      },
    );
  }

  void _pauseTimerOnly() {
    _simulationTimer?.cancel();
    _simulationTimer = null;
  }

  // ==================== KONTROL NAVIGASI MOTOR DI PETA ====================

  /// Memulai simulasi navigasi motor dari titik awal mengikuti rute UCS.
  void startRideNavigation() {
    final route = activeRoute;
    if (route == null || !route.isReachable || route.edges.isEmpty) return;

    _stopRideTimerOnly();
    _rideProgress = 0.0;
    _rideStatus = RideNavigationStatus.navigating;
    notifyListeners();
    _startRideTimer();
  }

  /// Menjeda pergerakan motor sementara di posisi terakhir.
  void pauseRideNavigation() {
    if (_rideStatus != RideNavigationStatus.navigating) return;
    _stopRideTimerOnly();
    _rideStatus = RideNavigationStatus.paused;
    notifyListeners();
  }

  /// Melanjutkan kembali pergerakan motor dari posisi saat dijeda.
  void resumeRideNavigation() {
    final route = activeRoute;
    if (route == null || !route.isReachable || route.edges.isEmpty) return;
    if (_rideProgress >= 1.0) {
      startRideNavigation();
      return;
    }
    _stopRideTimerOnly();
    _rideStatus = RideNavigationStatus.navigating;
    notifyListeners();
    _startRideTimer();
  }

  /// Mengembalikan ikon motor ke titik awal perjalanan.
  void resetRideNavigation() {
    _stopRideTimerOnly();
    _rideProgress = 0.0;
    _rideStatus = RideNavigationStatus.ready;
    notifyListeners();
  }

  /// Mengatur kecepatan animasi pergerakan motor (0.5x, 1.0x, 2.0x, 3.0x).
  void setRideAnimationSpeed(double speed) {
    _rideAnimationSpeed = speed;
    notifyListeners();
  }

  /// Menggeser progres simulasi perjalanan secara manual via slider.
  void seekRideProgress(double progress) {
    final route = activeRoute;
    if (route == null || !route.isReachable) return;
    final clamped = progress.clamp(0.0, 1.0);
    _rideProgress = clamped;
    if (clamped >= 1.0) {
      _stopRideTimerOnly();
      _rideStatus = RideNavigationStatus.arrived;
    } else if (_rideStatus == RideNavigationStatus.arrived) {
      _rideStatus = RideNavigationStatus.paused;
    }
    notifyListeners();
  }

  void _startRideTimer() {
    const tickMs = 40;
    _rideTimer = Timer.periodic(
      const Duration(milliseconds: tickMs),
      (timer) {
        final route = activeRoute;
        if (route == null || !route.isReachable) {
          timer.cancel();
          _rideStatus = RideNavigationStatus.ready;
          notifyListeners();
          return;
        }

        // Durasi dasar animasi berbanding proporsional dengan panjang rute (min 8s, max 24s)
        final baseDurationSeconds =
            (route.totalDistanceMeters / 65.0).clamp(8.0, 24.0);
        final stepDelta =
            (tickMs / 1000.0) * _rideAnimationSpeed / baseDurationSeconds;

        _rideProgress = (_rideProgress + stepDelta).clamp(0.0, 1.0);
        if (_rideProgress >= 1.0) {
          timer.cancel();
          _rideStatus = RideNavigationStatus.arrived;
          _statusMessage =
              'Simulasi navigasi motor tiba di ${route.endLocation.name} '
              '(${AppHelpers.formatDistance(route.totalDistanceMeters)}).';
        }
        notifyListeners();
      },
    );
  }

  void _stopRideTimerOnly() {
    _rideTimer?.cancel();
    _rideTimer = null;
  }

  void clearNotifications() {
    _statusMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _pauseTimerOnly();
    _stopRideTimerOnly();
    super.dispose();
  }
}
