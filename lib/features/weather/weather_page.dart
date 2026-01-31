import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/met_office_forecast.dart';
import '../../services/met_office_weather_service.dart';
import '../../widgets/header_bar.dart';
import '../../utils/open_external_url.dart';

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  static const _snowGatesUrl = 'https://www.traffic.gov.scot/traffic-information/snowgates';

  final _service = MetOfficeWeatherService();
  late Future<MetOfficeForecastBundle> _forecastFuture;

  @override
  void initState() {
    super.initState();
    _forecastFuture = _service.fetchBundle();
  }

  @override
  void reassemble() {
    super.reassemble();
    // Ensure hot reload picks up the latest future type.
    _forecastFuture = _service.fetchBundle();
  }

  void _reloadForecast() {
    setState(() {
      _forecastFuture = _service.fetchBundle();
    });
  }

  WebViewController _buildController({
    required Uri uri,
    String? injectJsOnStart,
    String? injectJsOnFinish,
  }) {
    final controller = WebViewController();
    controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) async {
          if (injectJsOnStart == null) return;
          try {
            await controller.runJavaScript(injectJsOnStart);
          } catch (_) {
            // Ignore JS injection errors; page still renders.
          }
        },
        onPageFinished: (url) async {
          if (injectJsOnFinish == null) return;
          try {
            await controller.runJavaScript(injectJsOnFinish);
          } catch (_) {
            // Ignore JS injection errors; page still renders.
          }
        },
      ),
    );
    controller.loadRequest(uri);
    return controller;
  }

  WebViewWidget _webView(WebViewController controller) {
    // Ensure the WebView wins vertical drag gestures (especially on iOS and
    // inside TabBarView). We disable swipe-to-change-tabs below so the WebView
    // can claim gestures without breaking navigation.
    final gestureRecognizers = kIsWeb
        ? const <Factory<OneSequenceGestureRecognizer>>{}
        : <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
          };

    return WebViewWidget(
      controller: controller,
      gestureRecognizers: gestureRecognizers,
    );
  }

  Widget _linkFallback(BuildContext context) {
    Future<void> open(String url) async {
      final uri = Uri.parse(url);
      final ok = await openExternalUrl(uri);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    }

    return Scaffold(
      appBar: const HeaderBar(title: 'Weather'),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'This platform does not support in-app WebView. '
                'Open the forecasts in your browser instead.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => open(_snowGatesUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open SnowGates'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Flutter Web: webview_flutter registers via an <iframe>, but controller APIs
    // like setJavaScriptMode are not implemented on web, so use link fallback.
    if (kIsWeb) return _linkFallback(context);

    // In widget tests, WebViewPlatform is not set; show link fallback.
    if (WebViewPlatform.instance == null) return _linkFallback(context);

    final snowController = _buildController(uri: Uri.parse(_snowGatesUrl));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const HeaderBar(
          title: 'Weather',
          bottom: TabBar(
            tabs: [
              Tab(text: 'Weather'),
              Tab(text: 'Snow Gates'),
            ],
          ),
        ),
        body: TabBarView(
          // Let users switch tabs via tapping the TabBar (not swipe),
          // so vertical scrolling always goes to the embedded page.
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _MetOfficeForecastTab(
              future: _forecastFuture,
              onRetry: _reloadForecast,
            ),
            _webView(snowController),
          ],
        ),
      ),
    );
  }
}

class _MetOfficeForecastTab extends StatelessWidget {
  const _MetOfficeForecastTab({required this.future, required this.onRetry});

  final Future<MetOfficeForecastBundle> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MetOfficeForecastBundle>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError || !snap.hasData) {
          return _ErrorState(
            message: snap.error?.toString() ?? 'Could not load forecast.',
            onRetry: onRetry,
          );
        }

        return _ForecastView(bundle: snap.data!);
      },
    );
  }
}

class _ForecastView extends StatefulWidget {
  const _ForecastView({required this.bundle});

  final MetOfficeForecastBundle bundle;

