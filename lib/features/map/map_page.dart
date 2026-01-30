import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mountain_report.dart';
import '../../models/svg_overlay.dart';
import '../../services/svg_overlay_repository.dart';
import '../../state/mountain_report_controller.dart';
import '../../widgets/header_bar.dart';
import 'overlay_editor_page.dart';
import 'svg_overlay_painter.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  _RouteRow? _highlightedRoute;

  void _clearHighlight() => setState(() => _highlightedRoute = null);

  void _highlightRoute(_RouteRow row) => setState(() => _highlightedRoute = row);

  bool _looksLikeLiftName(String name) {
    final n = name.toLowerCase();
    if (n.contains('run')) return false;
    return n.contains('poma') ||
        n.contains('t-bar') ||
        n.contains('t bar') ||
        n.contains('funicular') ||
        n.contains('tow') ||
        n.contains('chair');
  }

  bool _testOpenForShape(SvgOverlayShape shape, Rect viewBox) {
    final midX = viewBox.left + (viewBox.width / 2);
    final bounds = shape.path.getBounds();
    return bounds.center.dx >= midX;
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
            IconButton(
              tooltip: 'Overlay editor (debug)',
              onPressed: () async {
                final overlays = await SvgOverlayRepository.instance.load();
                if (!context.mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OverlayEditorPage(
                      imageWidth: overlays.width,
                      imageHeight: overlays.height,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.edit),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: c.isLoading
                ? null
                : () {
                    // Also refresh overlay mapping (handy when tweaking/cropping map assets).
                    SvgOverlayRepository.instance.clearCache();
                    setState(() {});
                    c.refresh();
                  },
            icon: c.isLoading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxBottomPanelHeight = constraints.maxHeight * 0.42;
          return Stack(
            children: [
              DefaultTabController(
                length: 2,
                child: Column(
                  children: [
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      report == null
                          ? 'Loading latest mountain report…'
                          : 'Open runs: ${report.openRunsCount}/${report.runs.length} • Open lifts: ${report.openLiftsCount}/${report.lifts.length}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (c.error != null)
                    Tooltip(
                      message: c.error!,
                      child: const Icon(Icons.warning_amber_rounded),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: InteractiveViewer(
              minScale: 0.6,
              maxScale: 6,
              child: FutureBuilder<SvgOverlaySet>(
                future: SvgOverlayRepository.instance.load(),
                builder: (context, snap) {
                  final overlays = snap.data;
                  if (overlays == null) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final runStatuses = report?.runs ?? const [];
                  final liftStatuses = report?.lifts ?? const [];
                  // Keep correct aspect ratio without cropping:
                  // show the full map by default (can still zoom/pan via InteractiveViewer).
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return FittedBox(
                        fit: BoxFit.contain,
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: overlays.width,
                          height: overlays.height,
                          child: CustomPaint(
                            size: Size(overlays.width, overlays.height),
                            painter: SvgOverlayPainter(
                              overlaySet: overlays,
                              runStatuses: runStatuses,
                              liftStatuses: liftStatuses,
                              testHalfOpenEnabled: c.testHalfOpenEnabled,
                              highlightedNormalizedName: _highlightedRoute?.normalizedName,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          FutureBuilder<SvgOverlaySet>(
            future: SvgOverlayRepository.instance.load(),
            builder: (context, snap) {
              final overlays = snap.data;

              int openRuns = 0;
              int totalRuns = 0;
              int openLifts = 0;
              int totalLifts = 0;

              if (report != null) {
                openRuns = report.openRunsCount;
                totalRuns = report.runs.length;
                openLifts = report.openLiftsCount;
                totalLifts = report.lifts.length;
              } else if (overlays != null) {
                for (final s in overlays.shapes) {
                  if (s.isAnonymous) continue;
                  final isLift = _looksLikeLiftName(s.name);
                  final isOpen =
                      c.testHalfOpenEnabled ? _testOpenForShape(s, overlays.viewBox) : false;
                  if (isLift) {
                    totalLifts++;
                    if (isOpen) openLifts++;
                  } else {
                    totalRuns++;
                    if (isOpen) openRuns++;
                  }
                }
              }

              final cs = Theme.of(context).colorScheme;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    labelColor: cs.onSurface,
                    unselectedLabelColor: cs.onSurfaceVariant,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    tabs: [
                      Tab(
                        child: _StatTab(
                          icon: Icons.snowboarding,
                          label: 'Runs',
                          value: '$openRuns/$totalRuns',
                        ),
                      ),
                      Tab(
                        child: _StatTab(
                          icon: Icons.cable,
                          label: 'Lifts',
                          value: '$openLifts/$totalLifts',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          Flexible(
            fit: FlexFit.loose,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxBottomPanelHeight),
              child: FutureBuilder<SvgOverlaySet>(
                future: SvgOverlayRepository.instance.load(),
                builder: (context, snap) {
                  final overlays = snap.data;

                final runStatusByName = <String, RunStatus>{
                  if (report != null)
                    for (final r in report.runs) normalizeOverlayName(r.name): r,
                };
                final liftStatusByName = <String, LiftStatus>{
                  if (report != null)
                    for (final l in report.lifts) normalizeOverlayName(l.name): l,
                };

                // Build table rows primarily from the overlay, so the list exists
                // even if the report is still loading.
                final byNorm = <String, SvgOverlayShape>{};
                if (overlays != null) {
                  for (final s in overlays.shapes) {
                    if (s.isAnonymous) continue;
                    final existing = byNorm[s.normalizedName];
                    if (existing == null) {
                      byNorm[s.normalizedName] = s;
                      continue;
                    }

                    // Some overlays include multiple paths with the same label.
                    // Prefer the one that has a non-unknown difficulty hint so runs
                    // don’t end up incorrectly grouped as Unknown.
                    final exHint = existing.difficultyHint ?? RunDifficulty.unknown;
                    final newHint = s.difficultyHint ?? RunDifficulty.unknown;
                    if (exHint == RunDifficulty.unknown && newHint != RunDifficulty.unknown) {
                      byNorm[s.normalizedName] = s;
                    }
                  }
                }

                final runRows = <_RouteRow>[];
                final liftRows = <_RouteRow>[];

                for (final s in byNorm.values) {
                  final isLift = _looksLikeLiftName(s.name);
                  final RouteOpenState state;
                  if (isLift) {
                    final lift = liftStatusByName[s.normalizedName];
                    if (lift != null) {
                      state = switch (lift.status) {
                        LiftOperatingStatus.open => RouteOpenState.open,
                        LiftOperatingStatus.expected => RouteOpenState.expected,
                        LiftOperatingStatus.closed => RouteOpenState.closed,
                      };
                    } else if (overlays != null && c.testHalfOpenEnabled) {
                      state = _testOpenForShape(s, overlays.viewBox)
                          ? RouteOpenState.open
                          : RouteOpenState.closed;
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
                    } else if (overlays != null && c.testHalfOpenEnabled) {
                      state = _testOpenForShape(s, overlays.viewBox)
                          ? RouteOpenState.open
                          : RouteOpenState.closed;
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
                          // Many closed runs come through with difficulty=unknown; prefer the overlay hint.
                          if (d == RunDifficulty.unknown) return hinted;
                          return d;
                        }());

                  final row = _RouteRow(
                    name: s.name,
                    normalizedName: s.normalizedName,
                    state: state,
                    isLift: isLift,
                    difficulty: difficulty,
                  );
                  (isLift ? liftRows : runRows).add(row);
                }

                int sortKey(_RouteRow r) {
                  // open first, then expected, then unknown, then closed
                  return switch (r.state) {
                    RouteOpenState.open => 0,
                    RouteOpenState.expected => 1,
                    RouteOpenState.unknown => 2,
                    RouteOpenState.closed => 3,
                  };
                }

                runRows.sort((a, b) {
                  final c1 = sortKey(a).compareTo(sortKey(b));
                  if (c1 != 0) return c1;
                  return a.name.compareTo(b.name);
                });
                liftRows.sort((a, b) {
                  final c1 = sortKey(a).compareTo(sortKey(b));
                  if (c1 != 0) return c1;
                  return a.name.compareTo(b.name);
                });

                  final bg = Theme.of(context).colorScheme.surfaceContainerLowest;
                  return Container(
                    color: bg,
                    child: TabBarView(
                      children: [
                        _RunsByDifficulty(
                          rows: runRows,
                          onShowOnMap: _highlightRoute,
                          emptyLabel: overlays == null ? 'Loading overlay…' : 'No runs found in overlay.',
                        ),
                        _RoutesList(
                          emptyLabel: overlays == null ? 'Loading overlay…' : 'No lifts found in overlay.',
                          rows: liftRows,
                          onShowOnMap: _highlightRoute,
                          sortByDifficulty: false,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
                  ],
                ),
              ),
              _HighlightBanner(
                route: _highlightedRoute,
                onClose: _clearHighlight,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RouteRow {
  const _RouteRow({
    required this.name,
    required this.normalizedName,
    required this.isLift,
    required this.state,
    required this.difficulty,
  });

  final String name;
  final String normalizedName;
  final bool isLift;
  final RouteOpenState state;
  final RunDifficulty difficulty;
}

enum RouteOpenState { open, expected, closed, unknown }

class _RoutesList extends StatelessWidget {
  const _RoutesList({
    required this.rows,
    required this.onShowOnMap,
    required this.emptyLabel,
    this.shrinkWrap = false,
    this.sortByDifficulty = true,
  });

  final List<_RouteRow> rows;
  final void Function(_RouteRow row) onShowOnMap;
  final String emptyLabel;
  final bool shrinkWrap;
  final bool sortByDifficulty;

  int _difficultySortKey(RunDifficulty d) {
    return switch (d) {
      RunDifficulty.easy => 0,
      RunDifficulty.intermediate => 1,
      RunDifficulty.difficult => 2,
      RunDifficulty.expert => 3,
      RunDifficulty.unknown => 4,
    };
  }

  Color _accentForRow(_RouteRow r) {
    if (r.isLift) return const Color(0xFFFF7A00);
    return switch (r.difficulty) {
      RunDifficulty.easy => const Color(0xFF2E7D32),
      RunDifficulty.intermediate => const Color(0xFF1565C0),
      RunDifficulty.difficult => const Color(0xFFC62828),
      RunDifficulty.expert => const Color(0xFF111111),
      RunDifficulty.unknown => const Color(0xFF475569),
    };
  }

  int _stateSortKey(RouteOpenState s) {
    return switch (s) {
      RouteOpenState.open => 0,
      RouteOpenState.expected => 1,
      RouteOpenState.unknown => 2,
      RouteOpenState.closed => 3,
    };
  }

  ({Color bg, Color fg, Color border}) _statusPillStyle(BuildContext context, RouteOpenState state) {
    final brightness = Theme.of(context).brightness;
    final alpha = brightness == Brightness.dark ? 0.22 : 0.14;
    final Color base = switch (state) {
      RouteOpenState.open => const Color(0xFF2E7D32),
      RouteOpenState.expected => const Color(0xFFFF7A00),
      RouteOpenState.closed => const Color(0xFF6B7280),
      RouteOpenState.unknown => const Color(0xFF64748B),
    };
    return (
      bg: base.withValues(alpha: alpha),
      fg: base,
      border: base.withValues(alpha: brightness == Brightness.dark ? 0.45 : 0.35),
    );
  }

  String _statusLabel(RouteOpenState state) {
    return switch (state) {
      RouteOpenState.open => 'Open',
      RouteOpenState.expected => 'Expected',
      RouteOpenState.closed => 'Closed',
      RouteOpenState.unknown => '—',
    };
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      final cs = Theme.of(context).colorScheme;
      final tt = Theme.of(context).textTheme;
      return Center(
        child: Text(
          emptyLabel,
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final sorted = List<_RouteRow>.of(rows)
      ..sort((a, b) {
        if (sortByDifficulty) {
          // Sort by piste colour (difficulty), then open/closed, then name.
          final dc = _difficultySortKey(a.difficulty).compareTo(_difficultySortKey(b.difficulty));
          if (dc != 0) return dc;
        }
        final oc = _stateSortKey(a.state).compareTo(_stateSortKey(b.state));
        if (oc != 0) return oc;
        return a.name.compareTo(b.name);
      });

    Widget rowTile(_RouteRow r) {
      final accent = _accentForRow(r);
      final statusStyle = _statusPillStyle(context, r.state);

      return Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onShowOnMap(r),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusStyle.bg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: statusStyle.border),
                  ),
                  child: Text(
                    _statusLabel(r.state),
                    style: tt.labelMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: statusStyle.fg,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Show on map',
                  onPressed: () => onShowOnMap(r),
                  icon: const Icon(Icons.center_focus_strong_outlined),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // When embedded inside ExpansionTile, avoid nested scrollables. Let the
    // outer panel scroll instead.
    if (shrinkWrap) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (var i = 0; i < sorted.length; i++) ...[
              rowTile(sorted[i]),
              if (i != sorted.length - 1) const SizedBox(height: 8),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: sorted.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, i) => rowTile(sorted[i]),
    );
  }
}

class _StatTab extends StatelessWidget {
  const _StatTab({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final fg = cs.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: fg.withValues(alpha: 0.92)),
          const SizedBox(width: 8),
          Text(
            label,
            style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: fg),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w900, color: fg),
          ),
        ],
      ),
    );
  }
}

class _RunsByDifficulty extends StatelessWidget {
  const _RunsByDifficulty({
    required this.rows,
    required this.onShowOnMap,
    required this.emptyLabel,
  });

  final List<_RouteRow> rows;
  final void Function(_RouteRow row) onShowOnMap;
  final String emptyLabel;

  String _labelForDifficulty(RunDifficulty d) {
    return switch (d) {
      RunDifficulty.easy => 'Green',
      RunDifficulty.intermediate => 'Blue',
      RunDifficulty.difficult => 'Red',
      RunDifficulty.expert => 'Black',
      RunDifficulty.unknown => 'Unknown',
    };
  }

  Color _accentForDifficulty(RunDifficulty d) {
    return switch (d) {
      RunDifficulty.easy => const Color(0xFF2E7D32),
      RunDifficulty.intermediate => const Color(0xFF1565C0),
      RunDifficulty.difficult => const Color(0xFFC62828),
      RunDifficulty.expert => const Color(0xFF111111),
      RunDifficulty.unknown => const Color(0xFF475569),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      final cs = Theme.of(context).colorScheme;
      final tt = Theme.of(context).textTheme;
      return Center(
        child: Text(
          emptyLabel,
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final groups = <RunDifficulty, List<_RouteRow>>{
      RunDifficulty.easy: [],
      RunDifficulty.intermediate: [],
      RunDifficulty.difficult: [],
      RunDifficulty.expert: [],
      RunDifficulty.unknown: [],
    };

    for (final r in rows) {
      groups[r.difficulty]?.add(r);
    }

    final ordered = [
      RunDifficulty.easy,
      RunDifficulty.intermediate,
      RunDifficulty.difficult,
      RunDifficulty.expert,
      RunDifficulty.unknown,
    ];

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        for (final d in ordered)
          if ((groups[d] ?? const []).isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
                ),
                child: ExpansionTile(
                  // Default closed (per request)
                  initiallyExpanded: false,
                  tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  childrenPadding: const EdgeInsets.only(bottom: 10),
                  collapsedIconColor: cs.onSurfaceVariant,
                  iconColor: cs.onSurfaceVariant,
                  title: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _accentForDifficulty(d),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _labelForDifficulty(d),
                          style: tt.titleSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _CountPill(
                        open: (groups[d] ?? const []).where((r) => r.state == RouteOpenState.open).length,
                        total: (groups[d] ?? const []).length,
                      ),
                    ],
                  ),
                  children: [
                    _RoutesList(
                      emptyLabel: emptyLabel,
                      rows: groups[d] ?? const [],
                      onShowOnMap: onShowOnMap,
                      shrinkWrap: true,
                      sortByDifficulty: false,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 6),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.open, required this.total});

  final int open;
  final int total;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Text(
        '$open/$total',
        style: tt.labelMedium?.copyWith(fontWeight: FontWeight.w900, color: cs.onSurface),
      ),
    );
  }
}

class _HighlightBanner extends StatelessWidget {
  const _HighlightBanner({required this.route, required this.onClose});

  final _RouteRow? route;
  final VoidCallback onClose;

  Color _colorForDifficulty(RunDifficulty d, bool isLift) {
    if (isLift) return const Color(0xFFFF7A00);
    return switch (d) {
      RunDifficulty.easy => const Color(0xFF2E7D32),
      RunDifficulty.intermediate => const Color(0xFF1565C0),
      RunDifficulty.difficult => const Color(0xFFC62828),
      RunDifficulty.expert => const Color(0xFF111111),
      RunDifficulty.unknown => const Color(0xFF475569),
    };
  }

  @override
  Widget build(BuildContext context) {
    final r = route;
    final show = r != null;

    final bg = r == null ? Colors.transparent : _colorForDifficulty(r.difficulty, r.isLift);
    final isDark = show ? bg.computeLuminance() < 0.45 : true;
    final fg = isDark ? Colors.white : Colors.black;

    final status = r == null
        ? ''
        : switch (r.state) {
            RouteOpenState.open => 'Status: Open',
            RouteOpenState.expected => 'Status: Expected',
            RouteOpenState.closed => 'Status: Closed',
            RouteOpenState.unknown => 'Status: —',
          };

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          offset: show ? Offset.zero : const Offset(0, -1.2),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: show ? 1 : 0,
            child: Material(
              elevation: 6,
              color: bg,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg.withValues(alpha: 0.92),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: onClose,
                        icon: Icon(Icons.close, color: fg),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

