import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/met_office_key.dart';
import '../models/met_office_forecast.dart';

class MetOfficeWeatherService {
  MetOfficeWeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _baseUrl = 'https://data.hub.api.metoffice.gov.uk/sitespecific/v0/point/';

  Future<MetOfficeForecastBundle> fetchBundle({
    bool excludeParameterMetadata = true,
    bool includeLocationName = true,
    double latitude = 42.7197,
    double longitude = 1.8386,
  }) async {
    final hourly = await fetchForecast(
      timesteps: 'hourly',
      excludeParameterMetadata: excludeParameterMetadata,
      includeLocationName: includeLocationName,
      latitude: latitude,
      longitude: longitude,
    );
    final daily = await fetchForecast(
      timesteps: 'daily',
      excludeParameterMetadata: excludeParameterMetadata,
      includeLocationName: includeLocationName,
      latitude: latitude,
      longitude: longitude,
    );
    return MetOfficeForecastBundle(hourly: hourly, daily: daily);
  }

  Future<MetOfficeForecast> fetchForecast({
    String timesteps = 'hourly',
    bool excludeParameterMetadata = true,
    bool includeLocationName = true,
    double latitude = 42.7197,
    double longitude = 1.8386,
  }) async {
    if (timesteps != 'hourly' && timesteps != 'three-hourly' && timesteps != 'daily') {
      throw ArgumentError('Invalid timesteps: $timesteps');
    }

    final uri = Uri.parse('$_baseUrl$timesteps').replace(
      queryParameters: {
        'excludeParameterMetadata': excludeParameterMetadata.toString(),
        'includeLocationName': includeLocationName.toString(),
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
      },
    );

    final key = metOfficeApiKey.trim();
    if (key.isEmpty || key == 'REPLACE_WITH_API_KEY') {
      throw Exception('Missing Met Office API key. Set metOfficeApiKey in lib/config/met_office_key.dart');
    }

    final resp = await _client
        .get(
          uri,
          headers: {
            'accept': 'application/json',
            'apikey': key,
          },
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Met Office HTTP ${resp.statusCode}');
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Met Office response');
    }

    return MetOfficeForecast.fromJson(decoded);
  }

  static String windDirectionLabel(double? degrees) {
    if (degrees == null) return '—';
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final idx = ((degrees % 360) / 45).round() % 8;
    return dirs[idx];
  }

  static String formatTemp(double? c) {
    if (c == null) return '—';
    return '${c.round()}°C';
  }

  static String formatWind(double? mph) {
    if (mph == null) return '—';
    return '${mph.round()} mph';
  }

  static String formatPrecipRate(double? mmHr) {
    if (mmHr == null) return '—';
    return '${mmHr.toStringAsFixed(1)} mm/hr';
  }

  static String formatVisibility(double? meters) {
    if (meters == null) return '—';
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(1)} km';
    }
    return '${meters.round()} m';
  }

  static String formatProbability(double? pct) {
    if (pct == null) return '—';
    return '${pct.round()}%';
  }

  static double? wetBulbC({required double? tempC, required double? rhPercent}) {
    if (tempC == null || rhPercent == null) return null;
    // Some feeds provide RH in [0..1], others in [0..100].
    final normalizedRh = rhPercent <= 1 ? rhPercent * 100.0 : rhPercent;
    final rh = normalizedRh.clamp(0, 100);
    // Stull (2011) approximation.
    final tw = tempC * math.atan(0.151977 * math.pow(rh + 8.313659, 0.5)) +
        math.atan(tempC + rh) -
        math.atan(rh - 1.676331) +
        0.00391838 * math.pow(rh, 1.5) * math.atan(0.023101 * rh) -
        4.686035;
    return tw;
  }

  static int? freezingLevelMeters({
    required double? tempC,
    required double? rhPercent,
    double stationElevationM = 380,
  }) {
    if (tempC == null) return null;
    // Prefer wet-bulb when available, otherwise fall back to dry-bulb.
    final refTemp = wetBulbC(tempC: tempC, rhPercent: rhPercent) ?? tempC;
    const lapseRate = 0.006; // °C/m (~6°C / km)
    final z0 = stationElevationM + (refTemp / lapseRate);
    final clamped = z0.clamp(0, 9000);
    return clamped.round();
  }

  static bool lowConfidence({
    required double? tempC,
    required double? dewPointC,
    required int? weatherType,
  }) {
    final largeSpread = tempC != null &&
        dewPointC != null &&
        (tempC - dewPointC).abs() > 5.0;
    final convective = weatherType == 28 || weatherType == 29 || weatherType == 30;
    return largeSpread || convective;
  }
}