  @override
  State<_ForecastView> createState() => _ForecastViewState();
}

class _ForecastViewState extends State<_ForecastView> {
  int _selectedDayIndex = 0;

  @override
  Widget build(BuildContext context) {
    final hourly = widget.bundle.hourly.timeSeries;
    final daily = _filterDaily(widget.bundle.daily.timeSeries);
    final current = _closestStep(hourly);
    final summary = _nextHourStep(hourly);
    final dayBuckets = _buildDayBuckets(hourly, daily);
    if (_selectedDayIndex >= dayBuckets.length) {
      _selectedDayIndex = 0;
    }
    final selected = dayBuckets.isEmpty ? null : dayBuckets[_selectedDayIndex];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _SummaryHeader(
          location: widget.bundle.hourly.locationName ?? 'Glencoe Mountain',
          step: summary ?? current,
        ),
        const SizedBox(height: 12),
        _SectionTitle(title: 'Daily'),
        const SizedBox(height: 8),
        _DailyScroller(
          steps: daily.take(7).toList(),
          selectedIndex: _selectedDayIndex,
          onSelected: (idx) => setState(() => _selectedDayIndex = idx),
        ),
        const SizedBox(height: 12),
        _SectionTitle(title: 'Hourly'),
        const SizedBox(height: 8),
        if (selected != null)
          if (selected.hourly.isEmpty)
            const _HourlyUnavailable()
          else if (selected.showAmPm)
            _HourlyAmPmScroller(day: selected)
          else
            _HourlyScroller(steps: selected.hourly.take(24).toList())
        else
          _HourlyScroller(steps: const []),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'Provided by the Met Office',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  List<MetOfficeTimeStep> _filterDaily(List<MetOfficeTimeStep> daily) {
    if (daily.isEmpty) return daily;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final filtered = daily.where((step) {
      final local = step.time.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      return !day.isBefore(today);
    }).toList();
    return filtered.isEmpty ? daily : filtered;
  }

  MetOfficeTimeStep? _closestStep(List<MetOfficeTimeStep> steps) {
    if (steps.isEmpty) return null;
    final now = DateTime.now().toUtc();
    MetOfficeTimeStep best = steps.first;
    var bestDelta = (best.time.difference(now)).abs();
    for (final s in steps.skip(1)) {
      final delta = (s.time.difference(now)).abs();
      if (delta < bestDelta) {
        best = s;
        bestDelta = delta;
      }
    }
    return best;
  }

  MetOfficeTimeStep? _nextHourStep(List<MetOfficeTimeStep> steps) {
    if (steps.isEmpty) return null;
    final now = DateTime.now().toUtc();
    final upcoming = steps.where((s) => s.time.isAfter(now)).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    return upcoming.isNotEmpty ? upcoming.first : steps.first;
  }

  List<_DayBucket> _buildDayBuckets(
    List<MetOfficeTimeStep> hourly,
    List<MetOfficeTimeStep> daily,
  ) {
    final byDay = <DateTime, List<MetOfficeTimeStep>>{};
    for (final step in hourly) {
      final local = step.time.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      byDay.putIfAbsent(day, () => []).add(step);
    }
    final orderedDays = daily
        .map((d) {
          final local = d.time.toLocal();
          return DateTime(local.year, local.month, local.day);
        })
        .toList();

    return [
      for (var i = 0; i < orderedDays.length; i++)
        _DayBucket(
          date: orderedDays[i],
          hourly: () {
            final items = List<MetOfficeTimeStep>.from(byDay[orderedDays[i]] ?? const []);
            items.sort((a, b) => a.time.compareTo(b.time));
            return items;
          }(),
          daily: daily[i],
          showAmPm: i >= 3,
        ),
    ];
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.location, required this.step});

