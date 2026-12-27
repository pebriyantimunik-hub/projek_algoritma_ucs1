import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithms/ucs_algorithm.dart';
import '../models/graph_edge.dart';
import '../models/route_model.dart';
import '../providers/navigation_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/ucs_diagram_builder.dart';
import '../widgets/ucs_graph_widget.dart';

/// Halaman khusus "Graf UCS" yang menampilkan visualisasi graf sesuai denah
/// rute pada Peta Dashboard, dilengkapi tabel Distances (A..Goal), panel
/// Priority Queue bergaya himpunan terurut { (cost, Node), ... },
/// tracker 8 tahapan UCS, verifikasi bobot edge = g(Goal), dan tabel perhitungan.
class UcsVisualizationScreen extends StatelessWidget {
  const UcsVisualizationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NavigationProvider>();
    final isDark = provider.isDarkMode;
    final fullGraph = provider.roadGraph;
    final bundle = provider.diagramBundle;
    final useDiagram = provider.useDiagramMode && bundle != null;

    final RoadGraph? activeGraph = useDiagram ? bundle.diagramGraph : fullGraph;
    final RouteModel? activeRoute =
        useDiagram ? bundle.diagramRoute : provider.activeRoute;
    final steps = provider.activeSimulationSteps;
    final currentStep = provider.currentSimulationStep;

    if (fullGraph == null || activeGraph == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final startNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.first
        : '-';
    final goalNodeId = activeRoute?.nodeIds.isNotEmpty == true
        ? activeRoute!.nodeIds.last
        : '-';
    final startLabel = activeGraph.nodes[startNodeId]?.label ?? startNodeId;
    final goalLabel = activeGraph.nodes[goalNodeId]?.label ?? goalNodeId;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1260),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header & Kontrol Simulasi UCS
              _buildControlHeader(provider, activeRoute, steps),
              const SizedBox(height: 16),

              // 2. Ringkasan Metrik UCS
              _buildUcsInfoMetricsPanel(
                isDark: isDark,
                startLabel: startLabel,
                goalLabel: goalLabel,
                checkedCount: currentStep?.visitedNodeIds.length ??
                    (activeRoute?.nodesCheckedCount ?? 0),
                frontierCount: currentStep?.queueSnapshot.length ?? 0,
                optimalDistance: activeRoute?.isReachable == true
                    ? AppHelpers.formatDistance(activeRoute!.totalDistanceMeters)
                    : '-',
                executionMicros: activeRoute?.executionMicros ?? 0,
              ),
              const SizedBox(height: 16),

              // 3. Penjelasan Langkah Aktif + Tracker 8 Tahapan
              if (currentStep != null) ...[
                _buildActiveStepBanner(isDark, currentStep),
                const SizedBox(height: 12),
                _buildEightStageTracker(isDark, currentStep),
                const SizedBox(height: 16),
              ],

