import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/graph_node.dart';
import '../models/location_model.dart';
import '../models/route_model.dart';
import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/route_card.dart';

/// Halaman Simulasi Algoritma:
/// - Panel informasi graf & sumber data OpenStreetMap
/// - Mekanisme impor JSON OpenStreetMap / sinkronisasi Overpass API
/// - Perbandingan jalur alternatif side-by-side
/// - Uji verifikasi graf kecil agar hasil UCS dapat dibandingkan dengan hitungan manual
class SimulationScreen extends StatefulWidget {
  const SimulationScreen({super.key});

  @override
  State<SimulationScreen> createState() => _SimulationScreenState();
}

class _SimulationScreenState extends State<SimulationScreen> {
  final TextEditingController _osmJsonController = TextEditingController();
  RouteModel? _manualGraphVerificationResult;

  @override
  void dispose() {
    _osmJsonController.dispose();
    super.dispose();
  }

  /// Menjalankan UCS pada graf kecil uji 5 simpul (A -> B/C -> D -> E)
  /// yang dapat diverifikasi langsung dengan perhitungan manual di kertas.
  void _runManualVerificationGraph() {
    final nodes = <String, GraphNode>{
      'A': const GraphNode(
        id: 'A',
        label: 'A (Start)',
        latitude: -6.120,
        longitude: 106.190,
      ),
      'B': const GraphNode(
        id: 'B',
        label: 'B',
        latitude: -6.118,
        longitude: 106.195,
      ),
      'C': const GraphNode(
        id: 'C',
        label: 'C',
        latitude: -6.122,
        longitude: 106.195,
      ),
      'D': const GraphNode(
        id: 'D',
        label: 'D',
        latitude: -6.119,
        longitude: 106.200,
      ),
      'E': const GraphNode(
        id: 'E',
        label: 'E (Goal)',
        latitude: -6.121,
        longitude: 106.205,
      ),
    };

    GraphEdge makeEdge(
      String id,
      String from,
      String to,
      double costMinutes,
      String street,
    ) {
      final nFrom = nodes[from]!;
      final nTo = nodes[to]!;
      return GraphEdge(
        id: id,
        fromId: from,
        toId: to,
        streetName: street,
        highwayType: 'secondary',
        distanceMeters: costMinutes * 500,
        estimatedMinutes: costMinutes,
        geometry: [nFrom.latLng, nTo.latLng],
      );
    }

    final adjacency = <String, List<GraphEdge>>{
      'A': [
        makeEdge('ab', 'A', 'B', 2, 'Ruas A–B (Biaya 2)'),
        makeEdge('ac', 'A', 'C', 5, 'Ruas A–C (Biaya 5)'),
      ],
      'B': [
        makeEdge('bd', 'B', 'D', 4, 'Ruas B–D (Biaya 4)'),
        makeEdge('bc', 'B', 'C', 1, 'Ruas B–C (Biaya 1)'),
      ],
      'C': [
        makeEdge('cd', 'C', 'D', 2, 'Ruas C–D (Biaya 2)'),
        makeEdge('ce', 'C', 'E', 7, 'Ruas C–E (Biaya 7)'),
      ],
      'D': [
        makeEdge('de', 'D', 'E', 3, 'Ruas D–E (Biaya 3)'),
      ],
      'E': [],
    };

    final smallGraph = RoadGraph(
      nodes: nodes,
      adjacency: adjacency,
      sourceDescription: 'Graf Uji Verifikasi Manual (5 Simpul)',
    );

    const startLoc = LocationModel(
      id: 'test_a',
      name: 'Simpul A',
      address: 'Graf Uji Manual',
      latitude: -6.120,
      longitude: 106.190,
    );
    const goalLoc = LocationModel(
      id: 'test_e',
      name: 'Simpul E',
      address: 'Graf Uji Manual',
      latitude: -6.121,
      longitude: 106.205,
    );

    final result = UniformCostSearch.run(
      graph: smallGraph,
      startNodeId: 'A',
      goalNodeId: 'E',
      startLocation: startLoc,
      endLocation: goalLoc,
      metric: CostMetric.travelTime,
      routeTitle: 'Hasil Uji Graf Kecil (A → B → C → D → E)',
    );

    setState(() {
      _manualGraphVerificationResult = result;
    });
  }

