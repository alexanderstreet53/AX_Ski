import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../models/met_office_forecast.dart';
import '../../services/met_office_weather_service.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/header_bar.dart';

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  final _service = MetOfficeWeatherService();
  static const _points = <_AxWeatherPoint>[
    _AxWeatherPoint(label: 'Plateau de Bonascre', latitude: 42.7200, longitude: 1.8100, elevationM: 1400),
    _AxWeatherPoint(label: 'Ax-les-Thermes', latitude: 42.7197, longitude: 1.8386, elevationM: 720),
    _AxWeatherPoint(label: 'Couillade de Llebres', latitude: 42.7350, longitude: 1.7950, elevationM: 2305),
  ];

  _AxWeatherPoint _selectedPoint = _points.first;
  late Future<MetOfficeForecastBundle> _forecastFuture;

  @override
  void initState() { super.initState(); _forecastFuture = _fetch(); }

  @override
  void reassemble() { super.reassemble(); _forecastFuture = _fetch(); }

  void _reload() => setState(() => _forecastFuture = _fetch());

  Future<MetOfficeForecastBundle> _fetch() =>
      _service.fetchBundle(latitude: _selectedPoint.latitude, longitude: _selectedPoint.longitude);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HeaderBar(
        title: 'Weather',
        actions: [
          PopupMenuButton<_AxWeatherPoint>(
            tooltip: 'Location',
            initialValue: _selectedPoint,
            onSelected: (p) { setState(() { _selectedPoint = p; _forecastFuture = _fetch(); }); },
            color: SkiColors.bg2,
            itemBuilder: (_) => [
              for (final p in _points) PopupMenuItem(value: p,
                child: Text(p.label, style: const TextStyle(color: Colors.white))),
            ],
            icon: const Icon(Icons.place_outlined, color: SkiColors.text2),
          ),
          HeaderActionButton(tooltip: 'Refresh', icon: Icons.refresh, onPressed: _reload),
        ],
      ),
      body: FutureBuilder<MetOfficeForecastBundle>(
        future: _forecastFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: SkiColors.violet));
          }
          if (snap.hasError || !snap.hasData) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, size: 36, color: SkiColors.text3),
              const SizedBox(height: 12),
              const Text('Could not load forecast.', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _reload, icon: const Icon(Icons.refresh), label: const Text('Retry')),
            ]));
          }
          return _WidgetDashboard(
            bundle: snap.data!,
            pointLabel: _selectedPoint.label,
            elevationM: _selectedPoint.elevationM.toDouble(),
          );
        },
      ),
    );
  }
}

// ───────────── Widget Dashboard ─────────────

class _WidgetDashboard extends StatelessWidget {
  const _WidgetDashboard({required this.bundle, required this.pointLabel, required this.elevationM});
  final MetOfficeForecastBundle bundle;
  final String pointLabel;
  final double elevationM;

