import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../models/mountain_report.dart';
import '../../models/svg_overlay.dart';
import '../../services/svg_overlay_repository.dart';
import '../../state/mountain_report_controller.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/header_bar.dart';
import 'overlay_editor_page.dart';
import 'svg_overlay_painter.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool _showMap = false; // false = hero overview, true = piste map
  bool _panelOpen = false; // starts minimised, persists across view switches
  _RouteRow? _highlightedRoute;

  void _clearHighlight() => setState(() => _highlightedRoute = null);

  void _highlightRoute(_RouteRow row) => setState(() => _highlightedRoute = row);

  /// Called from overview grid – switches to piste map, highlights the run, opens panel
  void _showRunOnMap(_RouteRow row) {
    setState(() {
      _showMap = true;
      _highlightedRoute = row;
      _panelOpen = true;
    });
  }

  _RouteRowsResult _buildRouteRows({
    required SvgOverlaySet overlays,
    required MountainReport? report,
    required bool testHalfOpenEnabled,
  }) {
    final runStatusByName = <String, RunStatus>{
      if (report != null)
        for (final r in report.runs) normalizeOverlayName(r.name): r,
    };
    final liftStatusByName = <String, LiftStatus>{
      if (report != null)
        for (final l in report.lifts) normalizeOverlayName(l.name): l,
    };

    final byNorm = <String, SvgOverlayShape>{};
    for (final s in overlays.shapes) {
      if (s.isAnonymous) continue;
      final existing = byNorm[s.normalizedName];
      if (existing == null) { byNorm[s.normalizedName] = s; continue; }
      final exHint = existing.difficultyHint ?? RunDifficulty.unknown;
      final newHint = s.difficultyHint ?? RunDifficulty.unknown;
      if (exHint == RunDifficulty.unknown && newHint != RunDifficulty.unknown) {
        byNorm[s.normalizedName] = s;
      }
    }

    final runRows = <_RouteRow>[];
    final liftRows = <_RouteRow>[];

    for (final s in byNorm.values) {
      final isLift = _looksLikeLiftName(s.name) || s.name.contains('Gypaète') || s.name.contains('Tapis Bulle');
      final RouteOpenState state;
      if (isLift) {
        final lift = liftStatusByName[s.normalizedName];
        if (lift != null) {
          state = switch (lift.status) {
            LiftOperatingStatus.open => RouteOpenState.open,
            LiftOperatingStatus.expected => RouteOpenState.expected,
            LiftOperatingStatus.closed => RouteOpenState.closed,
          };
        } else if (testHalfOpenEnabled) {
          final midX = overlays.viewBox.left + (overlays.viewBox.width / 2);
          state = s.path.getBounds().center.dx >= midX ? RouteOpenState.open : RouteOpenState.closed;
        } else {
          state = RouteOpenState.unknown;
        }
      } else {
        final run = runStatusByName[s.normalizedName];
        if (run != null) {
          state = switch (run.status) {
            RunOpenStatus.open => RouteOpenState.open,
            RunOpenStatus.expected => RouteOpenState.expected,
            RunOpenStatus.closed => RouteOpenState.closed,
          };
        } else if (testHalfOpenEnabled) {
          final midX = overlays.viewBox.left + (overlays.viewBox.width / 2);
          state = s.path.getBounds().center.dx >= midX ? RouteOpenState.open : RouteOpenState.closed;
        } else {
          state = RouteOpenState.unknown;
        }
      }

      final difficulty = isLift
          ? RunDifficulty.unknown
          : (() {
              final hinted = s.difficultyHint ?? RunDifficulty.unknown;
              final status = runStatusByName[s.normalizedName];
              if (status == null) return hinted;
              final d = status.difficulty;
              return d == RunDifficulty.unknown ? hinted : d;
            }());

      (isLift ? liftRows : runRows).add(_RouteRow(
        name: s.name, normalizedName: s.normalizedName,
        state: state, isLift: isLift, difficulty: difficulty,
      ));
    }

    return _RouteRowsResult(runRows: runRows, liftRows: liftRows);
  }

  bool _looksLikeLiftName(String name) {
    final n = name.toLowerCase();
    final hasTc = RegExp(r'(^|[^a-z0-9])tc([^a-z0-9]|$)').hasMatch(n);
    if (n.contains('run')) return false;
    return n.contains('télésiège') || n.contains('telesiege') ||
        n.contains('télécorde') || n.contains('telecorde') || hasTc ||
        n.contains('poma') || n.contains('t-bar') || n.contains('t bar') ||
        n.contains('téléski') || n.contains('teleski') || n.contains('tele ski') ||
        n.contains('télécabine') || n.contains('telecabine') ||
        n.contains('téléphérique') || n.contains('telepherique') ||
        n.contains('funiculaire') || n.contains('funicular') ||
        n.contains('tow') || n.contains('chair');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<MountainReportController>();
    final report = c.report;

    return Scaffold(
      appBar: HeaderBar(
        title: 'Resort Map',
        actions: [
          if (kDebugMode)
            HeaderActionButton(
              tooltip: 'Overlay editor',
              icon: Icons.edit,
              onPressed: () async {
                final overlays = await SvgOverlayRepository.instance.load();
                if (!context.mounted) return;
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => OverlayEditorPage(
                    imageWidth: overlays.width, imageHeight: overlays.height,
                  ),
                ));
              },
            ),
          HeaderActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh,
            onPressed: c.isLoading ? null : () {
              SvgOverlayRepository.instance.clearCache();
              setState(() {});
              c.refresh();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // View toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                _ViewToggle(
                  label: 'Overview',
                  icon: Icons.grid_view_rounded,
                  selected: !_showMap,
                  onTap: () => setState(() => _showMap = false),
                ),
                const SizedBox(width: 6),
                _ViewToggle(
                  label: 'Piste Map',
                  icon: Icons.map_outlined,
                  selected: _showMap,
                  onTap: () => setState(() => _showMap = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<SvgOverlaySet>(
              future: SvgOverlayRepository.instance.load(),
              builder: (context, snap) {
                final overlays = snap.data;
                if (overlays == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = _buildRouteRows(
                  overlays: overlays, report: report,
                  testHalfOpenEnabled: c.testHalfOpenEnabled,
                );

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _showMap
                      ? _PisteMapView(
                          key: const ValueKey('map'),
                          overlays: overlays, report: report, rows: rows,
                          controller: c,
                          highlightedRoute: _highlightedRoute,
                          panelOpen: _panelOpen,
                          onHighlight: (row) {
                            _highlightRoute(row);
                            // Open panel when highlighting from map tap
                            if (!_panelOpen) setState(() => _panelOpen = true);
                          },
                          onClearHighlight: _clearHighlight,
                          onPanelToggle: (open) => setState(() => _panelOpen = open),
                        )
                      : _HeroOverview(
                          key: const ValueKey('hero'),
                          rows: rows,
                          onShowMap: () => setState(() => _showMap = true),
                          onShowRunOnMap: _showRunOnMap,
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────── View Toggle Button ─────────────

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? SkiColors.violet.withValues(alpha: 0.12) : SkiColors.glassLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? SkiColors.violet.withValues(alpha: 0.2) : SkiColors.glassBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: selected ? SkiColors.violet : SkiColors.text3),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700,
                color: selected ? SkiColors.violet : SkiColors.text3,
              )),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────── Hero Overview ─────────────

class _HeroOverview extends StatelessWidget {
  const _HeroOverview({super.key, required this.rows, required this.onShowMap, required this.onShowRunOnMap});
  final _RouteRowsResult rows;
  final VoidCallback onShowMap;
  final void Function(_RouteRow) onShowRunOnMap;

  @override
  Widget build(BuildContext context) {
    final openRuns = rows.runRows.where((r) => r.state == RouteOpenState.open).length;
    final openLifts = rows.liftRows.where((r) => r.state == RouteOpenState.open).length;

    final groups = <RunDifficulty, List<_RouteRow>>{
      RunDifficulty.easy: [], RunDifficulty.intermediate: [],
      RunDifficulty.difficult: [], RunDifficulty.expert: [],
    };
    for (final r in rows.runRows) { groups[r.difficulty]?.add(r); }

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        // Giant stat hero
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x0F8B5CF6), Colors.transparent],
            ),
          ),
          child: Column(
            children: [
              Text('AX 3 DOMAINES', style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700,
                color: SkiColors.text3, letterSpacing: 1.5,
              )),
              const SizedBox(height: 8),
              RichText(text: TextSpan(children: [
                TextSpan(text: '$openRuns', style: const TextStyle(
                  fontSize: 64, fontWeight: FontWeight.w900, color: Colors.white,
                  letterSpacing: -3, height: 1,
                )),
                TextSpan(text: '/${rows.runRows.length}', style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w600, color: SkiColors.text3,
                )),
              ])),
              const SizedBox(height: 4),
              Text('runs open right now', style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: SkiColors.text2,
              )),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6, runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _HeroPill(text: '🚡 $openLifts/${rows.liftRows.length} lifts'),
                  const _HeroPill(text: '❄️ 45cm base'),
                  const _HeroPill(text: '🌡 -4°C'),
                ],
              ),
            ],
          ),
        ),

        // View Piste Map button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: GestureDetector(
            onTap: onShowMap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  SkiColors.violet.withValues(alpha: 0.08),
                  SkiColors.ice.withValues(alpha: 0.04),
                ]),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SkiColors.violet.withValues(alpha: 0.1)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map_outlined, size: 16, color: SkiColors.violet),
                  SizedBox(width: 8),
                  Text('View Piste Map', style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: SkiColors.violet,
                  )),
                ],
              ),
            ),
          ),
        ),

        // Difficulty grid
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 2, crossAxisSpacing: 8, mainAxisSpacing: 8,
            childAspectRatio: 1.3,
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final entry in [
                (RunDifficulty.easy, 'Green', PisteMarker.green(size: 16, glow: false)),
                (RunDifficulty.intermediate, 'Blue', PisteMarker.blue(size: 16, glow: false)),
                (RunDifficulty.difficult, 'Red', PisteMarker.red(size: 16, glow: false)),
                (RunDifficulty.expert, 'Black', PisteMarker.black(size: 16, glow: false)),
              ])
                GestureDetector(
                  onTap: () {
                    // Show first open run from this difficulty on the map
                    final list = groups[entry.$1] ?? [];
                    final firstOpen = list.where((r) => r.state == RouteOpenState.open).firstOrNull ?? list.firstOrNull;
                    if (firstOpen != null) onShowRunOnMap(firstOpen);
                  },
                  child: _DifficultyCard(
                    label: entry.$2,
                    marker: entry.$3,
                    open: (groups[entry.$1] ?? []).where((r) => r.state == RouteOpenState.open).length,
                    total: (groups[entry.$1] ?? []).length,
                    color: _colorForDifficulty(entry.$1),
                    names: (groups[entry.$1] ?? []).take(4).map((r) => r.name).join(', '),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Lifts card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 16, height: 16, decoration: const BoxDecoration(
                      color: SkiColors.orange, shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.cable, size: 8, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  const Text('Lifts', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('$openLifts/${rows.liftRows.length}', style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: SkiColors.violet,
                  )),
                ]),
                const SizedBox(height: 8),
                _ProgressBar(value: rows.liftRows.isEmpty ? 0 : openLifts / rows.liftRows.length, color: SkiColors.orange),
                const SizedBox(height: 6),
                Text(
                  rows.liftRows.take(6).map((r) => r.name).join(', '),
                  style: const TextStyle(fontSize: 11, color: SkiColors.text2),
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static Color _colorForDifficulty(RunDifficulty d) => switch (d) {
    RunDifficulty.easy => SkiColors.green,
    RunDifficulty.intermediate => SkiColors.electric,
    RunDifficulty.difficult => SkiColors.red,
    RunDifficulty.expert => const Color(0xFF475569),
    RunDifficulty.unknown => const Color(0xFF475569),
  };
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: SkiColors.glassLight,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: SkiColors.glassBorder),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: SkiColors.text2)),
    );
  }
}

