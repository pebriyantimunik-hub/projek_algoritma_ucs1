import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/constants.dart';

/// Halaman Tentang Aplikasi yang menjelaskan arsitektur JalurKita,
/// studi kasus UNIBA → Rumah Kost Betah, teori algoritma UCS, serta
/// panduan konfigurasi OpenStreetMap & Overpass API.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<NavigationProvider>().isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppConstants.navyBlue, AppConstants.primaryBlue],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.two_wheeler_rounded,
                          color: AppConstants.white,
                          size: 28,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'JalurKita — Navigasi Motor Algoritma UCS',
                          style: TextStyle(
                            color: AppConstants.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Aplikasi website navigasi khusus kendaraan roda dua berbasis Flutter Web & Dart '
                      'untuk mencari jalur optimal dari Universitas Bina Bangsa (UNIBA) Kota Serang menuju '
                      'Rumah Kost Betah (maupun kosan sekitar UNPAM Serang) menggunakan Uniform Cost Search.',
                      style: TextStyle(
                        color: Color(0xFFE5EFFD),
                        fontSize: 13.8,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _sectionCard(
                isDark: isDark,
                title: '1. Tahapan Algoritma Uniform Cost Search (UCS)',
                body:
                    'Implementasi berada di lib/algorithms/ucs_algorithm.dart menggunakan struktur data '
                    'Graph (RoadGraph), Priority Queue / Min-Heap (lib/algorithms/priority_queue.dart), '
                    'Visited Set, Cost Map, dan Parent Map:\n\n'
                    '1. Masukkan simpul awal ke dalam Priority Queue dengan biaya kumulatif 0.\n'
                    '2. Keluarkan simpul dengan total biaya g(n) terkecil dari Min-Heap.\n'
                    '3. Lakukan goal test: jika simpul tersebut adalah tujuan, pencarian selesai.\n'
                    '4. Jika bukan tujuan, evaluasi seluruh simpul tetangga yang terhubung.\n'
                    '5. Hitung biaya kumulatif g(tetangga) = g(sekarang) + bobot edge (waktu tempuh atau jarak).\n'
                    '6. Jika lebih murah atau belum memiliki biaya, perbarui Cost Map & simpan Parent Map.\n'
                    '7. Ulangi hingga tujuan ditemukan atau Priority Queue kosong.\n'
                    '8. Rekonstruksi jalur optimal dari simpul tujuan kembali ke simpul awal lewat Parent Map.',
              ),
              const SizedBox(height: 14),

              _sectionCard(
                isDark: isDark,
                title: '2. Sumber Data Peta & Jaringan Jalan OpenStreetMap',
                body:
                    '• Peta interaktif menggunakan flutter_map dan tile OpenStreetMap.\n'
                    '• Graf awal dimuat dari data OpenStreetMap Kota Serang terbundel (assets/data/serang_osm_roads.json) '
                    'yang berisi koridor Jl. Raya Serang–Jakarta, Jl. Jenderal Sudirman, Jl. Syekh Mohammad Nawawi Albantani, '
                    'serta ruas jalan penghubung di Panancangan, Pakupatan, Kalodran, dan Walantaka.\n'
                    '• Melalui menu Simulasi Algoritma atau tombol Sinkron Overpass OSM, aplikasi dapat mengambil data '
                    'jaringan jalan terbaru langsung dari Overpass API atau mengimpor JSON OpenStreetMap secara manual.\n'
                    '• Koordinat titik kosan di depan UNPAM Kampus Serang dapat diedit langsung lewat form maupun klik peta.',
              ),
              const SizedBox(height: 14),

              _sectionCard(
                isDark: isDark,
                title: '3. Konfigurasi Lokal & Menjalankan di Browser',
                body:
                    '• Jalankan "flutter pub get" untuk memasang dependensi (flutter_map, latlong2, geolocator, provider, shared_preferences, http).\n'
                    '• Jalankan website ke Google Chrome dengan perintah: flutter run -d chrome\n'
                    '• Untuk pengujian otomatis algoritma UCS, graf tidak terjangkau, dan tampilan responsif, jalankan: flutter test',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required bool isDark,
    required String title,
    required String body,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkCard : AppConstants.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppConstants.darkBorder : const Color(0xFFD6E2F5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.6,
              color: isDark
                  ? const Color(0xFFD4E3FA)
                  : const Color(0xFF334766),
            ),
          ),
        ],
      ),
    );
  }
}
