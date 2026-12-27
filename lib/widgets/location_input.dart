import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/graph_edge.dart';
import '../models/location_model.dart';
import '../providers/navigation_provider.dart';
import '../services/location_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Panel input lokasi awal (UNIBA), tujuan (Kosan Depan UNPAM yang dapat diedit),
/// pencarian alamat, pemilihan lokasi lewat peta, GPS, favorit, dan tombol cari rute.
class LocationInputPanel extends StatefulWidget {
  const LocationInputPanel({super.key});

  @override
  State<LocationInputPanel> createState() => _LocationInputPanelState();
}

class _LocationInputPanelState extends State<LocationInputPanel> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _goalLatController = TextEditingController();
  final TextEditingController _goalLonController = TextEditingController();
  final TextEditingController _goalNameController = TextEditingController();

  bool _searchForStart = false;
  bool _showGoalCoordEditor = false;

  @override
  void dispose() {
    _searchController.dispose();
    _goalLatController.dispose();
    _goalLonController.dispose();
    _goalNameController.dispose();
    super.dispose();
  }

  void _openOrSyncGoalEditor(LocationModel endLoc) {
    _goalNameController.text = endLoc.name;
    _goalLatController.text = endLoc.latitude.toStringAsFixed(6);
    _goalLonController.text = endLoc.longitude.toStringAsFixed(6);
    setState(() {
      _showGoalCoordEditor = !_showGoalCoordEditor;
    });
  }

  void _applyGoalCoordinates(NavigationProvider provider) {
    final lat = double.tryParse(_goalLatController.text.trim().replaceAll(',', '.'));
    final lon = double.tryParse(_goalLonController.text.trim().replaceAll(',', '.'));
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Koordinat tidak valid. Contoh: -6.121380 dan 106.205753'),
        ),
      );
      return;
    }

    provider.updateGoalCoordinates(
      latitude: lat,
      longitude: lon,
      name: _goalNameController.text,
    );
    setState(() {
      _showGoalCoordEditor = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;
    final start = provider.startLocation;
    final end = provider.endLocation;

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
          // Header panel
          Row(
            children: [
              const Icon(
                Icons.my_location_rounded,
                color: AppConstants.primaryBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Titik Awal & Tujuan Perjalanan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
              ),
              IconButton(
                onPressed: provider.swapLocations,
                icon: const Icon(Icons.swap_vert_rounded),
                tooltip: 'Tukar Lokasi Awal & Tujuan',
                color: AppConstants.primaryBlue,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Kartu Lokasi Awal
          _buildLocationBox(
            context: context,
            isDark: isDark,
            label: 'LOKASI AWAL',
            location: start,
            dotColor: AppConstants.primaryBlue,
            isPicking: provider.mapPickTarget == MapPickTarget.start,
            isFavorited: provider.isLocationFavorited(start),
            onPickOnMap: () => provider.setMapPickTarget(MapPickTarget.start),
            onToggleFavorite: () => provider.toggleFavoriteLocation(start),
            extraAction: TextButton.icon(
              onPressed:
                  provider.isLocatingUser ? null : provider.useCurrentLocationAsStart,
              icon: provider.isLocatingUser
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.gps_fixed_rounded, size: 15),
              label: const Text(
                'Lokasi Saat Ini',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Kartu Lokasi Tujuan (Kosan Depan UNPAM — Editable)
          _buildLocationBox(
            context: context,
            isDark: isDark,
            label: 'LOKASI TUJUAN (KOORDINAT DAPAT DIEDIT)',
            location: end,
            dotColor: AppConstants.green,
            isPicking: provider.mapPickTarget == MapPickTarget.end,
            isFavorited: provider.isLocationFavorited(end),
            onPickOnMap: () => provider.setMapPickTarget(MapPickTarget.end),
            onToggleFavorite: () => provider.toggleFavoriteLocation(end),
            extraAction: TextButton.icon(
              onPressed: () => _openOrSyncGoalEditor(end),
              icon: const Icon(Icons.edit_location_alt_rounded, size: 15),
              label: const Text(
                'Edit Koordinat Kosan',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),

          // Editor Koordinat Kosan Inline
          if (_showGoalCoordEditor) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppConstants.primaryBlue),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Konfirmasi Koordinat Kosan Depan UNPAM',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppConstants.white : AppConstants.navyBlue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _goalNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Kosan / Tujuan',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _goalLatController,
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _goalLonController,
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () =>
                            setState(() => _showGoalCoordEditor = false),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _applyGoalCoordinates(provider),
                        icon: const Icon(Icons.check_rounded, size: 17),
                        label: const Text('Simpan & Hitung UCS'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Pencarian Alamat Kota Serang
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: _searchForStart
                        ? 'Cari alamat awal di Serang...'
                        : 'Cari alamat tujuan / kosan di Serang...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              provider.clearAddressResults();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: provider.searchAddress,
                ),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(
                  _searchForStart ? 'Set Awal' : 'Set Tujuan',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                selected: _searchForStart,
                onSelected: (val) => setState(() => _searchForStart = val),
              ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: provider.isSearchingAddress
                    ? null
                    : () => provider.searchAddress(_searchController.text),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                child: provider.isSearchingAddress
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Cari'),
              ),
            ],
          ),

          // Hasil Pencarian Alamat
          if (provider.addressSearchResults.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              decoration: BoxDecoration(
                color: isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppConstants.darkBorder : const Color(0xFFC5DAF8),
                ),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: provider.addressSearchResults.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final loc = provider.addressSearchResults[idx];
                  return ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: AppConstants.primaryBlue,
                    ),
                    title: Text(
                      loc.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    subtitle: Text(
                      loc.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onTap: () {
                      if (_searchForStart) {
                        provider.setStartLocation(loc);
                      } else {
                        provider.setEndLocation(loc);
                      }
                      provider.clearAddressResults();
                      _searchController.clear();
                    },
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Lokasi Favorit & Preset Cepat Serang
          Text(
            'Lokasi Favorit & Preset Cepat (Klik untuk pilih tujuan)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF9EB5DA) : const Color(0xFF516585),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final fav in provider.favorites.take(4))
                ActionChip(
                  avatar: const Icon(
                    Icons.star_rounded,
                    size: 15,
                    color: AppConstants.warningAmber,
                  ),
                  label: Text(
                    fav.name.length > 24
                        ? '${fav.name.substring(0, 22)}…'
                        : fav.name,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () {
                    if (fav.id == 'uniba_serang') {
                      provider.setStartLocation(fav);
                    } else {
                      provider.setEndLocation(fav);
                    }
                  },
                ),
              for (final preset in LocationService.presetSerangLocations()
                  .where((p) => !p.isFavorite)
                  .take(2))
                ActionChip(
                  avatar: const Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: AppConstants.primaryBlue,
                  ),
                  label: Text(
                    preset.name.length > 22
                        ? '${preset.name.substring(0, 20)}…'
                        : preset.name,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: () => provider.setEndLocation(preset),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Pengaturan Bobot UCS & Kecepatan Motor
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<CostMetric>(
                segments: const [
                  ButtonSegment(
                    value: CostMetric.travelTime,
                    label: Text('Waktu (Mnt)', style: TextStyle(fontSize: 11.5)),
                    icon: Icon(Icons.timer_outlined, size: 15),
                  ),
                  ButtonSegment(
                    value: CostMetric.distance,
                    label: Text('Jarak (m)', style: TextStyle(fontSize: 11.5)),
                    icon: Icon(Icons.straighten_rounded, size: 15),
                  ),
                ],
                selected: {provider.costMetric},
                onSelectionChanged: (selected) =>
                    provider.setCostMetric(selected.first),
              ),
              DropdownButton<double>(
                value: provider.speedMultiplier,
                isDense: true,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 0.75, child: Text('0.75× (Macet)')),
                  DropdownMenuItem(value: 1.0, child: Text('1.0× (Normal)')),
                  DropdownMenuItem(value: 1.25, child: Text('1.25× (Lancar)')),
                ],
                onChanged: (val) {
                  if (val != null) provider.setSpeedMultiplier(val);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Tombol Utama: Cari Rute UCS
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => provider.calculateRoute(saveToHistory: true),
              icon: const Icon(Icons.route_rounded, size: 20),
              label: const Text('Cari Rute Optimal (UCS)'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationBox({
    required BuildContext context,
    required bool isDark,
    required String label,
    required LocationModel location,
    required Color dotColor,
    required bool isPicking,
    required bool isFavorited,
    required VoidCallback onPickOnMap,
    required VoidCallback onToggleFavorite,
    Widget? extraAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPicking
            ? AppConstants.primaryBlue.withValues(alpha: 0.12)
            : (isDark ? AppConstants.darkSurface : AppConstants.lightBlue),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPicking
              ? AppConstants.primaryBlue
              : (isDark ? AppConstants.darkBorder : const Color(0xFFCDE0FA)),
          width: isPicking ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: isDark
                        ? const Color(0xFF9EC2FF)
                        : AppConstants.primaryBlue,
                  ),
                ),
              ),
              IconButton(
                onPressed: onToggleFavorite,
                icon: Icon(
                  isFavorited ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 19,
                  color: isFavorited
                      ? AppConstants.warningAmber
                      : (isDark ? Colors.white54 : Colors.black45),
                ),
                tooltip: isFavorited
                    ? 'Hapus dari Favorit'
                    : 'Simpan ke Lokasi Favorit',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Text(
            location.name,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            location.address,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? const Color(0xFFB5C7E6) : const Color(0xFF4F6282),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            'Koordinat: ${AppHelpers.formatCoord(location.latLng)}',
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'monospace',
              color: isDark ? const Color(0xFF8FB8FF) : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: onPickOnMap,
                icon: Icon(
                  isPicking
                      ? Icons.touch_app_rounded
                      : Icons.add_location_alt_outlined,
                  size: 15,
                ),
                label: Text(
                  isPicking ? 'Klik Peta Sekarang...' : 'Pilih di Peta',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?extraAction,
            ],
          ),
        ],
      ),
    );
  }
}