class _DifficultyCard extends StatelessWidget {
  const _DifficultyCard({required this.label, required this.marker, required this.open, required this.total, required this.color, required this.names});
  final String label;
  final Widget marker;
  final int open, total;
  final Color color;
  final String names;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            marker,
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text('$open/$total', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: SkiColors.violet)),
          ]),
          const SizedBox(height: 8),
          _ProgressBar(value: total == 0 ? 0 : open / total, color: color),
          const SizedBox(height: 6),
          Expanded(
            child: Text(names, style: const TextStyle(fontSize: 11, color: SkiColors.text2),
              maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value.clamp(0, 1),
        child: Container(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
      ),
    );
  }
}

// ───────────── Piste Map View ─────────────

class _PisteMapView extends StatelessWidget {
  const _PisteMapView({
    super.key,
    required this.overlays, required this.report, required this.rows,
    required this.controller, required this.highlightedRoute,
    required this.panelOpen,
    required this.onHighlight, required this.onClearHighlight,
    required this.onPanelToggle,
  });
  final SvgOverlaySet overlays;
  final MountainReport? report;
  final _RouteRowsResult rows;
  final MountainReportController controller;
  final _RouteRow? highlightedRoute;
  final bool panelOpen;
  final void Function(_RouteRow) onHighlight;
  final VoidCallback onClearHighlight;
  final ValueChanged<bool> onPanelToggle;

