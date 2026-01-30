import 'package:shared_preferences/shared_preferences.dart';

import '../features/tickets/ticket_settings.dart';
import '../models/mountain_report.dart';
import '../services/mountain_report_service.dart';
import '../services/notification_service.dart';
import '../services/ticket_availability_service.dart';

class BackgroundChecker {
  static const _lastTicketAvailKey = 'bg_last_ticket_avail_v1';
  static const _lastConditionsNotifiedDateKey = 'bg_last_conditions_date_v1';

  final MountainReportService _mountain = MountainReportService();
  final TicketAvailabilityService _tickets = TicketAvailabilityService();

  Future<void> runOnce() async {
    await NotificationService.instance.init();

    final prefs = await SharedPreferences.getInstance();

    final ticketAlerts = await TicketSettings.ticketAlertsEnabled();
    final conditionsAlerts = await TicketSettings.conditionsAlertsEnabled();
    final threshold = await TicketSettings.openRunsThreshold();
    final freeDays = await TicketSettings.freeDays();

    // Always refresh mountain report; needed for conditions logic.
    MountainReport? report;
    try {
      report = await _mountain.fetchLatest();
    } catch (_) {
      report = null;
    }

    final today = TicketSettings.dayOnly(DateTime.now());
    final todaySelected = freeDays.contains(today);

    if (conditionsAlerts && todaySelected && report != null) {
      final openRuns = report.openRunsCount;
      if (openRuns >= threshold) {
        final lastDateRaw = prefs.getString(_lastConditionsNotifiedDateKey);
        final lastDate = lastDateRaw != null ? DateTime.tryParse(lastDateRaw) : null;
        final alreadyNotifiedToday = lastDate != null && TicketSettings.dayOnly(lastDate) == today;

        if (!alreadyNotifiedToday) {
          await NotificationService.instance.show(
            id: 1001,
            title: 'Good skiing conditions',
            body: 'Open runs: $openRuns (threshold $threshold).',
          );
          await prefs.setString(_lastConditionsNotifiedDateKey, today.toIso8601String());
        }
      }
    }

    if (ticketAlerts) {
      final avail = await _tickets.checkTicketsAvailable();
      if (avail == true) {
        final wasAvail = prefs.getBool(_lastTicketAvailKey) ?? false;
        if (!wasAvail) {
          await NotificationService.instance.show(
            id: 1002,
            title: 'Tickets may be available',
            body: 'Tap to open the ticket shop.',
          );
        }
        await prefs.setBool(_lastTicketAvailKey, true);
      } else if (avail == false) {
        await prefs.setBool(_lastTicketAvailKey, false);
      }
      // avail == null → keep previous state; don’t spam.
    }
  }
}

