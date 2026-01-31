import 'dart:convert';

class MetOfficeForecast {
  MetOfficeForecast({
    required this.timeSeries,
    this.locationName,
    this.latitude,
    this.longitude,
    this.generatedAt,
  });

  final String? locationName;
  final double? latitude;
  final double? longitude;
  final DateTime? generatedAt;
  final List<MetOfficeTimeStep> timeSeries;

  static MetOfficeForecast fromJson(Map<String, dynamic> json) {
    final features = json['features'];
    if (features is! List || features.isEmpty) {
      throw const FormatException('Met Office response missing features');
    }

    final feature = features.first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>? ?? const {};
    final location = props['location'] as Map<String, dynamic>? ?? const {};

    final timeSeriesRaw = props['timeSeries'];
    if (timeSeriesRaw is! List) {
      throw const FormatException('Met Office response missing timeSeries');
    }

    final timeSeries = timeSeriesRaw
        .whereType<Map<String, dynamic>>()
        .map(MetOfficeTimeStep.fromJson)
        .toList();

    return MetOfficeForecast(
      timeSeries: timeSeries,
      locationName: _stringOrNull(location['name']) ??
          _stringOrNull(props['locationName']) ??
          _stringOrNull(props['siteName']),
      latitude: _doubleOrNull(location['latitude']) ?? _doubleOrNull(location['lat']),
      longitude: _doubleOrNull(location['longitude']) ?? _doubleOrNull(location['lon']),
      generatedAt: _dateTimeOrNull(props['updateTimestamp'] ?? props['generatedAt']),
    );
  }

  static String? _stringOrNull(Object? raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }

  static double? _doubleOrNull(Object? raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }

  static DateTime? _dateTimeOrNull(Object? raw) {
    if (raw == null) return null;
    try {
      return DateTime.parse(raw.toString());
    } catch (_) {
      return null;
    }
  }
}

class MetOfficeForecastBundle {
  const MetOfficeForecastBundle({
    required this.hourly,
    required this.daily,
  });

  final MetOfficeForecast hourly;
  final MetOfficeForecast daily;
}

class MetOfficeTimeStep {
  MetOfficeTimeStep({
    required this.time,
    required this.values,
  });

  final DateTime time;
  final Map<String, num> values;

  factory MetOfficeTimeStep.fromJson(Map<String, dynamic> json) {
    final rawTime = json['time'] ?? json['forecastTime'];
    if (rawTime == null) {
      throw const FormatException('Met Office timeSeries missing time');
    }

    final values = <String, num>{};
    for (final entry in json.entries) {
      final key = entry.key;
      if (key == 'time' || key == 'forecastTime') continue;
      final value = entry.value;
      if (value is num) {
        values[key] = value;
      } else {
        final parsed = num.tryParse(value.toString());
        if (parsed != null) values[key] = parsed;
      }
    }

    return MetOfficeTimeStep(
      time: DateTime.parse(rawTime.toString()),
      values: values,
    );
  }

  double? valueFor(List<String> keys) {
    for (final k in keys) {
      final v = values[k];
      if (v != null) return v.toDouble();
    }
    return null;
  }

  int? intValueFor(List<String> keys) {
    final raw = valueFor(keys);
    return raw?.round();
  }

  double? get temperatureC => valueFor(['screenTemperature', 'temperature', 'airTemperature']);
  double? get feelsLikeC => valueFor(['feelsLikeTemperature', 'feelsLikeTemp']);
  double? get dewPointC =>
      valueFor(['screenDewPointTemperature', 'dewPointTemperature', 'dewPoint', 'dewpointTemperature']);
  double? get relativeHumidity =>
      valueFor(['screenRelativeHumidity', 'relativeHumidity', 'humidity']);
  double? get windSpeedMph => valueFor(['windSpeed10m', 'windSpeed']);
  double? get windGustMph => valueFor(['windGustSpeed10m', 'windGustSpeed']);
  double? get windDirectionDeg => valueFor(['windDirectionFrom10m', 'windDirection']);
  double? get precipRateMmHr => valueFor(['precipitationRate', 'totalPrecipitationRate']);
  double? get precipProbability =>
      valueFor(['probOfPrecipitation', 'precipitationProbability', 'probabilityOfPrecipitation']);
  double? get visibilityMeters => valueFor(['visibility', 'visibilityDistance']);
  double? get maxTempC =>
      valueFor(['maxScreenAirTemp', 'maxScreenTemperature', 'dayMaxScreenTemperature', 'dayMaximumTemperature']);
  double? get minTempC =>
      valueFor(['minScreenAirTemp', 'minScreenTemperature', 'nightMinScreenTemperature', 'nightMinimumTemperature']);
  double? get uvIndex => valueFor(['uvIndex']);
  int? get weatherType => intValueFor([
        'daySignificantWeatherCode',
        'significantWeatherCode',
        'weatherType',
        'nightSignificantWeatherCode',
      ]);

  String? get weatherSummary {
    final code = weatherType;
    if (code == null) return null;
    return _weatherTypeLabel(code);
  }

  static String _weatherTypeLabel(int code) {
    return switch (code) {
      0 => 'Clear night',
      1 => 'Sunny day',
      2 => 'Partly cloudy',
      3 => 'Partly cloudy night',
      5 => 'Mist',
      6 => 'Fog',
      7 => 'Cloudy',
      8 => 'Overcast',
      9 => 'Light rain shower',
      10 => 'Light rain shower night',
      11 => 'Drizzle',
      12 => 'Light rain',
      13 => 'Heavy rain shower',
      14 => 'Heavy rain shower night',
      15 => 'Heavy rain',
      16 => 'Sleet shower',
      17 => 'Sleet shower night',
      18 => 'Sleet',
      19 => 'Hail shower',
      20 => 'Hail shower night',
      21 => 'Hail',
      22 => 'Light snow shower',
      23 => 'Light snow shower night',
      24 => 'Light snow',
      25 => 'Heavy snow shower',
      26 => 'Heavy snow shower night',
      27 => 'Heavy snow',
      28 => 'Thunder shower',
      29 => 'Thunder shower night',
      30 => 'Thunder',
      _ => 'Weather code $code',
    };
  }
}