  @override
  Widget build(BuildContext context) {
    final openRuns = rows.runRows.where((r) => r.state == RouteOpenState.open).length;
    final openLifts = rows.liftRows.where((r) => r.state == RouteOpenState.open).length;

    return Stack(
      children: [
        // Map fills everything
        Positioned.fill(
          child: GestureDetector(
            onTap: () {
              if (panelOpen) onPanelToggle(false);
            },
            child: InteractiveViewer(
              minScale: 0.6, maxScale: 6,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: overlays.width, height: overlays.height,
                  child: CustomPaint(
                    size: Size(overlays.width, overlays.height),
                    painter: SvgOverlayPainter(
                      overlaySet: overlays,
                      runStatuses: report?.runs ?? const [],
                      liftStatuses: report?.lifts ?? const [],
                      testHalfOpenEnabled: controller.testHalfOpenEnabled,
                      highlightedNormalizedName: highlightedRoute?.normalizedName,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Floating stats at top
        Positioned(
          top: 8, left: 12, right: 12,
          child: Row(
            children: [
              _FloatStat(value: '$openRuns', total: '/${rows.runRows.length}', label: 'Runs', color: SkiColors.mint),
              const SizedBox(width: 6),
              _FloatStat(value: '$openLifts', total: '/${rows.liftRows.length}', label: 'Lifts', color: SkiColors.ice),
              const SizedBox(width: 6),
              const _FloatStat(value: '45', total: 'cm', label: 'Base', color: SkiColors.text3),
            ],
          ),
        ),

        // Floating bottom sheet (animated slide)
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          bottom: panelOpen ? 0 : -(MediaQuery.of(context).size.height * 0.45),
          left: 0, right: 0,
          child: _FloatingPanel(
            rows: rows,
            onHighlight: onHighlight,
            onDismiss: () => onPanelToggle(false),
          ),
        ),

        // Show panel button when hidden
        if (!panelOpen)
          Positioned(
            bottom: 12, left: 0, right: 0,
            child: Center(
              child: GestureDetector(
                onTap: () => onPanelToggle(true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: SkiColors.bg.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: SkiColors.glassBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.expand_less, size: 16, color: SkiColors.violet),
                      SizedBox(width: 6),
                      Text('Show runs & lifts', style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: SkiColors.violet,
                      )),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Highlight banner
        if (highlightedRoute != null)
          _HighlightBanner(route: highlightedRoute!, onClose: onClearHighlight),
      ],
    );
  }
}

class _FloatStat extends StatelessWidget {
  const _FloatStat({required this.value, required this.total, required this.label, required this.color});
  final String value, total, label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: SkiColors.bg.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            RichText(text: TextSpan(children: [
              TextSpan(text: value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
              TextSpan(text: total, style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.3))),
            ])),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.8)),
          ],
        ),
      ),
    );
  }
}

