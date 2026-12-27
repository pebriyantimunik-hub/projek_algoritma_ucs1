import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/graph_edge.dart';
import '../models/route_model.dart';
import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/route_motion_helper.dart';

/// Panel informasi perjalanan Google Maps-style yang menampilkan:
/// - Status perjalanan motor real-time & nama jalan yang sedang dilewati
/// - Jarak ruas saat ini, jarak tempuh, jarak tersisa, & total jarak
/// - Rincian jarak setiap ruas jalan dari data edge graf UCS
/// - Instruksi belokan dinamis berbasis geometri jalan
class RouteInfoPanel extends StatelessWidget {
  const RouteInfoPanel({
    super.key,
    this.showInstructions = true,
  });

  final bool showInstructions;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final route = provider.activeRoute;
    final motion = provider.currentRideMotion;
    final rideStatus = provider.rideStatus;
    final isDark = provider.isDarkMode;

    if (route == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Belum ada hasil rute UCS yang dihitung.'),
        ),
      );
    }

    final rideStatusText = switch (rideStatus) {
      RideNavigationStatus.ready => 'Siap Navigasi',
      RideNavigationStatus.navigating => 'Sedang Navigasi',
      RideNavigationStatus.paused => 'Navigasi Dijeda',
      RideNavigationStatus.arrived => 'Tiba di Tujuan',
    };

    // Hitung daftar ruas jalan per segmen dari edge UCS asli.
    final segmentRows = _buildPerStreetSegmentRows(route);

    return Container(
      padding: const EdgeInsets.all(16),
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
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.navigation_rounded,
                    color: AppConstants.primaryBlue,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Panel Navigasi & Rincian Ruas UCS',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark ? AppConstants.white : AppConstants.navyBlue,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: route.isReachable
                      ? AppConstants.green.withValues(alpha: 0.14)
                      : AppConstants.dangerRed.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  route.isReachable ? rideStatusText : route.statusText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: route.isReachable
                        ? AppConstants.green
                        : AppConstants.dangerRed,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _infoRow(
            isDark,
            'Lokasi Awal',
            route.startLocation.name,
            Icons.trip_origin_rounded,
            const Color(0xFF065F46),
          ),
          const SizedBox(height: 6),
          _infoRow(
            isDark,
            'Lokasi Tujuan',
            route.endLocation.name,
            Icons.flag_rounded,
            AppConstants.primaryBlue,
          ),
          if (motion != null && route.isReachable) ...[
            const SizedBox(height: 6),
            _infoRow(
              isDark,
              'Jalan Saat Ini',
              '${motion.currentStreetName} (${AppHelpers.formatDistance(motion.currentSegmentDistanceMeters)})',
              Icons.two_wheeler_rounded,
              AppConstants.green,
            ),
          ],
          const SizedBox(height: 12),

          // Penjelasan Pemilihan Rute oleh UCS + Status Lalu Lintas vs Simulasi Marker
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? AppConstants.primaryBlue.withValues(alpha: 0.16)
                  : const Color(0xFFF0F6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppConstants.primaryBlue.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: AppConstants.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Alasan Pemilihan Rute UCS & Kondisi Lalu Lintas',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppConstants.white
                              : AppConstants.navyBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                if (route.selectionReason.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    route.selectionReason,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: isDark
                          ? const Color(0xFFD9E8FF)
                          : const Color(0xFF1E3A5F),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '• Lalu lintas: ${provider.trafficSummary.conditionLabel} '
                  '(${provider.trafficSummary.isLiveApi ? "Data Real-Time Google Routes API" : "Graf Lokal + Simulasi Kecepatan"})\n'
                  '• Catatan simulasi: Pergerakan marker kendaraan adalah visualisasi simulasi rute UCS, bukan pergerakan kendaraan nyata.',
                  style: TextStyle(
                    fontSize: 10.8,
                    height: 1.4,
                    color: isDark
                        ? const Color(0xFFA7BCDF)
                        : const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Grid Metrik Navigasi Real-Time & UCS
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 310;
              final tileWidth = twoCols
                  ? (constraints.maxWidth - 10) / 2
                  : constraints.maxWidth;
              final tiles = [
                _metricTile(
                  isDark: isDark,
                  label: 'Total Jarak',
                  value: route.isReachable
                      ? AppHelpers.formatDistance(route.totalDistanceMeters)
                      : '-',
                  icon: Icons.straighten_rounded,
                ),
                _metricTile(
                  isDark: isDark,
                  label: 'Estimasi Waktu',
                  value: route.isReachable
                      ? AppHelpers.formatDuration(
                          motion?.remainingMinutes ?? route.estimatedMinutes,
                        )
                      : '-',
                  icon: Icons.schedule_rounded,
                ),
                _metricTile(
                  isDark: isDark,
                  label: 'Jarak Ditempuh',
                  value: route.isReachable && motion != null
                      ? AppHelpers.formatDistance(motion.traveledMeters)
                      : '0 m',
                  icon: Icons.check_circle_outline_rounded,
                ),
                _metricTile(
                  isDark: isDark,
                  label: 'Jarak Tersisa',
                  value: route.isReachable && motion != null
                      ? AppHelpers.formatDistance(motion.remainingMeters)
                      : '-',
                  icon: Icons.trending_flat_rounded,
                ),
                _metricTile(
                  isDark: isDark,
                  label: 'Simpul Jalur Optimal',
                  value: '${route.nodeIds.length} simpul',
                  icon: Icons.hub_outlined,
                ),
                _metricTile(
                  isDark: isDark,
                  label: 'Total Biaya UCS',
                  value: route.isReachable
                      ? (route.costMetric == CostMetric.travelTime
                          ? '${AppHelpers.formatCost(route.totalCost)} mnt'
                          : '${AppHelpers.formatCost(route.totalCost)} m')
                      : '∞',
                  icon: Icons.functions_rounded,
                ),
              ];

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final tile in tiles)
                    SizedBox(width: tileWidth, child: tile),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Rincian Jarak Setiap Ruas Jalan (diambil langsung dari bobot edge UCS)
          if (segmentRows.isNotEmpty) ...[
            Text(
              'Perhitungan Jarak Setiap Ruas Jalan (${route.edges.length} edge UCS)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: isDark ? AppConstants.white : AppConstants.navyBlue,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < segmentRows.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final seg = segmentRows[i];
                        final isCurrent = motion != null &&
                            motion.currentStreetName == seg.streetName &&
                            rideStatus == RideNavigationStatus.navigating;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppConstants.primaryBlue.withValues(alpha: 0.14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${i + 1}.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: isCurrent
                                      ? AppConstants.primaryBlue
                                      : (isDark
                                          ? AppConstants.white
                                          : AppConstants.navyBlue),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${seg.fromLabel} → ${seg.streetName}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isCurrent
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isDark
                                        ? AppConstants.white
                                        : AppConstants.navyBlue,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${AppHelpers.formatDistance(seg.distanceMeters)} '
                                '(Σ ${AppHelpers.formatDistance(seg.cumulativeMeters)})',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent
                                      ? AppConstants.primaryBlue
                                      : AppConstants.green,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  const Divider(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total Penjumlahan Seluruh Ruas:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppConstants.white
                                : AppConstants.navyBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppHelpers.formatDistance(route.totalDistanceMeters),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: AppConstants.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (showInstructions && route.instructions.isNotEmpty) ...[
            Text(
              'Petunjuk Navigasi Dinamis (Geometri Rute UCS)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: isDark ? AppConstants.white : AppConstants.navyBlue,
              ),
            ),
            const SizedBox(height: 8),
            for (final instr in route.instructions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: instr.stepIndex == route.instructions.length
                            ? AppConstants.green
                            : AppConstants.primaryBlue,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${instr.stepIndex}',
                          style: const TextStyle(
                            color: AppConstants.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        instr.instructionText,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: isDark
                              ? const Color(0xFFE0EBFF)
                              : AppConstants.navyBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<_StreetSegmentRow> _buildPerStreetSegmentRows(RouteModel route) {
    final rows = <_StreetSegmentRow>[];
    if (route.edges.isEmpty) return rows;

    String prevStreet = 'Start';
    String currentStreet = route.edges.first.streetName;
    double currentDist = 0.0;
    double cumulative = 0.0;

    for (final edge in route.edges) {
      if (edge.streetName == currentStreet) {
        currentDist += edge.distanceMeters;
        cumulative += edge.distanceMeters;
      } else {
        rows.add(
          _StreetSegmentRow(
            fromLabel: prevStreet,
            streetName: currentStreet,
            distanceMeters: currentDist,
            cumulativeMeters: cumulative,
          ),
        );
        prevStreet = currentStreet;
        currentStreet = edge.streetName;
        currentDist = edge.distanceMeters;
        cumulative += edge.distanceMeters;
      }
    }

    rows.add(
      _StreetSegmentRow(
        fromLabel: prevStreet,
        streetName: currentStreet,
        distanceMeters: currentDist,
        cumulativeMeters: cumulative,
      ),
    );

    return rows;
  }

  Widget _infoRow(
    bool isDark,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? AppConstants.white : AppConstants.navyBlue,
              ),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricTile({
    required bool isDark,
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isDark ? const Color(0xFF8FB8FF) : AppConstants.primaryBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark
                        ? const Color(0xFFA7BCDF)
                        : const Color(0xFF526685),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StreetSegmentRow {
  const _StreetSegmentRow({
    required this.fromLabel,
    required this.streetName,
    required this.distanceMeters,
    required this.cumulativeMeters,
  });

  final String fromLabel;
  final String streetName;
  final double distanceMeters;
  final double cumulativeMeters;
}