  @override
  Widget build(BuildContext context) {
    final hourly = bundle.hourly.timeSeries;
    final daily = _filterDaily(bundle.daily.timeSeries);
    final now = _nextHour(hourly);
    final adjustedTemp = _adjTemp(now?.temperatureC, elevationM);
    final adjustedFeels = _adjTemp(now?.feelsLikeC, elevationM);
    final freezing = MetOfficeWeatherService.freezingLevelMeters(
      tempC: adjustedTemp, rhPercent: now?.relativeHumidity, stationElevationM: elevationM);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Temperature widget
        GlassCard(
          child: Column(children: [
            _WidgetLabel(color: SkiColors.ice, text: 'Temperature • ${_selectedPoint()} ${elevationM.round()}m'),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                MetOfficeWeatherService.formatTemp(adjustedTemp),
                style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w900, letterSpacing: -3, height: 1),
              ),
              const SizedBox(width: 12),
              Expanded(child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(now?.weatherSummary ?? '—', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.8))),
                  const SizedBox(height: 2),
                  Text(
                    'Feels ${MetOfficeWeatherService.formatTemp(adjustedFeels)}${freezing != null ? ' • ❄ ${freezing}m' : ''}',
                    style: const TextStyle(fontSize: 12, color: SkiColors.text3),
                  ),
                ]),
              )),
              if (now != null) Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Icon(_weatherIcon(now, isDaily: false), size: 40, color: SkiColors.ice),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 10),

        // Hourly widget
        GlassCard(
          child: Column(children: [
            const _WidgetLabel(color: SkiColors.violet, text: 'Hourly'),
            const SizedBox(height: 10),
            SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: hourly.take(12).length,
                separatorBuilder: (_, __) => const SizedBox(width: 2),
                itemBuilder: (context, i) {
                  final step = hourly[i];
                  final local = step.time.toLocal();
                  final isNow = i == 0;
                  final precip = (step.precipProbability ?? 0) / 100;

                  return Container(
                    width: 50,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: isNow ? SkiColors.violet.withValues(alpha: 0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: isNow ? Border.all(color: SkiColors.violet.withValues(alpha: 0.12)) : null,
                    ),
                    child: Column(children: [
                      Text(isNow ? 'Now' : '${local.hour}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: SkiColors.text3)),
                      const SizedBox(height: 4),
                      Icon(_weatherIcon(step, isDaily: false), size: 16, color: SkiColors.ice),
                      const SizedBox(height: 2),
                      Text(MetOfficeWeatherService.formatTemp(_adjTemp(step.temperatureC, elevationM)),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      // Precip bar
                      Container(
                        width: 3, height: 20,
                        decoration: BoxDecoration(color: SkiColors.ice.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(2)),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: precip.clamp(0, 1),
                            child: Container(decoration: BoxDecoration(color: SkiColors.ice, borderRadius: BorderRadius.circular(2))),
                          ),
                        ),
                      ),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),

        // Wind widget
        GlassCard(
          child: Column(children: [
            const _WidgetLabel(color: SkiColors.red, text: 'Wind'),
            const SizedBox(height: 10),
            Row(children: [
              // Compass
              SizedBox(
                width: 76, height: 76,
                child: CustomPaint(
                  painter: _CompassPainter(direction: now?.windDirectionDeg?.toDouble() ?? 0),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: Column(children: [
                _WindRow(label: 'Speed', value: MetOfficeWeatherService.formatWind(now?.windSpeedMph)),
                _WindRow(label: 'Gusts', value: MetOfficeWeatherService.formatWind(now?.windGustMph ?? now?.windSpeedMph)),
                _WindRow(label: 'Direction', value: MetOfficeWeatherService.windDirectionLabel(now?.windDirectionDeg)),
              ])),
            ]),
          ]),
        ),
        const SizedBox(height: 10),

        // 7-day snow widget
        GlassCard(
          child: Column(children: [
            const _WidgetLabel(color: SkiColors.ice, text: 'Daily Forecast'),
            const SizedBox(height: 10),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: daily.take(7).length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final step = daily[i];
                  final local = step.time.toLocal();
                  final day = _dayLabel(local);
                  final maxT = _adjTemp(step.maxTempC ?? step.temperatureC, elevationM);

                  return Container(
                    width: 80, padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: i == 0 ? SkiColors.violet.withValues(alpha: 0.08) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: i == 0 ? SkiColors.violet.withValues(alpha: 0.15) : SkiColors.glassBorder),
                    ),
                    child: Column(children: [
                      Text(day, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: i == 0 ? SkiColors.violet : SkiColors.text3)),
                      const SizedBox(height: 4),
                      Icon(_weatherIcon(step, isDaily: true), size: 20, color: SkiColors.ice),
                      const SizedBox(height: 4),
                      Text(MetOfficeWeatherService.formatTemp(maxT), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                      const Spacer(),
                      Text(MetOfficeWeatherService.formatProbability(step.precipProbability),
                        style: const TextStyle(fontSize: 10, color: SkiColors.violet, fontWeight: FontWeight.w700)),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),

        Center(child: Text('Provided by the Met Office', style: TextStyle(fontSize: 11, color: SkiColors.text3))),
        const SizedBox(height: 12),
      ],
    );
  }

  String _selectedPoint() => pointLabel.split(' ').first;

  List<MetOfficeTimeStep> _filterDaily(List<MetOfficeTimeStep> daily) {
    if (daily.isEmpty) return daily;
    final today = DateTime.now(); final td = DateTime(today.year, today.month, today.day);
    final f = daily.where((s) { final l = s.time.toLocal(); return !DateTime(l.year, l.month, l.day).isBefore(td); }).toList();
    return f.isEmpty ? daily : f;
  }

  MetOfficeTimeStep? _nextHour(List<MetOfficeTimeStep> steps) {
    if (steps.isEmpty) return null;
    final now = DateTime.now().toUtc();
    final upcoming = steps.where((s) => s.time.isAfter(now)).toList()..sort((a, b) => a.time.compareTo(b.time));
    return upcoming.isNotEmpty ? upcoming.first : steps.first;
  }
}

// ───────────── Shared helpers ─────────────

const double _refElev = 720.0;
const double _lapseRate = 0.006;
double? _adjTemp(double? tempC, double targetElev) {
  if (tempC == null) return null;
  return tempC - ((targetElev - _refElev) * _lapseRate);
}

class _WidgetLabel extends StatelessWidget {
  const _WidgetLabel({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(width: 5, height: 5, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 6),
      Text(text.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: SkiColors.text3, letterSpacing: 1)),
    ]);
  }
}

class _WindRow extends StatelessWidget {
  const _WindRow({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: SkiColors.text3, fontWeight: FontWeight.w600)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({required this.direction});
  final double direction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Circle
    canvas.drawCircle(center, radius, Paint()
      ..color = Colors.white.withValues(alpha: 0.02)..style = PaintingStyle.fill);
    canvas.drawCircle(center, radius, Paint()
      ..color = Colors.white.withValues(alpha: 0.05)..style = PaintingStyle.stroke..strokeWidth = 2);

    // Arrow
    final angle = (direction - 90) * math.pi / 180;
    final tip = Offset(center.dx + math.cos(angle) * (radius - 10), center.dy + math.sin(angle) * (radius - 10));
    canvas.drawLine(center, tip, Paint()..color = SkiColors.red..strokeWidth = 3..strokeCap = StrokeCap.round);

    // N label
    final textPainter = TextPainter(
      text: const TextSpan(text: 'N', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: SkiColors.text3)),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset(center.dx - textPainter.width / 2, 4));
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) => old.direction != direction;
}

String _dayLabel(DateTime date) {
  final now = DateTime.now(); final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  if (target == today) return 'Today';
  if (target == today.add(const Duration(days: 1))) return 'Tmrw';
  return switch (target.weekday) { 1 => 'Mon', 2 => 'Tue', 3 => 'Wed', 4 => 'Thu', 5 => 'Fri', 6 => 'Sat', _ => 'Sun' };
}

IconData _weatherIcon(MetOfficeTimeStep step, {required bool isDaily}) {
  final code = step.weatherType ?? -1;
  final hour = step.time.toLocal().hour;
  final isNight = !isDaily && (hour < 6 || hour >= 20);
  return switch (code) {
    0 => Icons.nights_stay, 1 => Icons.wb_sunny,
    2 => isDaily ? Icons.wb_cloudy : (isNight ? Icons.nights_stay_outlined : Icons.wb_sunny),
    3 => Icons.nights_stay_outlined, 5 || 6 => Icons.blur_on,
    7 => isDaily ? Icons.wb_cloudy : Icons.cloud, 8 => isDaily ? Icons.wb_cloudy : Icons.cloud_queue,
    9 || 10 || 11 || 12 => Icons.grain, 13 || 14 || 15 => Icons.umbrella,
    >= 16 && <= 27 => Icons.cloudy_snowing, 28 || 29 || 30 => Icons.thunderstorm,
    _ => isNight ? Icons.nights_stay : Icons.wb_cloudy,
  };
}

class _AxWeatherPoint {
  const _AxWeatherPoint({required this.label, required this.latitude, required this.longitude, int? elevationM}) : _elevationM = elevationM;
  static const _default = 1000;
  final int? _elevationM;
  int get elevationM => _elevationM ?? _default;
  final String label;
  final double latitude, longitude;
}