class _FloatingPanel extends StatefulWidget {
  const _FloatingPanel({required this.rows, required this.onHighlight, required this.onDismiss});
  final _RouteRowsResult rows;
  final void Function(_RouteRow) onHighlight;
  final VoidCallback onDismiss;

  @override
  State<_FloatingPanel> createState() => _FloatingPanelState();
}

class _FloatingPanelState extends State<_FloatingPanel> {
  bool _showLifts = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.45),
      decoration: BoxDecoration(
        color: SkiColors.bg.withValues(alpha: 0.92),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: const Border(top: BorderSide(color: SkiColors.glassBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle - swipe down to dismiss
          GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 200) widget.onDismiss();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              color: Colors.transparent, // hit area
              child: Center(
                child: Container(width: 32, height: 4, decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(2),
                )),
              ),
            ),
          ),

          // Runs / Lifts tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              _PanelTab(
                label: '⛷ Runs',
                selected: !_showLifts,
                onTap: () => setState(() => _showLifts = false),
              ),
              const SizedBox(width: 4),
              _PanelTab(
                label: '🚡 Lifts',
                selected: _showLifts,
                onTap: () => setState(() => _showLifts = true),
              ),
            ]),
          ),
          const SizedBox(height: 8),

          // Content
          Flexible(
            child: _showLifts
                ? _LiftsList(rows: widget.rows.liftRows, onHighlight: widget.onHighlight)
                : _GroupedRunsList(rows: widget.rows.runRows, onHighlight: widget.onHighlight),
          ),
        ],
      ),
    );
  }
}

