import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Kumpulan fungsi utilitas geospasial, format angka, dan arah perjalanan.
class AppHelpers {
  AppHelpers._();

  static const double _earthRadiusMeters = 6371000.0;

  /// Menghitung jarak geodesik antar dua koordinat menggunakan rumus Haversine (meter).
  static double haversineDistanceMeters(LatLng a, LatLng b) {
    final lat1 = _degToRad(a.latitude);
    final lat2 = _degToRad(b.latitude);
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLon = _degToRad(b.longitude - a.longitude);

    final sinHalfLat = math.sin(dLat / 2);
    final sinHalfLon = math.sin(dLon / 2);

    final h = sinHalfLat * sinHalfLat +
        math.cos(lat1) * math.cos(lat2) * sinHalfLon * sinHalfLon;
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(math.max(0.0, 1 - h)));
    return _earthRadiusMeters * c;
  }

  /// Menghitung panjang total sebuah polyline koordinat dalam meter.
  static double polylineDistanceMeters(List<LatLng> points) {
    if (points.length < 2) return 0.0;
    double total = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      total += haversineDistanceMeters(points[i], points[i + 1]);
    }
    return total;
  }

  /// Menghitung sudut arah (bearing) 0..360 derajat dari titik [from] ke [to].
  static double calculateBearingDegrees(LatLng from, LatLng to) {
    final lat1 = _degToRad(from.latitude);
    final lat2 = _degToRad(to.latitude);
    final dLon = _degToRad(to.longitude - from.longitude);

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    final bearing = math.atan2(y, x) * 180.0 / math.pi;
    return (bearing + 360.0) % 360.0;
  }

  /// Mengonversi perubahan sudut arah menjadi instruksi belok berbahasa Indonesia.
  static String turnDirectionIndonesian(double prevBearing, double nextBearing) {
    var diff = (nextBearing - prevBearing + 540.0) % 360.0 - 180.0;
    final absDiff = diff.abs();
    if (absDiff < 22) {
      return 'Lurus ikuti jalur';
    } else if (diff >= 22 && diff < 65) {
      return 'Belok sedikit ke kanan';
    } else if (diff >= 65 && diff <= 135) {
      return 'Belok kanan';
    } else if (diff > 135) {
      return 'Putar balik kanan';
    } else if (diff <= -22 && diff > -65) {
      return 'Belok sedikit ke kiri';
    } else if (diff <= -65 && diff >= -135) {
      return 'Belok kiri';
    } else {
      return 'Putar balik kiri';
    }
  }

  /// Mengubah sudut kompas menjadi arah mata angin singkat.
  static String compassDirectionIndonesian(double bearing) {
    if (bearing >= 337.5 || bearing < 22.5) return 'Utara';
    if (bearing < 67.5) return 'Timur Laut';
    if (bearing < 112.5) return 'Timur';
    if (bearing < 157.5) return 'Tenggara';
    if (bearing < 202.5) return 'Selatan';
    if (bearing < 247.5) return 'Barat Daya';
    if (bearing < 292.5) return 'Barat';
    return 'Barat Laut';
  }

  /// Memformat jarak meter menjadi satuan meter atau kilometer yang rapi.
  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000.0).toStringAsFixed(2)} km';
  }

  /// Memformat estimasi durasi menit menjadi menit & detik.
  static String formatDuration(double minutes) {
    final totalSeconds = (minutes * 60).round();
    if (totalSeconds < 60) {
      return '$totalSeconds dtk';
    }
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    if (secs == 0) return '$mins mnt';
    return '$mins mnt $secs dtk';
  }

  /// Memformat koordinat menjadi 6 digit desimal.
  static String formatCoord(LatLng pos) {
    return '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
  }

  /// Memformat angka biaya UCS agar ringkas.
  static String formatCost(double cost) {
    if ((cost - cost.roundToDouble()).abs() < 1e-4) {
      return cost.toStringAsFixed(0);
    }
    return cost.toStringAsFixed(2);
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;
}
