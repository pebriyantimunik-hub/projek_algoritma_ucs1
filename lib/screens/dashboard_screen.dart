import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/graph_edge.dart';
import '../providers/navigation_provider.dart';
import '../services/location_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/location_input.dart';
import '../widgets/map_widget.dart';
import '../widgets/route_card.dart';
import '../widgets/route_info_panel.dart';

/// Halaman Dashboard utama JalurKita dengan tata letak profesional:
/// - Kolom kiri (pada layar lebar): Daftar tujuan Kota Serang & alternatif rute UCS
/// - Tengah (komponen terbesar): Peta interaktif Kota Serang + ringkasan metrik
/// - Kanan: Panel lokasi awal/tujuan, instruksi jalan, & status algoritma UCS
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;

    if (provider.isLoadingGraph) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Memuat jaringan jalan OpenStreetMap Kota Serang...',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1220) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kolom Kiri: Daftar Tujuan Kota Serang & Alternatif Rute
                SizedBox(
                  width: 285,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildDestinationDirectory(provider, isDark),
                        const SizedBox(height: 14),
                        _buildAlternativeRoutesSection(provider, isDark),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Kolom Tengah (Terbesar): Peta Interaktif + Ringkasan Metrik
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const MapWidget(height: 520),
                        const SizedBox(height: 12),
                        _buildBottomMetricStrip(provider, isDark),
                        const SizedBox(height: 14),
                        _buildAlgorithmStatusCard(provider),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Kolom Kanan: Panel Lokasi Awal/Tujuan & Instruksi Perjalanan
                const SizedBox(
                  width: 355,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        LocationInputPanel(),
                        SizedBox(height: 14),
                        RouteInfoPanel(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        if (constraints.maxWidth >= 960) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 375,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const LocationInputPanel(),
                        const SizedBox(height: 14),
                        _buildDestinationDirectory(provider, isDark),
                        const SizedBox(height: 14),
                        _buildAlternativeRoutesSection(provider, isDark),
                        const SizedBox(height: 14),
                        _buildAlgorithmStatusCard(provider),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const MapWidget(height: 490),
                        const SizedBox(height: 12),
                        _buildBottomMetricStrip(provider, isDark),
                        const SizedBox(height: 14),
                        const RouteInfoPanel(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Tampilan Tablet & Smartphone (Vertikal Responsif)
        return SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MapWidget(height: 360),
              const SizedBox(height: 12),
              _buildBottomMetricStrip(provider, isDark),
              const SizedBox(height: 14),
              const LocationInputPanel(),
              const SizedBox(height: 14),
              _buildDestinationDirectory(provider, isDark),
              const SizedBox(height: 14),
              _buildAlternativeRoutesSection(provider, isDark),
              const SizedBox(height: 14),
              const RouteInfoPanel(),
              const SizedBox(height: 14),
              _buildAlgorithmStatusCard(provider),
            ],
          ),
        );
      },
    );
  }

  /// Panel Daftar Tujuan Kota Serang (seperti kolom kiri pada referensi dashboard).
  Widget _buildDestinationDirectory(
    NavigationProvider provider,
    bool isDark,
  ) {
    final destinations = LocationService.presetSerangLocations()
        .where((loc) => loc.id != 'uniba_serang')
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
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
          Row(
            children: [
              const Icon(
                Icons.explore_rounded,
                color: AppConstants.primaryBlue,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daftar Tujuan Kota Serang',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Klik salah satu tujuan untuk menghitung rute UCS otomatis dari ${provider.startLocation.name.split('(').first.trim()}.',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark
                  ? const Color(0xFFAEC4E8)
                  : const Color(0xFF526685),
            ),
          ),
          const SizedBox(height: 10),
          for (final dest in destinations) ...[
            Builder(
              builder: (context) {
                final isSelected = provider.endLocation.id == dest.id ||
                    provider.endLocation.name == dest.name;
                final straightDist = AppHelpers.haversineDistanceMeters(
                  provider.startLocation.latLng,
                  dest.latLng,
                );
                return InkWell(
                  onTap: () => provider.setEndLocation(dest),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark
                              ? AppConstants.primaryBlue.withValues(alpha: 0.25)
                              : AppConstants.lightBlue)
                          : (isDark
                              ? AppConstants.darkSurface
                              : const Color(0xFFF8FBFF)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppConstants.primaryBlue
                            : (isDark
                                ? AppConstants.darkBorder
                                : const Color(0xFFE1EAF7)),
                        width: isSelected ? 1.6 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: dest.id == 'rumah_kost_betah'
                                ? AppConstants.green.withValues(alpha: 0.16)
                                : AppConstants.primaryBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            dest.id == 'rumah_kost_betah'
                                ? Icons.home_work_rounded
                                : Icons.place_rounded,
                            size: 16,
                            color: dest.id == 'rumah_kost_betah'
                                ? AppConstants.green
                                : AppConstants.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dest.name,
                                style: TextStyle(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? AppConstants.white
                                      : AppConstants.navyBlue,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                dest.address,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isDark
                                      ? const Color(0xFFA7BCDF)
                                      : const Color(0xFF5A6D8C),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppHelpers.formatDistance(straightDist),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? AppConstants.primaryBlue
                                : AppConstants.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  /// Kartu Ringkasan Hasil (4 kartu), Info Run, dan Kotak Keterangan Simulasi UCS
  /// tepat di bawah peta utama (sesuai desain referensi).
  Widget _buildBottomMetricStrip(NavigationProvider provider, bool isDark) {
    final routes = provider.routes.where((r) => r.isReachable).toList();
    final active = provider.activeRoute;
    if (routes.isEmpty || active == null) {
      return const SizedBox.shrink();
    }

    // Hitung pemenang tiap kategori langsung dari hasil algoritma UCS.
    final fastest = routes.reduce(
      (a, b) => a.estimatedMinutes <= b.estimatedMinutes ? a : b,
    );
    final shortest = routes.reduce(
      (a, b) => a.totalDistanceMeters <= b.totalDistanceMeters ? a : b,
    );
    final lowestCost = routes.reduce(
      (a, b) => a.totalCost <= b.totalCost ? a : b,
    );
    final mostEfficient = routes.first;

    final totalExecMs = routes.fold<int>(0, (s, r) => s + r.executionMicros) / 1000.0;
    final totalChecked = active.nodesCheckedCount;
    final costUnit = active.costMetric == CostMetric.travelTime ? 'mnt' : 'm';

    final cards = [
      (
        icon: Icons.speed_rounded,
        iconBg: const Color(0xFFFEE2E2),
        iconColor: const Color(0xFFE11D48),
        title: 'Rute Tercepat',
        badge: 'TERCEPAT',
        badgeBg: const Color(0xFFFEE2E2),
        badgeColor: const Color(0xFFBE123C),
        headline: fastest.title,
        subtitle:
            '${AppHelpers.formatDuration(fastest.estimatedMinutes)} (${AppHelpers.formatDistance(fastest.totalDistanceMeters)})',
      ),
      (
        icon: Icons.straighten_rounded,
        iconBg: const Color(0xFFD1FAE5),
        iconColor: const Color(0xFF059669),
        title: 'Jarak Terpendek',
        badge: 'TERPENDEK',
        badgeBg: const Color(0xFFD1FAE5),
        badgeColor: const Color(0xFF047857),
        headline: shortest.title,
        subtitle:
            '${AppHelpers.formatDistance(shortest.totalDistanceMeters)} (${AppHelpers.formatDuration(shortest.estimatedMinutes)})',
      ),
      (
        icon: Icons.workspace_premium_rounded,
        iconBg: const Color(0xFFF3E8FF),
        iconColor: const Color(0xFF7C3AED),
        title: 'Biaya UCS Terendah',
        badge: 'OPTIMAL g(n)',
        badgeBg: const Color(0xFFF3E8FF),
        badgeColor: const Color(0xFF6D28D9),
        headline: lowestCost.title,
        subtitle:
            'g(Goal): ${AppHelpers.formatCost(lowestCost.totalCost)} $costUnit • $totalChecked simpul',
      ),
      (
        icon: Icons.insights_rounded,
        iconBg: const Color(0xFFE0F2FE),
        iconColor: AppConstants.primaryBlue,
        title: 'Rute Paling Efisien',
        badge: 'EFISIEN',
        badgeBg: const Color(0xFFE0F2FE),
        badgeColor: AppConstants.primaryBlue,
        headline: mostEfficient.title,
        subtitle:
            '${mostEfficient.nodeIds.length} simpang • ${mostEfficient.executionMicros} µs UCS',
      ),
    ];

    final trafficSource = provider.trafficSummary.isLiveApi
        ? 'Google Routes API (Real-Time Traffic)'
        : (provider.roadGraph?.sourceDescription ?? 'OpenStreetMap Graf Serang');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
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
            'Kartu Ringkasan Hasil',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 680 ? 4 : 2;
              const gap = 10.0;
              final cardWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final card in cards)
                    SizedBox(
                      width: cardWidth,
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppConstants.darkSurface
                              : const Color(0xFFFAFCFF),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isDark
                                ? AppConstants.darkBorder
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: card.iconBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    card.icon,
                                    size: 14,
                                    color: card.iconColor,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    card.title,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFB5C7E6)
                                          : const Color(0xFF475569),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (cardWidth >= 165) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: card.badgeBg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      card.badge,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w900,
                                        color: card.badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (cardWidth < 165) ...[
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: card.badgeBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  card.badge,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: card.badgeColor,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              card.headline,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? AppConstants.white
                                    : AppConstants.navyBlue,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              card.subtitle,
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? const Color(0xFFA7BCDF)
                                    : const Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Baris Info Run (Jumlah Alternatif + Durasi Eksekusi + Sumber)
          Wrap(
            spacing: 10,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${routes.length} Alternatif Rute JalurKita (Titik Awal & Tujuan Sama)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppConstants.white : AppConstants.navyBlue,
                ),
              ),
              Text(
                'Selesai dalam ${totalExecMs.toStringAsFixed(2)} ms • '
                '$totalChecked simpul diperiksa • Sumber: $trafficSource',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFF9EC2FF)
                      : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Kotak Kuning Keterangan Simulasi (sesuai slide Info Run & Keterangan Simulasi)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF422006).withValues(alpha: 0.45)
                  : const Color(0xFFFEF9C3),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? const Color(0xFFA16207)
                    : const Color(0xFFFACC15),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: isDark
                      ? const Color(0xFFFDE047)
                      : const Color(0xFFA16207),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Keterangan: Rute 1–${routes.length} merupakan alternatif rute hasil '
                    'pencarian Algoritma Uniform Cost Search (UCS) pada jaringan jalan Maps '
                    '(${active.startLocation.name} → ${active.endLocation.name}). '
                    'Kecepatan motor per kelas jalan dan faktor kondisi lalu lintas '
                    '(${provider.trafficSummary.conditionLabel}) diterapkan seragam agar perbandingan adil. '
                    'Simulasi pergerakan marker di peta hanya visualisasi perjalanan.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFFEF08A)
                          : const Color(0xFF713F12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlternativeRoutesSection(
    NavigationProvider provider,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          Row(
            children: [
              const Icon(
                Icons.alt_route_rounded,
                color: AppConstants.primaryBlue,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daftar Alternatif Rute (${provider.routes.length})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (provider.routes.isEmpty)
            const Text('Belum ada rute dihitung.')
          else
            for (var i = 0; i < provider.routes.length; i++) ...[
              RouteCard(
                route: provider.routes[i],
                isSelected: provider.selectedRouteIndex == i,
                routeColor: AppConstants.alternativeRouteColors[
                    i % AppConstants.alternativeRouteColors.length],
                isDark: isDark,
                onTap: () => provider.selectRouteIndex(i),
              ),
              if (i < provider.routes.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildAlgorithmStatusCard(NavigationProvider provider) {
    final graph = provider.roadGraph;
    final route = provider.activeRoute;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppConstants.navyBlue,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.memory_rounded,
                    color: AppConstants.green,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Status Algoritma Uniform Cost Search (JalurKita)',
                      style: TextStyle(
                        color: AppConstants.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Sumber Graf: ${graph?.sourceDescription ?? "-"} • '
                '${graph?.nodes.length ?? 0} simpul • ${graph?.allEdges.length ?? 0} segmen jalan',
                style: const TextStyle(color: Color(0xFFD5E4FA), fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                'Status UCS: ${route?.statusText ?? "Siap"} (${route?.executionMicros ?? 0} µs)',
                style: const TextStyle(
                  color: AppConstants.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => provider.setNavIndex(2),
                icon: const Icon(Icons.hub_rounded, size: 17),
                label: const Text('Buka Graf UCS'),
              ),
              OutlinedButton.icon(
                onPressed:
                    provider.isSyncingOsm ? null : provider.syncLiveOpenStreetMapData,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppConstants.white,
                  side: const BorderSide(color: Color(0xFF6B94D6)),
                ),
                icon: provider.isSyncingOsm
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_sync_outlined, size: 17),
                label: const Text('Sinkron Overpass OSM'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