class _PanelTab extends StatelessWidget {
  const _PanelTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected ? SkiColors.violet.withValues(alpha: 0.1) : SkiColors.glassLight,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? SkiColors.violet.withValues(alpha: 0.2) : SkiColors.glassBorder,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800,
              color: selected ? SkiColors.violet : SkiColors.text3,
            ),
          ),
        ),
      ),
    );
  }
}

// Runs grouped by difficulty with collapsible sections
class _GroupedRunsList extends StatefulWidget {
  const _GroupedRunsList({required this.rows, required this.onHighlight});
  final List<_RouteRow> rows;
  final void Function(_RouteRow) onHighlight;

  @override
  State<_GroupedRunsList> createState() => _GroupedRunsListState();
}

class _GroupedRunsListState extends State<_GroupedRunsList> {
  final _expanded = <RunDifficulty>{};

  static const _order = [
    RunDifficulty.easy, RunDifficulty.intermediate,
    RunDifficulty.difficult, RunDifficulty.expert, RunDifficulty.unknown,
  ];

  static String _label(RunDifficulty d) => switch (d) {
    RunDifficulty.easy => 'Green',
    RunDifficulty.intermediate => 'Blue',
    RunDifficulty.difficult => 'Red',
    RunDifficulty.expert => 'Black',
    RunDifficulty.unknown => 'Other',
  };

