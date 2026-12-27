import 'package:geolocator/geolocator.dart';

import '../models/location_model.dart';
import '../utils/constants.dart';

/// Hasil permintaan posisi GPS/Geolocation pengguna.
class UserLocationResult {
  const UserLocationResult({
    this.location,
    this.errorMessage,
  });

  final LocationModel? location;
  final String? errorMessage;

  bool get isSuccess => location != null;
}

/// Layanan lokasi untuk titik awal/tujuan baku Kota Serang serta
/// pengambilan posisi pengguna secara langsung melalui package Geolocator.
class LocationService {
  const LocationService();

  static LocationModel defaultStartLocation() {
    return LocationModel(
      id: 'uniba_serang',
      name: AppConstants.unibaName,
      address: AppConstants.unibaAddress,
      latitude: AppConstants.unibaLatLng.latitude,
      longitude: AppConstants.unibaLatLng.longitude,
      isEditable: false,
      isFavorite: true,
    );
  }

  static LocationModel defaultGoalLocation() {
    return LocationModel(
      id: 'rumah_kost_betah',
      name: AppConstants.rumahKostBetahName,
      address: AppConstants.rumahKostBetahAddress,
      latitude: AppConstants.rumahKostBetahLatLng.latitude,
      longitude: AppConstants.rumahKostBetahLatLng.longitude,
      isEditable: true,
      isFavorite: true,
    );
  }

  /// Daftar lokasi referensi & tujuan Kota Serang yang siap dipilih di Dashboard.
  static List<LocationModel> presetSerangLocations() {
    return [
      defaultStartLocation(),
      defaultGoalLocation(),
      LocationModel(
        id: 'kosan_depan_unpam',
        name: 'Kosan Depan UNPAM Kampus Serang',
        address:
            'Jl. Lintas Serang–Jakarta, Kp. Malandang, Kelodran, Walantaka, Kota Serang',
        latitude: AppConstants.kosanUnpamLatLng.latitude,
        longitude: AppConstants.kosanUnpamLatLng.longitude,
        isEditable: true,
        isFavorite: true,
      ),
      LocationModel(
        id: 'unpam_kampus_serang',
        name: 'Universitas Pamulang (UNPAM) Kampus Serang',
        address:
            'Jl. Raya Serang–Jakarta, Kalodran, Walantaka, Kota Serang, Banten',
        latitude: AppConstants.unpamCampusLatLng.latitude,
        longitude: AppConstants.unpamCampusLatLng.longitude,
        isEditable: false,
        isFavorite: true,
      ),
      const LocationModel(
        id: 'terminal_pakupatan',
        name: 'Terminal Pakupatan Serang',
        address: 'Jl. Raya Serang–Jakarta, Panancangan, Cipocok Jaya, Serang',
        latitude: -6.120046,
        longitude: 106.196832,
        isEditable: false,
      ),
      const LocationModel(
        id: 'simpang_nawawi_kalodran',
        name: 'Simpang Jl. Syekh Nawawi – Kalodran',
        address: 'Pertigaan Kalodran, Walantaka, Kota Serang',
        latitude: -6.120325,
        longitude: 106.201793,
        isEditable: false,
      ),
      const LocationModel(
        id: 'simpang_kemang_sudirman',
        name: 'Koridor Jl. Jenderal Sudirman (Kemang)',
        address: 'Panancangan / Kemang, Cipocok Jaya, Kota Serang',
        latitude: -6.120273,
        longitude: 106.187317,
        isEditable: false,
      ),
    ];
  }

  /// Mengambil lokasi pengguna saat ini melalui browser Geolocation API (Geolocator).
  Future<UserLocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const UserLocationResult(
          errorMessage:
              'Layanan lokasi browser belum aktif. Aktifkan izin lokasi di browser Anda.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const UserLocationResult(
            errorMessage: 'Izin akses lokasi ditolak oleh pengguna.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const UserLocationResult(
          errorMessage:
              'Izin lokasi diblokir permanen di browser. Izinkan akses lokasi melalui pengaturan situs.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return UserLocationResult(
        location: LocationModel(
          id: 'gps_user_now',
          name: 'Lokasi Saya Saat Ini',
          address:
              'Koordinat GPS Browser (${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)})',
          latitude: position.latitude,
          longitude: position.longitude,
          isEditable: true,
        ),
      );
    } catch (e) {
      return UserLocationResult(
        errorMessage: 'Tidak dapat memperoleh lokasi saat ini: $e',
      );
    }
  }
}
