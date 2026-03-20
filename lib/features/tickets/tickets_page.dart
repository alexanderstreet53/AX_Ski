import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../state/mountain_report_controller.dart';
import '../../widgets/header_bar.dart';
import '../../services/notification_service.dart';
import 'buy_tickets_page.dart';
import 'ticket_settings.dart';

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key});

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  bool _ticketAlertsEnabled = false;
  bool _conditionsAlertsEnabled = true;
  int _openRunsThreshold = 10;
  final Set<DateTime> _freeDays = {};
  DateTime _focusedDay = DateTime.now();

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ticketEnabled = prefs.getBool(TicketSettings.ticketAlertsEnabledKey);
    final condEnabled = prefs.getBool(TicketSettings.conditionsAlertsEnabledKey);
    final threshold = prefs.getInt(TicketSettings.openRunsThresholdKey);
    final rawDays = prefs.getStringList(TicketSettings.freeDaysKey) ?? const [];

    setState(() {
      _ticketAlertsEnabled = ticketEnabled ?? _ticketAlertsEnabled;
      _conditionsAlertsEnabled = condEnabled ?? _conditionsAlertsEnabled;
      _openRunsThreshold = threshold ?? _openRunsThreshold;
      _freeDays
        ..clear()
        ..addAll(rawDays.map(DateTime.parse).map(TicketSettings.dayOnly));
      _loading = false;
    });
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(TicketSettings.ticketAlertsEnabledKey, _ticketAlertsEnabled);
    await prefs.setBool(TicketSettings.conditionsAlertsEnabledKey, _conditionsAlertsEnabled);
    await prefs.setInt(TicketSettings.openRunsThresholdKey, _openRunsThreshold);
    await prefs.setStringList(
      TicketSettings.freeDaysKey,
      _freeDays.map((d) => TicketSettings.dayOnly(d).toIso8601String()).toList()..sort(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mr = context.watch<MountainReportController>();
    final report = mr.report;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const HeaderBar(title: 'Tickets'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _Section(
                  title: 'Status',
                  subtitle: 'Mountain report summary for alerts',
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF0A1628), Color(0xFF1A2D4D)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.snowboarding, color: Color(0xFF38BDF8)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          report == null
                              ? 'Latest mountain report not loaded yet.'
                              : 'Current open runs: ${report.openRunsCount}/${report.runs.length}',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (kDebugMode) ...[
                  _Section(
                    title: 'Debug',
                    subtitle: 'Visual overlay testing',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Test mode: half open runs & lifts'),
                      subtitle: const Text('Debug-only'),
                      value: mr.testHalfOpenEnabled,
                      onChanged: (v) => mr.setTestHalfOpenEnabled(v),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _Section(
                  title: 'Alerts',
                  subtitle: 'Get notified when it’s worth heading up',
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Notify when tickets are available'),
                        subtitle: const Text('Background notifications (when supported)'),
                        value: _ticketAlertsEnabled,
                        onChanged: (v) async {
                          if (v) {
                            await NotificationService.instance.requestPermissionsIfNeeded();
                          }
                          setState(() => _ticketAlertsEnabled = v);
                          await _persist();
                        },
                      ),
                      Divider(height: 24, color: cs.outlineVariant.withValues(alpha: 0.55)),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Notify on my free days when conditions are good'),
                        subtitle: Text('Condition = open runs ≥ $_openRunsThreshold'),
                        value: _conditionsAlertsEnabled,
                        onChanged: (v) async {
                          if (v) {
                            await NotificationService.instance.requestPermissionsIfNeeded();
                          }
                          setState(() => _conditionsAlertsEnabled = v);
                          await _persist();
                        },
                      ),
                      Divider(height: 24, color: cs.outlineVariant.withValues(alpha: 0.55)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Good conditions threshold'),
                        subtitle: Text('Open runs ≥ $_openRunsThreshold'),
                        trailing: SizedBox(
                          width: 170,
                          child: Slider(
                            min: 1,
                            max: 30,
                            divisions: 29,
                            label: '$_openRunsThreshold',
                            value: _openRunsThreshold.toDouble(),
                            onChanged: (v) async {
                              setState(() => _openRunsThreshold = v.round());
                              await _persist();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'My free days',
                  subtitle: 'We’ll use these dates when sending alerts.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TableCalendar(
                        firstDay: DateTime.now().subtract(const Duration(days: 365)),
                        lastDay: DateTime.now().add(const Duration(days: 365)),
                        focusedDay: _focusedDay,
                        availableCalendarFormats: const {CalendarFormat.month: 'Month'},
                        selectedDayPredicate: (day) => _freeDays.contains(TicketSettings.dayOnly(day)),
                        onDaySelected: (selectedDay, focusedDay) async {
                          final d = TicketSettings.dayOnly(selectedDay);
                          setState(() {
                            _focusedDay = focusedDay;
                            if (_freeDays.contains(d)) {
                              _freeDays.remove(d);
                            } else {
                              _freeDays.add(d);
                            }
                          });
                          await _persist();
                        },
                        calendarBuilders: CalendarBuilders(
                          defaultBuilder: (context, day, focusedDay) {
                            final selected = _freeDays.contains(TicketSettings.dayOnly(day));
                            if (!selected) return null;
                            return _SelectedDayChip(day: day);
                          },
                          todayBuilder: (context, day, focusedDay) {
                            final selected = _freeDays.contains(TicketSettings.dayOnly(day));
                            if (!selected) return null;
                            return _SelectedDayChip(day: day, isToday: true);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const BuyTicketsPage()),
                    );
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Buy tickets'),
                ),
              ],
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: tt.titleMedium?.copyWith(color: cs.onSurface)),
            const SizedBox(height: 4),
            Text(subtitle, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _SelectedDayChip extends StatelessWidget {
  const _SelectedDayChip({required this.day, this.isToday = false});
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cs.primary.withValues(alpha: isToday ? 0.95 : 0.85),
        ),
        child: Text(
          '${day.day}',
          style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

