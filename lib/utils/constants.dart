import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Konstanta warna, koordinat, dan konfigurasi utama aplikasi JalurKita.
class AppConstants {
  AppConstants._();

  static const String appName = 'JalurKita';
  static const String appTagline = 'Navigasi Motor Berbasis Algoritma UCS';

  // Palet Warna Utama JalurKita
  static const Color navyBlue = Color(0xFF0B1F44);
  static const Color primaryBlue = Color(0xFF0755B8);
  static const Color white = Color(0xFFFFFFFF);
  static const Color lightBlue = Color(0xFFEAF3FF);
  static const Color green = Color(0xFF159B72);
  static const Color warningAmber = Color(0xFFEAB308);
  static const Color neutralGray = Color(0xFF94A3B8);
  static const Color dangerRed = Color(0xFFDC2626);

  // Palet Warna Mode Gelap
  static const Color darkBg = Color(0xFF071226);
  static const Color darkSurface = Color(0xFF0E1E3D);
  static const Color darkCard = Color(0xFF13274D);
  static const Color darkBorder = Color(0xFF233B6B);

  // Koordinat Awal & Tujuan Kota Serang (Referensi Google Maps & OpenStreetMap)
  // UNIBA: -6.1206588, 106.1911531
  // Rumah Kost Betah: -6.1191356, 106.1939924
  static const LatLng unibaLatLng = LatLng(-6.1206588, 106.1911531);
  static const LatLng rumahKostBetahLatLng = LatLng(-6.1191356, 106.1939924);
  static const LatLng kosanUnpamLatLng = LatLng(-6.121380, 106.205753);
  static const LatLng unpamCampusLatLng = LatLng(-6.122647, 106.205753);
  static const LatLng serangCenterLatLng = LatLng(-6.119900, 106.192600);

  // Informasi Alamat Baku
  static const String unibaName = 'Universitas Bina Bangsa (UNIBA)';
  static const String unibaAddress =
      'Jl. Raya Serang–Jakarta KM 3 No. 1B, Panancangan, Cipocok Jaya, Kota Serang';

  static const String rumahKostBetahName = 'Rumah Kost Betah';
  static const String rumahKostBetahAddress =
      'Jl. Masuk Rumah Kost Betah, Panancangan, Cipocok Jaya, Kota Serang, Banten';

  static const String kosanDefaultName = rumahKostBetahName;
  static const String kosanDefaultAddress = rumahKostBetahAddress;

  // Endpoint Overpass API & Nominatim OpenStreetMap
  static const String overpassUrl =
      'https://maps.mail.ru/osm/tools/overpass/api/interpreter';
  static const String overpassFallbackUrl =
      'https://overpass-api.de/api/interpreter';
  static const String nominatimSearchUrl =
      'https://nominatim.openstreetmap.org/search';
  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  // Endpoint Google Maps Platform (Routes API v2, Places API New, Geocoding API)
  static const String googleRoutesApiUrl =
      'https://routes.googleapis.com/directions/v2:computeRoutes';
  static const String googlePlacesTextSearchUrl =
      'https://places.googleapis.com/v1/places:searchText';
  static const String googleGeocodingUrl =
      'https://maps.googleapis.com/maps/api/geocode/json';

  // Warna pembeda jalur utama UCS dan alternatif rute (minimal 3 jalur berbeda warna)
  static const List<Color> alternativeRouteColors = [
    primaryBlue,        // Rute 1 (Optimal UCS): Biru Utama
    Color(0xFF159B72),  // Rute 2 (Alternatif 1): Hijau Zamrud
    Color(0xFFEA580C),  // Rute 3 (Alternatif 2): Oranye Terang
    Color(0xFF7C3AED),  // Rute 4 (Alternatif 3): Ungu
  ];

  // Bounding Box koridor Kota Serang (UNIBA - Kost Betah - Pakupatan - Kalodran - UNPAM)
  static const double serangMinLat = -6.130;
  static const double serangMaxLat = -6.114;
  static const double serangMinLon = 106.186;
  static const double serangMaxLon = 106.210;

  // Asset data jaringan jalan OpenStreetMap Kota Serang
  static const String bundledOsmAssetPath = 'assets/data/serang_osm_roads.json';

  // Kunci penyimpanan lokal (SharedPreferences)
  static const String historyStorageKey = 'jalurkita_route_history_v2';
  static const String favoritesStorageKey = 'jalurkita_favorite_locations_v2';
  static const String darkModeStorageKey = 'jalurkita_dark_mode_v2';
  static const String googleApiKeyStorageKey = 'jalurkita_google_api_key_v1';

  // Kecepatan rata-rata motor (km/jam) berdasarkan tipe jalan OSM
  static double motorcycleSpeedKmh(String highwayType) {
    switch (highwayType) {
      case 'trunk':
      case 'trunk_link':
      case 'primary':
      case 'primary_link':
        return 42.0;
      case 'secondary':
      case 'secondary_link':
        return 36.0;
      case 'tertiary':
      case 'tertiary_link':
        return 30.0;
      case 'unclassified':
        return 26.0;
      case 'residential':
        return 22.0;
      case 'service':
        return 18.0;
      case 'living_street':
      default:
        return 16.0;
    }
  }
}
