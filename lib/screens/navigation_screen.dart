import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../widgets/location_input.dart';
import '../widgets/map_widget.dart';
import '../widgets/route_card.dart';
import '../widgets/route_info_panel.dart';

/// Halaman Peta Navigasi layar penuh dengan fokus pada peta interaktif Kota Serang,
/// panduan belokan motor, dan kontrol rute cepat.
class NavigationScreen extends StatelessWidget {
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 980;
        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(
                  flex: 7,
                  child: MapWidget(),
                ),
                const SizedBox(width: 18),
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const LocationInputPanel(),
                        const SizedBox(height: 14),
                        if (provider.routes.isNotEmpty) ...[
                          for (var i = 0; i < provider.routes.length; i++) ...[
                            RouteCard(
                              route: provider.routes[i],
                              isSelected: provider.selectedRouteIndex == i,
                              routeColor: AppConstants.alternativeRouteColors[
                                  i % AppConstants.alternativeRouteColors.length],
                              isDark: isDark,
                              onTap: () => provider.selectRouteIndex(i),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                        const RouteInfoPanel(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              const MapWidget(height: 410),
              const SizedBox(height: 14),
              const LocationInputPanel(),
              const SizedBox(height: 14),
              for (var i = 0; i < provider.routes.length; i++) ...[
                RouteCard(
                  route: provider.routes[i],
                  isSelected: provider.selectedRouteIndex == i,
                  routeColor: AppConstants.alternativeRouteColors[
                      i % AppConstants.alternativeRouteColors.length],
                  isDark: isDark,
                  onTap: () => provider.selectRouteIndex(i),
                ),
                const SizedBox(height: 10),
              ],
              const RouteInfoPanel(),
            ],
          ),
        );
      },
    );
  }
}
