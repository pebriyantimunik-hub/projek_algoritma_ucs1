import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import 'google_api_dialog.dart';

/// Header profesional aplikasi JalurKita dengan status algoritma,
/// tombol mode terang/gelap, dan aksi reset perjalanan.
class NavigationHeader extends StatelessWidget {
  const NavigationHeader({
    super.key,
    required this.pageTitle,
    this.showMobileMenuButton = false,
    this.onOpenDrawer,
  });

  final String pageTitle;
  final bool showMobileMenuButton;
  final VoidCallback? onOpenDrawer;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final activeRoute = provider.activeRoute;
    final isDark = provider.isDarkMode;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkSurface : AppConstants.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppConstants.darkBorder : const Color(0xFFDCE6F5),
          ),
        ),
      ),
      child: Row(
        children: [
          if (showMobileMenuButton) ...[
            IconButton(
              onPressed: onOpenDrawer,
              icon: const Icon(Icons.menu_rounded),
              tooltip: 'Buka Menu Navigasi',
            ),
            const SizedBox(width: 6),
          ],
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppConstants.navyBlue, AppConstants.primaryBlue],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.two_wheeler_rounded,
              color: AppConstants.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${AppConstants.appName} • $pageTitle',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppConstants.white
                              : AppConstants.navyBlue,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Navigasi Motor Kota Serang • UNIBA → Rumah Kost Betah (Algoritma UCS)',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFFAEC4E8)
                        : const Color(0xFF526685),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (MediaQuery.sizeOf(context).width >= 820 && activeRoute != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: activeRoute.isReachable
                    ? AppConstants.green.withValues(alpha: 0.14)
                    : AppConstants.dangerRed.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: activeRoute.isReachable
                      ? AppConstants.green
                      : AppConstants.dangerRed,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    activeRoute.isReachable
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    size: 15,
                    color: activeRoute.isReachable
                        ? AppConstants.green
                        : AppConstants.dangerRed,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    activeRoute.statusText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: activeRoute.isReachable
                          ? AppConstants.green
                          : AppConstants.dangerRed,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
          ],
          IconButton(
            onPressed: () => GoogleApiConfigDialog.show(context),
            icon: Icon(
              Icons.api_rounded,
              color: provider.isGoogleMapsSdkReady || provider.trafficSummary.isLiveApi
                  ? AppConstants.green
                  : (isDark ? AppConstants.white : AppConstants.primaryBlue),
            ),
            tooltip: 'Konfigurasi Google Maps & Routes API',
          ),
          IconButton(
            onPressed: provider.toggleDarkMode,
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: isDark ? AppConstants.warningAmber : AppConstants.navyBlue,
            ),
            tooltip: isDark ? 'Aktifkan Mode Terang' : 'Aktifkan Mode Gelap',
          ),
          const SizedBox(width: 4),
          OutlinedButton.icon(
            onPressed: provider.resetJourney,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(
              MediaQuery.sizeOf(context).width >= 640 ? 'Reset' : '',
            ),
          ),
        ],
      ),
    );
  }
}
