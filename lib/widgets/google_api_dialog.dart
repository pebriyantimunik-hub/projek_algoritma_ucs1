import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/constants.dart';

/// Dialog konfigurasi Google Maps JavaScript API, Routes API, dan Places API
/// agar penguji/mahasiswa dapat menguji peta real-time & lalu lintas langsung dari UI.
class GoogleApiConfigDialog extends StatefulWidget {
  const GoogleApiConfigDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const GoogleApiConfigDialog(),
    );
  }

  @override
  State<GoogleApiConfigDialog> createState() => _GoogleApiConfigDialogState();
}

class _GoogleApiConfigDialogState extends State<GoogleApiConfigDialog> {
  late final TextEditingController _keyController;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final current = context.read<NavigationProvider>().googleApiKey;
    _keyController = TextEditingController(text: current);
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;

    return AlertDialog(
      backgroundColor: isDark ? AppConstants.darkCard : AppConstants.white,
      title: Row(
        children: [
          const Icon(Icons.api_rounded, color: AppConstants.primaryBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Konfigurasi Google Maps & Routes API',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? AppConstants.white : AppConstants.navyBlue,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Masukkan Google Cloud API Key (dengan Maps JavaScript API, Routes API, '
                'dan Places API aktif) untuk menampilkan basemap Google Maps, lapisan '
                'lalu lintas real-time (TRAFFIC_AWARE), serta bobot ruas jalan nyata ke algoritma UCS.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: isDark
                      ? const Color(0xFFD0E1FA)
                      : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _keyController,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Google Maps API Key',
                  hintText: 'AIzaSy...',
                  prefixIcon: const Icon(Icons.key_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppConstants.darkSurface
                      : AppConstants.lightBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status Koneksi API:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppConstants.white
                            : AppConstants.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• Maps JS SDK: ${provider.isGoogleMapsSdkReady ? "Aktif" : "Belum aktif (fallback OSM)"}\n'
                      '• Routes API Traffic: ${provider.trafficSummary.isLiveApi ? "Real-Time Aktif" : "Simulasi Lokal"}',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: isDark
                            ? const Color(0xFFB5C7E6)
                            : const Color(0xFF334766),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (provider.hasGoogleApiKey)
          TextButton(
            onPressed: provider.isFetchingGoogleRoutes
                ? null
                : () async {
                    _keyController.clear();
                    await provider.configureGoogleApiKey('');
                    if (context.mounted) Navigator.of(context).pop();
                  },
            child: const Text(
              'Hapus Key (Mode Lokal)',
              style: TextStyle(color: AppConstants.dangerRed),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
        ElevatedButton.icon(
          onPressed: provider.isFetchingGoogleRoutes
              ? null
              : () async {
                  await provider.configureGoogleApiKey(_keyController.text);
                  if (context.mounted) Navigator.of(context).pop();
                },
          icon: provider.isFetchingGoogleRoutes
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 17),
          label: const Text('Simpan & Aktifkan'),
        ),
      ],
    );
  }
}