  static Color _color(RunDifficulty d) => switch (d) {
    RunDifficulty.easy => SkiColors.green,
    RunDifficulty.intermediate => SkiColors.electric,
    RunDifficulty.difficult => SkiColors.red,
    RunDifficulty.expert => const Color(0xFF334155),
    RunDifficulty.unknown => const Color(0xFF475569),
  };

  static Widget _marker(RunDifficulty d) => switch (d) {
    RunDifficulty.easy => PisteMarker.green(size: 20, glow: true),
    RunDifficulty.intermediate => PisteMarker.blue(size: 20, glow: true),
    RunDifficulty.difficult => PisteMarker.red(size: 20, glow: true),
    RunDifficulty.expert => PisteMarker.black(size: 20, glow: true),
    RunDifficulty.unknown => PisteMarker.black(size: 20, glow: false),
  };

  @override
  Widget build(BuildContext context) {
    final groups = <RunDifficulty, List<_RouteRow>>{};
    for (final r in widget.rows) {
      groups.putIfAbsent(r.difficulty, () => []).add(r);
    }
    // Sort within each group: open first
    for (final list in groups.values) {
      list.sort((a, b) {
        final s = _stateKey(a.state).compareTo(_stateKey(b.state));
        return s != 0 ? s : a.name.compareTo(b.name);
      });
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      children: [
        for (final d in _order)
          if ((groups[d] ?? []).isNotEmpty)
            _DifficultyGroup(
              difficulty: d,
              label: _label(d),
              color: _color(d),
              marker: _marker(d),
              rows: groups[d]!,
              expanded: _expanded.contains(d),
              onToggle: () => setState(() {
                if (_expanded.contains(d)) { _expanded.remove(d); } else { _expanded.add(d); }
              }),
              onHighlight: widget.onHighlight,
            ),
      ],
    );
  }

  static int _stateKey(RouteOpenState s) => switch (s) {
    RouteOpenState.open => 0, RouteOpenState.expected => 1,
    RouteOpenState.unknown => 2, RouteOpenState.closed => 3,
  };
}

class _DifficultyGroup extends StatelessWidget {
  const _DifficultyGroup({
    required this.difficulty, required this.label, required this.color,
    required this.marker, required this.rows, required this.expanded,
    required this.onToggle, required this.onHighlight,
  });
  final RunDifficulty difficulty;
  final String label;
  final Color color;
  final Widget marker;
  final List<_RouteRow> rows;
  final bool expanded;
  final VoidCallback onToggle;
  final void Function(_RouteRow) onHighlight;

  @override
  Widget build(BuildContext context) {
    final open = rows.where((r) => r.state == RouteOpenState.open).length;
    final fraction = rows.isEmpty ? 0.0 : open / rows.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: SkiColors.glass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: expanded ? color.withValues(alpha: 0.3) : SkiColors.glassBorder),
      ),
      child: Column(
        children: [
          // Header
          GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 12, 10),
              child: Row(children: [
                // Colored left edge
                Container(
                  width: 4, height: 28,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 8),
                marker,
                const SizedBox(width: 8),
                Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const Spacer(),
                // Mini progress bar
                SizedBox(
                  width: 40, height: 4,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction.clamp(0, 1),
                      child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$open/${rows.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: SkiColors.text2)),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more, size: 16, color: SkiColors.text3),
                ),
              ]),
            ),
          ),

          // Expanded run list
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Column(
                children: [
                  for (final r in rows)
                    _RunListItem(row: r, onTap: () => onHighlight(r)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// Flat lift list
class _LiftsList extends StatelessWidget {
  const _LiftsList({required this.rows, required this.onHighlight});
  final List<_RouteRow> rows;
  final void Function(_RouteRow) onHighlight;

  @override
  Widget build(BuildContext context) {
    final sorted = List<_RouteRow>.of(rows)
      ..sort((a, b) {
        final s = _stateKey(a.state).compareTo(_stateKey(b.state));
        return s != 0 ? s : a.name.compareTo(b.name);
      });

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      itemCount: sorted.length,
      itemBuilder: (context, i) {
        final r = sorted[i];
        return GestureDetector(
          onTap: () => onHighlight(r),
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SkiColors.glass,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SkiColors.glassBorder),
            ),
            child: Row(children: [
              Container(
                width: 30, height: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: SkiColors.ice.withValues(alpha: 0.08),
                  border: Border.all(color: SkiColors.ice.withValues(alpha: 0.12)),
                ),
                child: const Icon(Icons.cable, size: 14, color: SkiColors.ice),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(r.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
              _RunListItem._badgeFor(r.state),
            ]),
          ),
        );
      },
    );
  }

  static int _stateKey(RouteOpenState s) => switch (s) {
    RouteOpenState.open => 0, RouteOpenState.expected => 1,
    RouteOpenState.unknown => 2, RouteOpenState.closed => 3,
  };
}

