import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Halaman Riwayat Perjalanan & Lokasi Favorit yang tersimpan di local storage.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bagian Lokasi Favorit Tersimpan
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? AppConstants.darkCard : AppConstants.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? AppConstants.darkBorder
                        : const Color(0xFFD6E2F5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppConstants.warningAmber,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Lokasi Favorit Tersimpan (${provider.favorites.length})',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppConstants.white
                                : AppConstants.navyBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (provider.favorites.isEmpty)
                      const Text(
                        'Belum ada lokasi favorit. Tekan ikon bintang pada panel lokasi untuk menyimpan.',
                      )
                    else
                      for (final fav in provider.favorites)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppConstants.darkSurface
                                : AppConstants.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 580),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fav.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? AppConstants.white
                                            : AppConstants.navyBlue,
                                      ),
                                    ),
                                    Text(
                                      '${fav.address} (${AppHelpers.formatCoord(fav.latLng)})',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? const Color(0xFFB5C7E6)
                                            : const Color(0xFF4F6282),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () {
                                      provider.setStartLocation(fav);
                                      provider.setNavIndex(0);
                                    },
                                    child: const Text('Jadikan Awal'),
                                  ),
                                  FilledButton(
                                    onPressed: () {
                                      provider.setEndLocation(fav);
                                      provider.setNavIndex(0);
                                    },
                                    child: const Text('Jadikan Tujuan'),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        provider.toggleFavoriteLocation(fav),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppConstants.dangerRed,
                                    ),
                                    tooltip: 'Hapus dari favorit',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Bagian Riwayat Pencarian Rute
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? AppConstants.darkCard : AppConstants.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? AppConstants.darkBorder
                        : const Color(0xFFD6E2F5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          color: AppConstants.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Riwayat Pencarian Rute (${provider.history.length})',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppConstants.white
                                  : AppConstants.navyBlue,
                            ),
                          ),
                        ),
                        if (provider.history.isNotEmpty)
                          TextButton.icon(
                            onPressed: provider.clearHistory,
                            icon: const Icon(
                              Icons.delete_sweep_rounded,
                              color: AppConstants.dangerRed,
                            ),
                            label: const Text(
                              'Hapus Semua',
                              style: TextStyle(color: AppConstants.dangerRed),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (provider.history.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppConstants.darkSurface
                              : AppConstants.lightBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Belum ada riwayat pencarian tersimpan. Tekan "Cari Rute Optimal (UCS)" '
                          'pada halaman Dashboard atau Peta Navigasi untuk menyimpan riwayat.',
                        ),
                      )
                    else
                      for (final item in provider.history)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppConstants.darkSurface
                                : AppConstants.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 640),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.startLocation.name} → ${item.endLocation.name}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? AppConstants.white
                                            : AppConstants.navyBlue,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${AppHelpers.formatDistance(item.totalDistanceMeters)} • '
                                      '${AppHelpers.formatDuration(item.estimatedMinutes)} • '
                                      '${item.nodesVisitedCount} node dikunjungi • '
                                      '${item.searchedAt.toLocal().toString().substring(0, 16)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? const Color(0xFFB5C7E6)
                                            : const Color(0xFF4F6282),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () =>
                                    provider.replayHistoryItem(item),
                                icon: const Icon(Icons.replay_rounded, size: 17),
                                label: const Text('Buka di Peta'),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