  final String location;
  final MetOfficeTimeStep? step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final temp = MetOfficeWeatherService.formatTemp(step?.temperatureC);
    final feels = MetOfficeWeatherService.formatTemp(step?.feelsLikeC);
    final gust = MetOfficeWeatherService.formatWind(step?.windGustMph ?? step?.windSpeedMph);
    final windDir = MetOfficeWeatherService.windDirectionLabel(step?.windDirectionDeg);
    final precip = MetOfficeWeatherService.formatProbability(step?.precipProbability);
    final precipIcon = step == null ? Icons.water_drop : (_precipIcon(step!) ?? Icons.water_drop);
    final freezing = MetOfficeWeatherService.freezingLevelMeters(
      tempC: step?.temperatureC,
      rhPercent: step?.relativeHumidity,
    );
    final lowConfidence = MetOfficeWeatherService.lowConfidence(
      tempC: step?.temperatureC,
      dewPointC: step?.dewPointC,
      weatherType: step?.weatherType,
    );

    return Container(
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(location, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('NEXT HOUR', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    Text(temp, style: tt.displaySmall?.copyWith(color: cs.onSurface)),
                    if (step?.weatherSummary != null)
                      Text(
                        step!.weatherSummary!,
                        style: tt.titleMedium?.copyWith(color: cs.onSurface),
                      ),
                    if (freezing != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'Freezing level: $freezing m',
                            style: tt.bodyMedium?.copyWith(color: cs.onSurface),
                          ),
                          if (lowConfidence) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: cs.error.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: cs.error.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                'LOW',
                                style:
                                    tt.labelSmall?.copyWith(color: cs.error, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (step != null)
                Icon(
                  _weatherIcon(step!, isDaily: false),
                  size: 48,
                  color: cs.primary,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Pill(icon: Icons.thermostat, label: 'Feels like $feels'),
              _Pill(icon: precipIcon, label: 'Precipitation $precip'),
              _Pill(icon: Icons.air, label: 'Max gust $gust $windDir'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, this.trailing});

  final IconData icon;
  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(label, style: tt.labelMedium?.copyWith(color: cs.onSurface)),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: cs.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: cs.error.withValues(alpha: 0.4)),
              ),
              child: Text(
                trailing!,
                style: tt.labelSmall?.copyWith(color: cs.error, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Text(title, style: tt.titleSmall?.copyWith(color: cs.onSurface));
  }
}

class _HourlyScroller extends StatelessWidget {
  const _HourlyScroller({required this.steps});

  final List<MetOfficeTimeStep> steps;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: steps.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final step = steps[i];
          final precipIcon = _precipIcon(step);
          final local = step.time.toLocal();
          final hh = local.hour.toString().padLeft(2, '0');
          final mm = local.minute.toString().padLeft(2, '0');
          return _ForecastTile(
            title: '$hh:$mm',
            icon: _weatherIcon(step, isDaily: false),
            main: MetOfficeWeatherService.formatTemp(step.temperatureC),
            sub: 'Feels ${MetOfficeWeatherService.formatTemp(step.feelsLikeC)}',
            footerLeft: MetOfficeWeatherService.formatProbability(step.precipProbability),
            footerRight:
                '${MetOfficeWeatherService.formatWind(step.windSpeedMph)} ${MetOfficeWeatherService.windDirectionLabel(step.windDirectionDeg)}',
            highlight: cs.primary.withValues(alpha: 0.12),
            overlayIcon: precipIcon,
          );
        },
      ),
    );
  }
}