  Future<void> _importOsmJson(NavigationProvider provider) async {
    final text = _osmJsonController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tempelkan data JSON Overpass/OSM terlebih dahulu.'),
        ),
      );
      return;
    }

    final ok = await provider.importCustomOsmJson(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Data OpenStreetMap berhasil diimpor dan dihitung ulang dengan UCS!'
              : (provider.errorMessage ?? 'Gagal mengimpor JSON OSM.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;
    final graph = provider.roadGraph;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Panel Informasi Graf OpenStreetMap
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
                          Icons.hub_rounded,
                          color: AppConstants.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Panel Informasi Graf Jaringan Jalan',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppConstants.white
                                  : AppConstants.navyBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _statChip(
                          isDark,
                          'Sumber Data',
                          graph?.sourceDescription ?? '-',
                        ),
                        _statChip(
                          isDark,
                          'Total Simpul Persimpangan',
                          '${graph?.nodes.length ?? 0} node',
                        ),
                        _statChip(
                          isDark,
                          'Total Segmen Jalan Berarah',
                          '${graph?.allEdges.length ?? 0} edge',
                        ),
                        _statChip(
                          isDark,
                          'Metrik UCS Aktif',
                          provider.costMetric == CostMetric.travelTime
                              ? 'Waktu Tempuh Motor (menit)'
                              : 'Jarak Jalan Nyata (meter)',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: provider.isSyncingOsm
                              ? null
                              : provider.syncLiveOpenStreetMapData,
                          icon: provider.isSyncingOsm
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cloud_download_rounded,
                                  size: 18),
                          label: const Text('Ambil Data Live Overpass API'),
                        ),
                        OutlinedButton.icon(
                          onPressed: provider.resetJourney,
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          label: const Text('Kembalikan Graf Serang Default'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Perbandingan Jalur Alternatif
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
                    Text(
                      'Perbandingan Rute Optimal & Jalur Alternatif (Kota Serang)',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark ? AppConstants.white : AppConstants.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Klik salah satu kartu untuk memvisualisasikan jalur tersebut pada peta & graf UCS.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? const Color(0xFFB5C7E6)
                            : const Color(0xFF516585),
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 860;
                        if (isWide && provider.routes.isNotEmpty) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < provider.routes.length; i++) ...[
                                Expanded(
                                  child: RouteCard(
                                    route: provider.routes[i],
                                    isSelected: provider.selectedRouteIndex == i,
                                    isDark: isDark,
                                    onTap: () => provider.selectRouteIndex(i),
                                  ),
                                ),
                                if (i < provider.routes.length - 1)
                                  const SizedBox(width: 12),
                              ],
                            ],
                          );
                        }
                        return Column(
                          children: [
                            for (var i = 0; i < provider.routes.length; i++) ...[
                              RouteCard(
                                route: provider.routes[i],
                                isSelected: provider.selectedRouteIndex == i,
                                isDark: isDark,
                                onTap: () => provider.selectRouteIndex(i),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Uji Verifikasi Perhitungan Manual (Graf Kecil 5 Simpul)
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
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Uji Verifikasi Graf Kecil (Perbandingan Hitungan Manual)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppConstants.white
                                    : AppConstants.navyBlue,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Sisi uji: A→B(2), A→C(5), B→C(1), B→D(4), C→D(2), C→E(7), D→E(3). '
                              'Hitungan manual optimal: A → B → C → D → E dengan total cost = 8.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? const Color(0xFFB5C7E6)
                                    : const Color(0xFF4F6282),
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          onPressed: _runManualVerificationGraph,
                          icon: const Icon(Icons.calculate_rounded, size: 18),
                          label: const Text('Jalankan Uji UCS Graf Kecil'),
                        ),
                      ],
                    ),
                    if (_manualGraphVerificationResult != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppConstants.darkSurface
                              : AppConstants.lightBlue,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppConstants.green),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Jalur Terpilih UCS: ${_manualGraphVerificationResult!.nodeIds.join(' → ')} '
                              '(Total Biaya = ${AppHelpers.formatCost(_manualGraphVerificationResult!.totalCost)})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: AppConstants.green,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final step
                                in _manualGraphVerificationResult!.steps)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${step.stepNumber}. Node ${step.nodeLabel} | '
                                  'Cost = ${AppHelpers.formatCost(step.cost)} | '
                                  'Parent = ${step.parentLabel} | ${step.status}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    color: isDark
                                        ? AppConstants.white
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
              ),
              const SizedBox(height: 16),

              // 4. Mekanisme Impor Data OpenStreetMap (Overpass JSON)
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
                    Text(
                      'Impor Data Jaringan Jalan OpenStreetMap (Format Overpass JSON)',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark ? AppConstants.white : AppConstants.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tempelkan respons JSON dari Overpass API (memiliki array "elements" berisi node & way highway) '
                      'untuk membangun ulang graf UCS secara dinamis.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? const Color(0xFFB5C7E6)
                            : const Color(0xFF4F6282),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _osmJsonController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText:
                            '{"elements": [{"type": "node", "id": 1, "lat": -6.12, "lon": 106.19}, ...]}',
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => _importOsmJson(provider),
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Impor & Bangun Graf UCS'),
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

  Widget _statChip(bool isDark, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? const Color(0xFFA7BCDF)
                  : const Color(0xFF516585),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
        ],
      ),
    );
  }
}