              // 4. Layout Utama: Diagram Graf UCS (Kiri) + Panel Distances & Priority Queue (Kanan)
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 980;
                  final graphCard = Container(
                    padding: const EdgeInsets.all(16),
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
                        UcsGraphWidget(
                          fullGraph: fullGraph,
                          dashboardRoutes: provider.routes,
                          selectedRouteIndex: provider.selectedRouteIndex,
                          diagramBundle: bundle,
                          useDiagramMode: provider.useDiagramMode,
                          onToggleDiagramMode: provider.setUseDiagramMode,
                          currentStep: currentStep,
                          isDark: isDark,
                          height: 410,
                        ),
                        if (useDiagram) ...[
                          const SizedBox(height: 12),
                          _buildNodeMappingChips(isDark, bundle),
                        ],
                      ],
                    ),
                  );

                  final sidePanels = Column(
                    children: [
                      if (useDiagram) ...[
                        _buildDistancesBoxPanel(
                          isDark: isDark,
                          bundle: bundle,
                          step: currentStep,
                          metric: provider.costMetric,
                        ),
                        const SizedBox(height: 14),
                      ],
                      _buildPriorityQueueSidePanel(
                        isDark: isDark,
                        step: currentStep,
                        metric: provider.costMetric,
                        nodeCodes: useDiagram ? bundle.nodeCodes : const {},
                      ),
                    ],
                  );

                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: graphCard),
                        const SizedBox(width: 16),
                        SizedBox(width: 320, child: sidePanels),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      graphCard,
                      const SizedBox(height: 16),
                      sidePanels,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // 5. Panel Jalur Optimal & Verifikasi Penjumlahan Bobot Edge == g(Goal)
              if (activeRoute != null && activeRoute.isReachable) ...[
                _buildOptimalPathVerificationCard(
                  isDark: isDark,
                  graph: activeGraph,
                  route: activeRoute,
                  currentStep: currentStep,
                  nodeCodes: useDiagram ? bundle.nodeCodes : const {},
                ),
                const SizedBox(height: 16),
              ],

              // 6. Tabel Perhitungan UCS
              _buildCalculationTableCard(
                isDark: isDark,
                steps: steps,
                selectedStepIndex: provider.simulationStepIndex,
                onSelectStep: provider.jumpToSimulationStep,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControlHeader(
    NavigationProvider provider,
    RouteModel? activeRoute,
    List<UcsStepRecord> steps,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppConstants.navyBlue,
        borderRadius: BorderRadius.circular(16),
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
                  const Text(
                    'Visualisasi Proses Uniform Cost Search (Graf UCS)',
                    style: TextStyle(
                      color: AppConstants.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Langkah ${steps.isEmpty ? 0 : provider.simulationStepIndex + 1} dari ${steps.length} iterasi • '
                    'Total Biaya Akhir g(Goal): '
                    '${activeRoute?.isReachable == true ? AppHelpers.formatDistance(activeRoute!.totalDistanceMeters) : "∞"}',
                    style: const TextStyle(
                      color: Color(0xFFD5E4FA),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButton<CostMetric>(
                      value: provider.costMetric,
                      dropdownColor: AppConstants.navyBlue,
                      style: const TextStyle(
                        color: AppConstants.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: CostMetric.distance,
                          child: Text('g(n): Jarak (m)'),
                        ),
                        DropdownMenuItem(
                          value: CostMetric.travelTime,
                          child: Text('g(n): Waktu (mnt)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) provider.setCostMetric(val);
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButton<int>(
                      value: provider.simulationDelayMs,
                      dropdownColor: AppConstants.navyBlue,
                      style: const TextStyle(
                        color: AppConstants.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: 1200,
                          child: Text('Lambat (1.2 dtk)'),
                        ),
                        DropdownMenuItem(
                          value: 700,
                          child: Text('Normal (0.7 dtk)'),
                        ),
                        DropdownMenuItem(
                          value: 250,
                          child: Text('Cepat (0.25 dtk)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) provider.setSimulationDelayMs(val);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: steps.isEmpty ? null : provider.startSimulation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.green,
                  foregroundColor: AppConstants.white,
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 19),
                label: const Text('Mulai Simulasi'),
              ),
              OutlinedButton.icon(
                onPressed:
                    provider.isSimulating ? provider.pauseSimulation : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppConstants.white,
                  side: const BorderSide(color: Color(0xFF7FA6E6)),
                ),
                icon: const Icon(Icons.pause_rounded, size: 19),
                label: const Text('Pause'),
              ),
              OutlinedButton.icon(
                onPressed: (!provider.isSimulating && steps.isNotEmpty)
                    ? provider.resumeSimulation
                    : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppConstants.white,
                  side: const BorderSide(color: Color(0xFF7FA6E6)),
                ),
                icon: const Icon(Icons.play_circle_outline_rounded, size: 19),
                label: const Text('Lanjutkan'),
              ),
              ElevatedButton.icon(
                onPressed: steps.isEmpty ||
                        provider.simulationStepIndex >= steps.length - 1
                    ? null
                    : provider.nextSimulationStep,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryBlue,
                  foregroundColor: AppConstants.white,
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 19),
                label: const Text('Langkah Berikutnya'),
              ),
              OutlinedButton.icon(
                onPressed: steps.isEmpty ? null : provider.resetSimulation,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppConstants.warningAmber,
                  side: const BorderSide(color: AppConstants.warningAmber),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 19),
                label: const Text('Reset'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tabel kotak vertical "Distances:" (A: 0, B: ..., G: ∞) persis seperti diagram referensi.
  Widget _buildDistancesBoxPanel({
    required bool isDark,
    required UcsDiagramBundle bundle,
    required UcsStepRecord? step,
    required CostMetric metric,
  }) {
    final distMap = step?.distanceMapSnapshot ?? const <String, double>{};
    final activeNodeId = step?.nodeId;

    return Container(
      width: double.infinity,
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
          Text(
            'Distances (Nilai g(n)):',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: isDark ? AppConstants.darkBorder : const Color(0xFF475569),
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < bundle.orderedNodeIds.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final nid = bundle.orderedNodeIds[i];
                      final code = bundle.nodeCodes[nid] ?? nid;
                      final dist = distMap[nid];
                      final isHighlighted = nid == activeNodeId ||
                          (step?.relaxedMessages.any((m) => m.startsWith(code)) ==
                              true);
                      final valText = dist == null
                          ? '∞'
                          : (dist == 0
                              ? '0 m'
                              : AppHelpers.formatDistance(dist));

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isHighlighted
                              ? UcsGraphColors.diagramActiveRed
                                  .withValues(alpha: 0.10)
                              : (isDark
                                  ? AppConstants.darkSurface
                                  : AppConstants.white),
                          border: i < bundle.orderedNodeIds.length - 1
                              ? Border(
                                  bottom: BorderSide(
                                    color: isDark
                                        ? AppConstants.darkBorder
                                        : const Color(0xFF94A3B8),
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$code:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppConstants.white
                                    : AppConstants.navyBlue,
                              ),
                            ),
                            Text(
                              valText,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isHighlighted
                                    ? UcsGraphColors.diagramActiveRed
                                    : (dist == null
                                        ? const Color(0xFF64748B)
                                        : (isDark
                                            ? AppConstants.white
                                            : AppConstants.navyBlue)),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Panel Priority Queue khusus di samping grafik:
  /// menampilkan notasi himpunan { (cost, Node), ... } dan daftar terurut g(n) terkecil.
  Widget _buildPriorityQueueSidePanel({
    required bool isDark,
    required UcsStepRecord? step,
    required CostMetric metric,
    required Map<String, String> nodeCodes,
  }) {
    final queue = step?.queueSnapshot ?? const <PriorityQueueEntryRecord>[];

    return Container(
      width: double.infinity,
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: UcsGraphColors.frontierOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.low_priority_rounded,
                  color: UcsGraphColors.frontierOrange,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Panel Priority Queue',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark ? AppConstants.white : AppConstants.navyBlue,
                      ),
                    ),
                    Text(
                      'Terurut nilai g(n) terkecil (${queue.length} item)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? const Color(0xFFA7BCDF)
                            : const Color(0xFF526685),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (queue.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                step?.status == 'Tujuan Ditemukan'
                    ? 'Priority Queue: { } — Goal telah dipilih dengan biaya minimum.'
                    : 'Priority Queue: { }',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppConstants.white : AppConstants.navyBlue,
                ),
              ),
            )
          else ...[
            // Notasi himpunan bergaya buku teks: Priority Queue: { (42 m, B), (85 m, C), ... }
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppConstants.darkSurface
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? AppConstants.darkBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var idx = 0; idx < queue.length; idx++)
                    Builder(
                      builder: (context) {
                        final entry = queue[idx];
                        final code = nodeCodes[entry.nodeId] ??
                            entry.nodeLabel.split(' ').first;
                        final distText =
                            AppHelpers.formatDistance(entry.distanceMeters);
                        final isTopMin = idx == 0;
                        final prefix = idx == 0 ? 'Priority Queue: { ' : '                  ';
                        final suffix = idx == queue.length - 1 ? ' }' : ',';

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 12.5,
                                fontFamily: 'monospace',
                                color: isDark
                                    ? AppConstants.white
                                    : AppConstants.navyBlue,
                              ),
                              children: [
                                TextSpan(
                                  text: prefix,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextSpan(
                                  text: '($distText, $code)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: isTopMin
                                        ? UcsGraphColors.optimalBlue
                                        : UcsGraphColors.frontierOrange,
                                  ),
                                ),
                                TextSpan(text: suffix),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (var idx = 0; idx < queue.length; idx++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: idx == 0
                          ? UcsGraphColors.optimalBlue
                          : UcsGraphColors.frontierOrange,
                      child: Text(
                        '${idx + 1}',
                        style: const TextStyle(
                          color: AppConstants.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${nodeCodes[queue[idx].nodeId] ?? queue[idx].nodeLabel.split(' ').first} = '
                        '${AppHelpers.formatDistance(queue[idx].distanceMeters)}'
                        '${metric == CostMetric.travelTime ? ' (${AppHelpers.formatCost(queue[idx].cost)} mnt)' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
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
    );
  }

  /// Keterangan pemetaan kode huruf A..G ke nama jalan nyata pada Peta Dashboard.
  Widget _buildNodeMappingChips(bool isDark, UcsDiagramBundle bundle) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Keterangan Simpul Denah (Sesuai Peta Dashboard):',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final nid in bundle.orderedNodeIds)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? AppConstants.darkCard : AppConstants.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark
                          ? AppConstants.darkBorder
                          : const Color(0xFFC5DAF8),
                    ),
                  ),
                  child: Text(
                    bundle.diagramGraph.nodes[nid]?.label ?? nid,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          isDark ? AppConstants.white : AppConstants.navyBlue,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOptimalPathVerificationCard({
    required bool isDark,
    required RoadGraph graph,
    required RouteModel route,
    required UcsStepRecord? currentStep,
    required Map<String, String> nodeCodes,
  }) {
    final bool isGoalFinished = currentStep == null ||
        currentStep.status == 'Tujuan Ditemukan' ||
        (route.steps.isNotEmpty &&
            currentStep.stepNumber >= route.steps.last.stepNumber);

    double sumEdgeDistance = 0.0;
    double sumEdgeCost = 0.0;
    for (final e in route.edges) {
      sumEdgeDistance += e.distanceMeters;
      sumEdgeCost += e.costFor(route.costMetric);
    }

    String codeOf(String id) =>
        nodeCodes[id] ?? (graph.nodes[id]?.label.split(' ').first ?? id);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkCard : AppConstants.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isGoalFinished
              ? UcsGraphColors.optimalBlue
              : (isDark ? AppConstants.darkBorder : const Color(0xFFD6E2F5)),
          width: isGoalFinished ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isGoalFinished
                    ? Icons.verified_rounded
                    : Icons.hourglass_bottom_rounded,
                color: isGoalFinished
                    ? UcsGraphColors.optimalBlue
                    : UcsGraphColors.frontierOrange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isGoalFinished
                      ? 'Jalur Optimal UCS & Verifikasi Akumulasi g(Goal)'
                      : 'Simulasi Sedang Berjalan (Selesaikan hingga Goal untuk Jalur Optimal)',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < route.nodeIds.length; i++) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: i == 0
                        ? UcsGraphColors.startDarkGreen
                        : (i == route.nodeIds.length - 1
                            ? UcsGraphColors.goalYellow
                            : (isDark
                                ? AppConstants.darkSurface
                                : AppConstants.lightBlue)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: i == 0
                          ? UcsGraphColors.startDarkGreen
                          : UcsGraphColors.optimalBlue,
                    ),
                  ),
                  child: Text(
                    i == 0
                        ? 'START (${codeOf(route.nodeIds[i])})'
                        : (i == route.nodeIds.length - 1
                            ? 'END (${codeOf(route.nodeIds[i])})'
                            : codeOf(route.nodeIds[i])),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: i == 0
                          ? AppConstants.white
                          : (i == route.nodeIds.length - 1
                              ? AppConstants.navyBlue
                              : (isDark
                                  ? AppConstants.white
                                  : UcsGraphColors.optimalBlue)),
                    ),
                  ),
                ),
                if (i < route.nodeIds.length - 1)
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: UcsGraphColors.optimalBlue,
                  ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  isDark ? AppConstants.darkSurface : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    isDark ? AppConstants.darkBorder : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < route.edges.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i + 1}. ${codeOf(route.edges[i].fromId)} → ${codeOf(route.edges[i].toId)} '
                            '(${route.edges[i].streetName})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppConstants.white
                                  : AppConstants.navyBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelpers.formatDistance(
                            route.edges[i].distanceMeters,
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: UcsGraphColors.optimalBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      'Verifikasi Σ Bobot Edge: ${AppHelpers.formatDistance(sumEdgeDistance)} '
                      '(g(Goal) = ${AppHelpers.formatCost(sumEdgeCost)} '
                      '${route.costMetric == CostMetric.distance ? 'm' : 'mnt'})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: UcsGraphColors.optimalBlue,
                      ),
                    ),
                    Text(
                      'Cocok dengan Total UCS: ${AppHelpers.formatDistance(route.totalDistanceMeters)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalculationTableCard({
    required bool isDark,
    required List<UcsStepRecord> steps,
    required int selectedStepIndex,
    required ValueChanged<int> onSelectStep,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
            'Tabel Perhitungan UCS (Klik baris untuk meninjau langkah pada grafik & Priority Queue)',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(
                isDark ? AppConstants.darkSurface : AppConstants.lightBlue,
              ),
              columns: const [
                DataColumn(
                  label: Text('No', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                DataColumn(
                  label:
                      Text('Node', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                DataColumn(
                  label:
                      Text('g(n)', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                DataColumn(
                  label: Text('Jarak Kumulatif',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                DataColumn(
                  label: Text('Parent',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                DataColumn(
                  label: Text('Status',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
              rows: [
                for (var i = 0; i < steps.length; i++)
                  DataRow(
                    selected: i == selectedStepIndex,
                    onSelectChanged: (_) => onSelectStep(i),
                    cells: [
                      DataCell(Text('${steps[i].stepNumber}')),
                      DataCell(Text(steps[i].nodeLabel)),
                      DataCell(
                        Text(
                          AppHelpers.formatCost(steps[i].cost),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      DataCell(
                        Text(AppHelpers.formatDistance(steps[i].distanceMeters)),
                      ),
                      DataCell(Text(steps[i].parentLabel)),
                      DataCell(_statusBadge(steps[i].status)),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUcsInfoMetricsPanel({
    required bool isDark,
    required String startLabel,
    required String goalLabel,
    required int checkedCount,
    required int frontierCount,
    required String optimalDistance,
    required int executionMicros,
  }) {
    final cards = [
      (
        Icons.play_circle_fill_rounded,
        'Node Awal (Start)',
        startLabel,
        UcsGraphColors.startDarkGreen
      ),
      (
        Icons.flag_rounded,
        'Node Tujuan (Goal)',
        goalLabel,
        const Color(0xFFB45309)
      ),
      (
        Icons.fact_check_rounded,
        'Node Diperiksa (Explored)',
        '$checkedCount node',
        UcsGraphColors.exploredGreen
      ),
      (
        Icons.queue_rounded,
        'Dalam Priority Queue',
        '$frontierCount node',
        UcsGraphColors.frontierOrange
      ),
      (
        Icons.straighten_rounded,
        'Total Jarak Optimal',
        optimalDistance,
        UcsGraphColors.optimalBlue
      ),
      (
        Icons.bolt_rounded,
        'Waktu Eksekusi UCS',
        '$executionMicros µs',
        AppConstants.navyBlue
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 960
            ? 3
            : (constraints.maxWidth >= 560 ? 2 : 1);
        const gap = 10.0;
        final itemW = (constraints.maxWidth - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in cards)
              SizedBox(
                width: itemW,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppConstants.darkCard : AppConstants.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? AppConstants.darkBorder
                          : const Color(0xFFD6E2F5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: item.$4.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(item.$1, size: 19, color: item.$4),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? const Color(0xFFA7BCDF)
                                    : const Color(0xFF526685),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              item.$3,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppConstants.white
                                    : AppConstants.navyBlue,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildActiveStepBanner(bool isDark, UcsStepRecord currentStep) {
    final isGoalReached = currentStep.status == 'Tujuan Ditemukan';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkCard : AppConstants.lightBlue,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isGoalReached
              ? UcsGraphColors.optimalBlue
              : UcsGraphColors.frontierOrange,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isGoalReached
                  ? UcsGraphColors.optimalBlue
                  : UcsGraphColors.frontierOrange,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Langkah ${currentStep.stepNumber}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppConstants.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Node: ${currentStep.nodeLabel} • Status: ${currentStep.status} • '
                  'g(n) = ${AppHelpers.formatCost(currentStep.cost)} '
                  '(${AppHelpers.formatDistance(currentStep.distanceMeters)})',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: isDark ? AppConstants.white : AppConstants.navyBlue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  currentStep.explanation,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? const Color(0xFFC9DAF5)
                        : const Color(0xFF3A4F70),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEightStageTracker(bool isDark, UcsStepRecord step) {
    final isGoalReached = step.status == 'Tujuan Ditemukan';
    final hasRelaxed = step.relaxedMessages.isNotEmpty;
    const stages = [
      '1. Start g(n)=0',
      '2. Tetangga → Queue',
      '3. Pilih Min g(n)',
      '4. Periksa Node',
      '5. Evaluasi Tetangga',
      '6. Perbarui Biaya',
      '7. Cek Goal Min',
      '8. Jalur Optimal',
    ];

    final activeStage =
        isGoalReached ? 7 : (hasRelaxed ? 5 : (step.stepNumber == 1 ? 4 : 4));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppConstants.darkCard : AppConstants.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppConstants.darkBorder : const Color(0xFFD6E2F5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '8 Tahapan Proses Algoritma Uniform Cost Search',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDark ? AppConstants.white : AppConstants.navyBlue,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < stages.length; i++)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: i <= activeStage
                        ? (i == 7 && isGoalReached
                            ? UcsGraphColors.optimalBlue
                            : UcsGraphColors.exploredGreen
                                .withValues(alpha: 0.16))
                        : (isDark
                            ? AppConstants.darkSurface
                            : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: i <= activeStage
                          ? (i == 7 && isGoalReached
                              ? UcsGraphColors.optimalBlue
                              : UcsGraphColors.exploredGreen)
                          : const Color(0xFFCBD5E1),
                    ),
                  ),
                  child: Text(
                    stages[i],
                    style: TextStyle(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w700,
                      color: (i == 7 && isGoalReached)
                          ? AppConstants.white
                          : (isDark
                              ? AppConstants.white
                              : AppConstants.navyBlue),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;
    if (status == 'Tujuan Ditemukan') {
      bg = UcsGraphColors.optimalBlue;
      fg = AppConstants.white;
    } else if (status.contains('Optimal')) {
      bg = UcsGraphColors.exploredGreen;
      fg = AppConstants.white;
    } else {
      bg = UcsGraphColors.frontierOrange.withValues(alpha: 0.22);
      fg = AppConstants.navyBlue;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