class _DailyScroller extends StatelessWidget {
  const _DailyScroller({
    required this.steps,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<MetOfficeTimeStep> steps;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: steps.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final step = steps[i];
          final local = step.time.toLocal();
          final day = _dayLabel(local);
          final selected = i == selectedIndex;
          return GestureDetector(
            onTap: () => onSelected(i),
            child: _ForecastTile(
              title: day,
              icon: _weatherIcon(step, isDaily: true),
              main: _dailyTemp(step),
              sub: step.weatherSummary ?? '—',
              footerLeft: MetOfficeWeatherService.formatProbability(step.precipProbability),
              footerRight: MetOfficeWeatherService.formatWind(step.windSpeedMph),
              highlight: selected
                  ? cs.primary.withValues(alpha: 0.20)
                  : cs.secondary.withValues(alpha: 0.12),
              overlayIcon: _precipIcon(step),
              selected: selected,
            ),
          );
        },
      ),
    );
  }

  String _dailyTemp(MetOfficeTimeStep step) {
    final max = step.maxTempC ?? step.temperatureC;
    final min = step.minTempC;
    final maxLabel = MetOfficeWeatherService.formatTemp(max);
    if (min == null) return maxLabel;
    final minLabel = MetOfficeWeatherService.formatTemp(min);
    return '$maxLabel / $minLabel';
  }
}

class _DayBucket {
  const _DayBucket({
    required this.date,
    required this.hourly,
    required this.daily,
    required this.showAmPm,
  });

  final DateTime date;
  final List<MetOfficeTimeStep> hourly;
  final MetOfficeTimeStep? daily;
  final bool showAmPm;
}

class _HourlyAmPmScroller extends StatelessWidget {
  const _HourlyAmPmScroller({required this.day});

  final _DayBucket day;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final am = _closestHour(day.hourly, 9);
    final pm = _closestHour(day.hourly, 15);
    if (am == null && pm == null) {
      return const _HourlyUnavailable();
    }
    return SizedBox(
      height: 170,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (am != null)
            _ForecastTile(
              title: 'AM',
              icon: _weatherIcon(am, isDaily: false),
              main: MetOfficeWeatherService.formatTemp(am.temperatureC),
              sub: 'Feels ${MetOfficeWeatherService.formatTemp(am.feelsLikeC)}',
              footerLeft: MetOfficeWeatherService.formatProbability(am.precipProbability),
              footerRight:
                  '${MetOfficeWeatherService.formatWind(am.windSpeedMph)} ${MetOfficeWeatherService.windDirectionLabel(am.windDirectionDeg)}',
              highlight: cs.primary.withValues(alpha: 0.12),
              overlayIcon: _precipIcon(am),
            ),
          if (am != null && pm != null) const SizedBox(width: 10),
          if (pm != null)
            _ForecastTile(
              title: 'PM',
              icon: _weatherIcon(pm, isDaily: false),
              main: MetOfficeWeatherService.formatTemp(pm.temperatureC),
              sub: 'Feels ${MetOfficeWeatherService.formatTemp(pm.feelsLikeC)}',
              footerLeft: MetOfficeWeatherService.formatProbability(pm.precipProbability),
              footerRight:
                  '${MetOfficeWeatherService.formatWind(pm.windSpeedMph)} ${MetOfficeWeatherService.windDirectionLabel(pm.windDirectionDeg)}',
              highlight: cs.secondary.withValues(alpha: 0.12),
              overlayIcon: _precipIcon(pm),
            ),
        ],
      ),
    );
  }

  MetOfficeTimeStep? _closestHour(List<MetOfficeTimeStep> steps, int targetHour) {
    MetOfficeTimeStep? best;
    var bestDelta = 999;
    for (final step in steps) {
      final local = step.time.toLocal();
      final delta = (local.hour - targetHour).abs();
      if (best == null || delta < bestDelta) {
        best = step;
        bestDelta = delta;
      }
    }
    return best;
  }
}

class _ForecastTile extends StatelessWidget {
  const _ForecastTile({
    required this.title,
    required this.icon,
    required this.main,
    required this.sub,
    required this.highlight,
    required this.footerLeft,
    required this.footerRight,
    required this.overlayIcon,
    this.selected = false,
  });

