import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/navigation_provider.dart';
import 'screens/about_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/navigation_screen.dart';
import 'screens/simulation_screen.dart';
import 'screens/ucs_visualization_screen.dart';
import 'utils/constants.dart';
import 'widgets/navigation_header.dart';

/// Root widget aplikasi JalurKita – Navigasi Motor Menggunakan Algoritma UCS.
class JalurKitaApp extends StatelessWidget {
  const JalurKitaApp({
    super.key,
    this.provider,
  });

  /// Opsional: dapat disuntikkan untuk keperluan unit/widget testing.
  final NavigationProvider? provider;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<NavigationProvider>(
      create: (_) {
        if (provider != null) return provider!;
        final p = NavigationProvider();
        p.initialize();
        return p;
      },
      child: Consumer<NavigationProvider>(
        builder: (context, navProvider, _) {
          return MaterialApp(
            title: '${AppConstants.appName} – Navigasi Motor UCS',
            debugShowCheckedModeBanner: false,
            themeMode:
                navProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            theme: _buildLightTheme(),
            darkTheme: _buildDarkTheme(),
            home: const _JalurKitaShell(),
          );
        },
      ),
    );
  }

  ThemeData _buildLightTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppConstants.primaryBlue,
      onPrimary: AppConstants.white,
      primaryContainer: AppConstants.lightBlue,
      onPrimaryContainer: AppConstants.navyBlue,
      secondary: AppConstants.green,
      onSecondary: AppConstants.white,
      secondaryContainer: Color(0xFFD7F5EA),
      onSecondaryContainer: AppConstants.navyBlue,
      error: AppConstants.dangerRed,
      onError: AppConstants.white,
      surface: AppConstants.white,
      onSurface: AppConstants.navyBlue,
      outline: Color(0xFFD0DDF0),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppConstants.lightBlue,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryBlue,
          foregroundColor: AppConstants.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppConstants.navyBlue,
          side: const BorderSide(color: AppConstants.primaryBlue),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppConstants.lightBlue,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFC8D9F2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFC8D9F2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppConstants.primaryBlue,
            width: 1.8,
          ),
        ),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppConstants.primaryBlue,
      onPrimary: AppConstants.white,
      primaryContainer: AppConstants.darkCard,
      onPrimaryContainer: AppConstants.white,
      secondary: AppConstants.green,
      onSecondary: AppConstants.white,
      error: AppConstants.dangerRed,
      onError: AppConstants.white,
      surface: AppConstants.darkSurface,
      onSurface: AppConstants.white,
      outline: AppConstants.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppConstants.darkBg,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryBlue,
          foregroundColor: AppConstants.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppConstants.darkSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppConstants.darkBorder),
        ),
      ),
    );
  }
}

class _MenuEntry {
  const _MenuEntry(this.title, this.icon);

  final String title;
  final IconData icon;
}

const List<_MenuEntry> _menuEntries = [
  _MenuEntry('Dashboard', Icons.dashboard_rounded),
  _MenuEntry('Peta Navigasi', Icons.map_rounded),
  _MenuEntry('Graf UCS', Icons.hub_rounded),
  _MenuEntry('Simulasi Algoritma', Icons.tune_rounded),
  _MenuEntry('Riwayat Perjalanan', Icons.history_rounded),
  _MenuEntry('Tentang Aplikasi', Icons.info_outline_rounded),
];

class _JalurKitaShell extends StatelessWidget {
  const _JalurKitaShell();

  static const List<Widget> _screens = [
    DashboardScreen(),
    NavigationScreen(),
    UcsVisualizationScreen(),
    SimulationScreen(),
    HistoryScreen(),
    AboutScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final scaffoldKey = GlobalKey<ScaffoldState>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                _buildSidebar(provider),
                Expanded(
                  child: Column(
                    children: [
                      NavigationHeader(
                        pageTitle: _menuEntries[provider.selectedNavIndex].title,
                      ),
                      _buildFeedbackBanner(provider),
                      Expanded(
                        child: _screens[provider.selectedNavIndex],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Layout responsif tablet & smartphone
        return Scaffold(
          key: scaffoldKey,
          drawer: Drawer(
            backgroundColor: AppConstants.navyBlue,
            child: SafeArea(child: _buildSidebarContent(provider, isDrawer: true, context: context)),
          ),
          body: SafeArea(
            child: Column(
              children: [
                NavigationHeader(
                  pageTitle: _menuEntries[provider.selectedNavIndex].title,
                  showMobileMenuButton: true,
                  onOpenDrawer: () => scaffoldKey.currentState?.openDrawer(),
                ),
                _buildFeedbackBanner(provider),
                Expanded(
                  child: _screens[provider.selectedNavIndex],
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: provider.selectedNavIndex.clamp(0, 4),
            onDestinationSelected: provider.setNavIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded),
                label: 'Peta',
              ),
              NavigationDestination(
                icon: Icon(Icons.hub_outlined),
                selectedIcon: Icon(Icons.hub_rounded),
                label: 'Graf UCS',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Simulasi',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history_rounded),
                label: 'Riwayat',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar(NavigationProvider provider) {
    return Container(
      width: 248,
      color: AppConstants.navyBlue,
      child: _buildSidebarContent(provider),
    );
  }

  Widget _buildSidebarContent(
    NavigationProvider provider, {
    bool isDrawer = false,
    BuildContext? context,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppConstants.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppConstants.primaryBlue.withValues(alpha: 0.65),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.two_wheeler_rounded,
                  color: AppConstants.green,
                  size: 26,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConstants.appName,
                        style: TextStyle(
                          color: AppConstants.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Motor UCS Serang',
                        style: TextStyle(
                          color: Color(0xFF9AC5FF),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'NAVIGASI UTAMA',
              style: TextStyle(
                color: Color(0xFF8AA4CF),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _menuEntries.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: provider.selectedNavIndex == i
                    ? AppConstants.primaryBlue
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    provider.setNavIndex(i);
                    if (isDrawer && context != null) {
                      Navigator.of(context).pop();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _menuEntries[i].icon,
                          size: 20,
                          color: provider.selectedNavIndex == i
                              ? AppConstants.white
                              : const Color(0xFFB7CBEB),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _menuEntries[i].title,
                            style: TextStyle(
                              color: provider.selectedNavIndex == i
                                  ? AppConstants.white
                                  : const Color(0xFFDCE8FA),
                              fontWeight: provider.selectedNavIndex == i
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppConstants.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'UNIBA → Rumah Kost Betah\nOpenStreetMap + Algoritma UCS',
              style: TextStyle(
                color: Color(0xFFB5C9E8),
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackBanner(NavigationProvider provider) {
    final msg = provider.errorMessage ?? provider.statusMessage;
    if (msg == null) return const SizedBox.shrink();
    final isError = provider.errorMessage != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      color: isError
          ? AppConstants.dangerRed.withValues(alpha: 0.14)
          : AppConstants.green.withValues(alpha: 0.12),
      child: Row(
        children: [
          Icon(
            isError ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: isError ? AppConstants.dangerRed : AppConstants.green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isError
                    ? AppConstants.dangerRed
                    : (provider.isDarkMode
                        ? AppConstants.white
                        : AppConstants.navyBlue),
              ),
            ),
          ),
          IconButton(
            onPressed: provider.clearNotifications,
            icon: const Icon(Icons.close_rounded, size: 17),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