class _RunListItem extends StatelessWidget {
  const _RunListItem({required this.row, required this.onTap});
  final _RouteRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            _markerFor(row),
            const SizedBox(width: 8),
            Expanded(child: Text(row.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              maxLines: 1, overflow: TextOverflow.ellipsis)),
            _badgeFor(row.state),
          ],
        ),
      ),
    );
  }

  static Widget _markerFor(_RouteRow r) {
    if (r.isLift) return Container(width: 16, height: 16, decoration: const BoxDecoration(color: SkiColors.orange, shape: BoxShape.circle));
    return switch (r.difficulty) {
      RunDifficulty.easy => PisteMarker.green(size: 16, glow: false),
      RunDifficulty.intermediate => PisteMarker.blue(size: 16, glow: false),
      RunDifficulty.difficult => PisteMarker.red(size: 16, glow: false),
      RunDifficulty.expert => PisteMarker.black(size: 16, glow: false),
      RunDifficulty.unknown => PisteMarker.black(size: 16, glow: false),
    };
  }

  static Widget _badgeFor(RouteOpenState state) => switch (state) {
    RouteOpenState.open => const StatusBadge.open(),
    RouteOpenState.expected => const StatusBadge.expected(),
    RouteOpenState.closed => const StatusBadge.closed(),
    RouteOpenState.unknown => const StatusBadge.unknown(),
  };
}

class _HighlightBanner extends StatelessWidget {
  const _HighlightBanner({required this.route, required this.onClose});
  final _RouteRow route;
  final VoidCallback onClose;

  Color _colorForDifficulty(RunDifficulty d, bool isLift) {
    if (isLift) return SkiColors.orange;
    return switch (d) {
      RunDifficulty.easy => SkiColors.green,
      RunDifficulty.intermediate => SkiColors.electric,
      RunDifficulty.difficult => SkiColors.red,
      RunDifficulty.expert => const Color(0xFF334155),
      RunDifficulty.unknown => const Color(0xFF475569),
    };
  }

  @override
  Widget build(BuildContext context) {
    final bg = _colorForDifficulty(route.difficulty, route.isLift);
    final fg = bg.computeLuminance() < 0.45 ? Colors.white : Colors.black;

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Material(
          elevation: 6, color: bg,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Expanded(child: Text(route.name, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 16))),
              IconButton(onPressed: onClose, icon: Icon(Icons.close, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────── Data types ─────────────

class _RouteRow {
  const _RouteRow({required this.name, required this.normalizedName, required this.isLift, required this.state, required this.difficulty});
  final String name, normalizedName;
  final bool isLift;
  final RouteOpenState state;
  final RunDifficulty difficulty;
}

class _RouteRowsResult {
  const _RouteRowsResult({required this.runRows, required this.liftRows});
  final List<_RouteRow> runRows;
  final List<_RouteRow> liftRows;
}

enum RouteOpenState { open, expected, closed, unknown }