  final String title;
  final IconData icon;
  final String main;
  final String sub;
  final Color highlight;
  final String footerLeft;
  final String footerRight;
  final IconData? overlayIcon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final left = footerLeft == '—' ? '' : footerLeft;
    final right = footerRight == '—' ? '' : footerRight;
    final showFooter = left.isNotEmpty || right.isNotEmpty;
    return Container(
      width: 110,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected
              ? cs.primary.withValues(alpha: 0.7)
              : cs.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: highlight,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(title, style: tt.labelMedium?.copyWith(color: cs.onSurface)),
          ),
          const SizedBox(height: 10),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(icon, size: 26, color: cs.primary),
              if (overlayIcon != null)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Icon(overlayIcon, size: 14, color: cs.primary),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(main, style: tt.titleSmall?.copyWith(color: cs.onSurface)),
          const SizedBox(height: 4),
          Text(sub, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const Spacer(),
          if (showFooter)
            Row(
              children: [
                if (left.isNotEmpty)
                  Text(left, style: tt.bodySmall?.copyWith(color: cs.primary)),
                const Spacer(),
                if (right.isNotEmpty)
                  Text(right, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off, size: 36, color: cs.onSurfaceVariant),
                const SizedBox(height: 12),
                Text(
                  'Could not load Met Office forecast.',
                  style: tt.titleSmall?.copyWith(color: cs.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _weekdayLabel(int weekday) {
  return switch (weekday) {
    1 => 'Mon',
    2 => 'Tue',
    3 => 'Wed',
    4 => 'Thu',
    5 => 'Fri',
    6 => 'Sat',
    _ => 'Sun',
  };
}

String _dayLabel(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  if (target == today) return 'Today';
  if (target == today.add(const Duration(days: 1))) return 'Tomorrow';
  return _weekdayLabel(target.weekday);
}

class _HourlyUnavailable extends StatelessWidget {
  const _HourlyUnavailable();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      height: 170,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Text(
        'Hourly forecast not available',
        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
      ),
    );
  }
}

IconData? _precipIcon(MetOfficeTimeStep step) {
  final code = step.weatherType ?? -1;
  final isSnow = code == 16 ||
      code == 17 ||
      code == 18 ||
      code == 22 ||
      code == 23 ||
      code == 24 ||
      code == 25 ||
      code == 26 ||
      code == 27;
  final isRain = code == 9 ||
      code == 10 ||
      code == 11 ||
      code == 12 ||
      code == 13 ||
      code == 14 ||
      code == 15 ||
      code == 19 ||
      code == 20 ||
      code == 21;
  final precipProbability = step.precipProbability ?? 0;
  if (isSnow) return Icons.ac_unit;
  if (isRain) return Icons.water_drop;
  if (precipProbability >= 20) return Icons.water_drop;
  return null;
}

IconData _weatherIcon(MetOfficeTimeStep step, {required bool isDaily}) {
  final code = step.weatherType ?? -1;
  final hour = step.time.toLocal().hour;
  final isNight = !isDaily && (hour < 6 || hour >= 20);
  return switch (code) {
    0 => Icons.nights_stay,
    1 => Icons.wb_sunny,
    2 => isDaily
        ? Icons.wb_cloudy
        : (isNight ? Icons.nights_stay_outlined : Icons.wb_sunny),
    3 => Icons.nights_stay_outlined,
    5 || 6 => Icons.blur_on,
    7 => isDaily ? Icons.wb_cloudy : Icons.cloud,
    8 => isDaily ? Icons.wb_cloudy : Icons.cloud_queue,
    9 || 10 || 11 || 12 => Icons.grain,
    13 || 14 || 15 => Icons.umbrella,
    16 || 17 || 18 => Icons.cloudy_snowing,
    19 || 20 || 21 => Icons.cloudy_snowing,
    22 || 23 || 24 => Icons.cloudy_snowing,
    25 || 26 || 27 => Icons.cloudy_snowing,
    28 || 29 || 30 => Icons.thunderstorm,
    _ => isNight ? Icons.nights_stay : Icons.wb_cloudy,
  };
}

// Prevent "fullscreen takeover" overlays (best-effort).
// This runs early, before the page fully finishes loading.
const _blockFullscreenAndAdsJs = r"""
(function () {
  try {
    // Block fullscreen APIs commonly used by interstitial ads.
    var block = function () { return Promise.reject('fullscreen blocked'); };
    if (Element && Element.prototype) {
      Element.prototype.requestFullscreen = block;
      Element.prototype.webkitRequestFullscreen = block;
      Element.prototype.mozRequestFullScreen = block;
      Element.prototype.msRequestFullscreen = block;
    }
    if (document) {
      document.exitFullscreen = function () {};
      document.webkitExitFullscreen = function () {};
      document.mozCancelFullScreen = function () {};
      document.msExitFullscreen = function () {};
    }
  } catch (_) {}

  try {
    // Pre-install an "ad hiding" stylesheet; if the page later injects ad nodes,
    // they get hidden immediately.
    var css = [
      '[id*="ad"], [class*="ad"], [class*="ads"], [id*="ads"],',
      '.ads, .ad, .advert, .advertisement, .ad-container, .ad-wrapper,',
      '.modal, .overlay, .popup, .interstitial, .takeover, .lightbox,',
      'iframe[src*="doubleclick"], iframe[src*="googlesyndication"],',
      'iframe[id*="google_ads"], iframe[class*="google_ads"]',
      '{ display: none !important; visibility: hidden !important; }',
      // If anything tries to pin itself over the whole page, kill it.
      'body { overflow: auto !important; }',
    ].join(' ');
    var style = document.getElementById('__cg_adblock_style__');
    if (!style) {
      style = document.createElement('style');
      style.id = '__cg_adblock_style__';
      style.type = 'text/css';
      style.appendChild(document.createTextNode(css));
      (document.head || document.documentElement).appendChild(style);
    }
  } catch (_) {}
})();
""";

// Tries for a few seconds to find .forecast-content, then replaces the document
// with it, removing ad/overlay nodes and scripts so they can’t take over.
const _trimAndScrubForecastContentJs = r"""
(function () {
  function removeAll(root, selectors) {
    try {
      for (var i = 0; i < selectors.length; i++) {
        var sel = selectors[i];
        var nodes = root.querySelectorAll(sel);
        for (var j = 0; j < nodes.length; j++) {
          if (nodes[j] && nodes[j].remove) nodes[j].remove();
        }
      }
    } catch (_) {}
  }

  var killSelectors = [
    'script',
    'iframe',
    '[id*="ad"]',
    '[class*="ad"]',
    '[class*="ads"]',
    '[id*="ads"]',
    '.ads',
    '.advert',
    '.advertisement',
    '.ad-container',
    '.ad-wrapper',
    '.modal',
    '.overlay',
    '.popup',
    '.interstitial',
    '.takeover',
    '.lightbox',
  ];

  function attempt(triesLeft) {
    var el = document.querySelector('.forecast-content');
    if (!el) {
      if (triesLeft <= 0) return;
      setTimeout(function () { attempt(triesLeft - 1); }, 400);
      return;
    }

    // Clone to avoid removing it while iterating existing nodes.
    var clone = el.cloneNode(true);
    removeAll(clone, killSelectors);

    document.documentElement.style.background = 'white';
    document.body.innerHTML = '';
    document.body.style.margin = '0';
    document.body.style.padding = '0';
    document.body.appendChild(clone);

    // Keep scrubbing for a few seconds in case late JS manages to inject
    // overlays even after the trim.
    var start = Date.now();
    var tick = function () {
      if (Date.now() - start > 8000) return;
      try {
        removeAll(document, killSelectors);
        // Also remove any full-screen fixed overlays with huge z-index.
        var all = document.querySelectorAll('*');
        for (var i = 0; i < all.length; i++) {
          var n = all[i];
          if (!n || !n.style) continue;
          var pos = window.getComputedStyle(n).position;
          if (pos !== 'fixed') continue;
          var z = parseInt(window.getComputedStyle(n).zIndex || '0', 10);
          if (z > 999) {
            n.remove();
          }
        }
      } catch (_) {}
      setTimeout(tick, 500);
    };
    tick();
  }
  attempt(15);
})();
""";

