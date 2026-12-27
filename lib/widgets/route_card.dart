import 'package:flutter/material.dart';

import '../models/graph_edge.dart';
import '../models/route_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Kartu ringkasan satu alternatif rute hasil perhitungan Uniform Cost Search.
class RouteCard extends StatelessWidget {
  const RouteCard({
    super.key,
    required this.route,
    required this.isSelected,
    required this.onTap,
    this.routeColor,
    this.isDark = false,
  });

  final RouteModel route;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? routeColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final accent = routeColor ??
        (route.isOptimal ? AppConstants.primaryBlue : AppConstants.green);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark
                  ? AppConstants.primaryBlue.withValues(alpha: 0.25)
                  : AppConstants.lightBlue)
              : (isDark ? AppConstants.darkCard : AppConstants.white),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? accent
                : (isDark
                    ? AppConstants.darkBorder
                    : const Color(0xFFD6E2F5)),
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    route.isOptimal
                        ? Icons.verified_rounded
                        : Icons.alt_route_rounded,
                    color: accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    route.title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? AppConstants.white
                          : AppConstants.navyBlue,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: route.isOptimal
                        ? AppConstants.green
                        : accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    route.isOptimal ? 'TERBAIK UCS' : 'ALTERNATIF',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: route.isOptimal ? AppConstants.white : accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _chipInfo(
                  Icons.schedule_rounded,
                  AppHelpers.formatDuration(route.estimatedMinutes),
                ),
                _chipInfo(
                  Icons.straighten_rounded,
                  AppHelpers.formatDistance(route.totalDistanceMeters),
                ),
                _chipInfo(
                  Icons.analytics_outlined,
                  route.costMetric == CostMetric.travelTime
                      ? 'Biaya ${AppHelpers.formatCost(route.totalCost)} mnt'
                      : 'Biaya ${AppHelpers.formatCost(route.totalCost)} m',
                ),
              ],
            ),
            if (route.streetNames.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Via: ${route.streetNames.take(3).join(' → ')}',
                style: TextStyle(
                  fontSize: 11.8,
                  color: isDark
                      ? const Color(0xFFB5C7E6)
                      : const Color(0xFF4F6282),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (route.selectionReason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  route.selectionReason,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFD6E6FF)
                        : AppConstants.navyBlue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chipInfo(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: isDark ? const Color(0xFF8FB8FF) : AppConstants.primaryBlue,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isDark ? AppConstants.white : AppConstants.navyBlue,
          ),
        ),
      ],
    );
  }
}
