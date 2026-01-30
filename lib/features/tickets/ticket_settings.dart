import 'package:shared_preferences/shared_preferences.dart';

class TicketSettings {
  static const ticketAlertsEnabledKey = 'ticket_alerts_enabled_v1';
  static const conditionsAlertsEnabledKey = 'conditions_alerts_enabled_v1';
  static const openRunsThresholdKey = 'open_runs_threshold_v1';
  static const freeDaysKey = 'free_days_v1';

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static Future<bool> ticketAlertsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(ticketAlertsEnabledKey) ?? false;
  }

  static Future<bool> conditionsAlertsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(conditionsAlertsEnabledKey) ?? true;
  }

  static Future<int> openRunsThreshold() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(openRunsThresholdKey) ?? 10;
  }

  static Future<Set<DateTime>> freeDays() async {
    final prefs = await SharedPreferences.getInstance();
    final rawDays = prefs.getStringList(freeDaysKey) ?? const [];
    return rawDays.map(DateTime.parse).map(dayOnly).toSet();
  }
}

