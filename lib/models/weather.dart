import 'package:flutter/material.dart';

/// A geocoded place returned by Open-Meteo's free geocoding API.
class WeatherLocation {
  const WeatherLocation({
    required this.name,
    required this.admin1,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String admin1; // state / province
  final String country;
  final double latitude;
  final double longitude;

  String get displayLabel {
    if (admin1.isNotEmpty && country.isNotEmpty) {
      return '$name, $admin1';
    }
    if (country.isNotEmpty) return '$name, $country';
    return name;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'admin1': admin1,
        'country': country,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory WeatherLocation.fromJson(Map<String, dynamic> json) {
    return WeatherLocation(
      name: (json['name'] ?? '').toString(),
      admin1: (json['admin1'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Stable identity: a location at the same coordinates is the same place.
  /// Used as `family` argument key for Riverpod.
  @override
  bool operator ==(Object other) =>
      other is WeatherLocation &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  /// True when geocoding returned a US place (enables NWS weather alerts).
  bool get isUnitedStates =>
      country == 'United States' || country == 'United States of America';
}

/// US state / territory abbreviations → full name (lowercase).
const _usStateNames = <String, String>{
  'al': 'alabama',
  'ak': 'alaska',
  'az': 'arizona',
  'ar': 'arkansas',
  'ca': 'california',
  'co': 'colorado',
  'ct': 'connecticut',
  'de': 'delaware',
  'fl': 'florida',
  'ga': 'georgia',
  'hi': 'hawaii',
  'id': 'idaho',
  'il': 'illinois',
  'in': 'indiana',
  'ia': 'iowa',
  'ks': 'kansas',
  'ky': 'kentucky',
  'la': 'louisiana',
  'me': 'maine',
  'md': 'maryland',
  'ma': 'massachusetts',
  'mi': 'michigan',
  'mn': 'minnesota',
  'ms': 'mississippi',
  'mo': 'missouri',
  'mt': 'montana',
  'ne': 'nebraska',
  'nv': 'nevada',
  'nh': 'new hampshire',
  'nj': 'new jersey',
  'nm': 'new mexico',
  'ny': 'new york',
  'nc': 'north carolina',
  'nd': 'north dakota',
  'oh': 'ohio',
  'ok': 'oklahoma',
  'or': 'oregon',
  'pa': 'pennsylvania',
  'ri': 'rhode island',
  'sc': 'south carolina',
  'sd': 'south dakota',
  'tn': 'tennessee',
  'tx': 'texas',
  'ut': 'utah',
  'vt': 'vermont',
  'va': 'virginia',
  'wa': 'washington',
  'wv': 'west virginia',
  'wi': 'wisconsin',
  'wy': 'wyoming',
  'dc': 'district of columbia',
};

String _normalizeRegion(String value) {
  final v = value.trim().toLowerCase();
  if (v.length == 2) return _usStateNames[v] ?? v;
  return v;
}

/// Whether [admin1] from geocoding matches a project state field (name or abbr).
bool regionMatches(String admin1, String projectState) {
  final a = _normalizeRegion(admin1);
  final s = _normalizeRegion(projectState);
  if (a.isEmpty || s.isEmpty) return false;
  return a == s;
}

/// Pick the best geocode hit for a project city/state (Open-Meteo searches by
/// city name only — `"City, State"` combined queries return no results).
WeatherLocation? pickLocationForProject({
  required List<WeatherLocation> candidates,
  required String city,
  required String state,
}) {
  if (candidates.isEmpty) return null;
  final cityKey = city.trim().toLowerCase();
  final stateKey = state.trim();

  if (stateKey.isNotEmpty) {
    for (final loc in candidates) {
      if (cityKey.isNotEmpty &&
          loc.name.trim().toLowerCase() != cityKey) {
        continue;
      }
      if (regionMatches(loc.admin1, stateKey)) return loc;
    }
  }

  if (cityKey.isNotEmpty) {
    for (final loc in candidates) {
      if (loc.name.trim().toLowerCase() == cityKey) return loc;
    }
  }

  return candidates.first;
}

/// A snapshot of current conditions plus a short daily outlook.
class WeatherForecast {
  const WeatherForecast({
    required this.temperatureF,
    required this.apparentF,
    required this.humidity,
    required this.windMph,
    required this.weatherCode,
    required this.isDay,
    required this.observedAt,
    required this.daily,
    this.alerts = const [],
  });

  final double temperatureF;
  final double apparentF;
  final num humidity;
  final double windMph;
  final int weatherCode;
  final bool isDay;
  final DateTime observedAt;
  /// Today first, then upcoming days (typically 5 total).
  final List<WeatherDayForecast> daily;
  /// Active NWS watches/warnings/advisories (US locations only).
  final List<WeatherAlert> alerts;

  double get todayHighF => daily.isNotEmpty ? daily.first.highF : 0;
  double get todayLowF => daily.isNotEmpty ? daily.first.lowF : 0;

  String get description => weatherCodeDescription(weatherCode);
  IconData get icon => weatherCodeIcon(weatherCode, isDay);
}

/// One day in the outlook (high/low + dominant weather code).
class WeatherDayForecast {
  const WeatherDayForecast({
    required this.date,
    required this.weatherCode,
    required this.highF,
    required this.lowF,
    this.apparentHighF,
    this.apparentLowF,
    this.precipProbabilityMax = 0,
    this.precipInches = 0,
    this.windMaxMph = 0,
    this.uvIndexMax = 0,
    this.sunrise,
    this.sunset,
    this.hourly = const [],
  });

  final DateTime date;
  final int weatherCode;
  final double highF;
  final double lowF;
  final double? apparentHighF;
  final double? apparentLowF;
  final int precipProbabilityMax;
  final double precipInches;
  final double windMaxMph;
  final double uvIndexMax;
  final DateTime? sunrise;
  final DateTime? sunset;
  /// Hour-by-hour model output for this calendar day.
  final List<WeatherHourForecast> hourly;

  String dayLabel([DateTime? now]) => forecastDayLabel(date, now);

  String get description => weatherCodeDescription(weatherCode);

  IconData icon([bool isDay = true]) => weatherCodeIcon(weatherCode, isDay);

  String get fullDateLabel {
    const months = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final w = weekdays[date.weekday - 1];
    final m = months[date.month];
    return '$w, $m ${date.day}';
  }

  /// Next hour with storms, heavy rain, or ≥50% precip chance.
  WeatherHourForecast? nextSignificantHour([DateTime? after]) {
    final from = after ?? DateTime.now();
    for (final h in hourly) {
      if (h.time.isAfter(from) && h.isSignificant) return h;
    }
    return null;
  }
}

/// One hour in the model timeline.
class WeatherHourForecast {
  const WeatherHourForecast({
    required this.time,
    required this.weatherCode,
    required this.temperatureF,
    this.precipProbability = 0,
    this.precipInches = 0,
    this.windMph = 0,
    this.isDay = true,
  });

  final DateTime time;
  final int weatherCode;
  final double temperatureF;
  final int precipProbability;
  final double precipInches;
  final double windMph;
  final bool isDay;

  bool get isThunderstorm => weatherCode >= 95;
  bool get isHeavyPrecip =>
      (weatherCode >= 61 && weatherCode <= 67) ||
      (weatherCode >= 80 && weatherCode <= 82) ||
      precipInches > 0.05;
  bool get isSignificant =>
      isThunderstorm || isHeavyPrecip || precipProbability >= 50;

  String get description => weatherCodeDescription(weatherCode);
  IconData get icon => weatherCodeIcon(weatherCode, isDay);
}

/// NWS watch, warning, or advisory (US only).
class WeatherAlert {
  const WeatherAlert({
    required this.event,
    required this.severity,
    required this.headline,
    this.description = '',
    this.onset,
    this.expires,
    this.senderName = '',
  });

  final String event;
  final String severity;
  final String headline;
  final String description;
  final DateTime? onset;
  final DateTime? expires;
  final String senderName;

  IconData get icon {
    final e = event.toLowerCase();
    if (e.contains('tornado')) return Icons.tornado_outlined;
    if (e.contains('hurricane') || e.contains('tropical')) {
      return Icons.cyclone_outlined;
    }
    if (e.contains('thunder') || e.contains('lightning')) {
      return Icons.thunderstorm_outlined;
    }
    if (e.contains('heat')) return Icons.thermostat_outlined;
    if (e.contains('wind') || e.contains('gale')) return Icons.air;
    if (e.contains('flood')) return Icons.flood_outlined;
    if (e.contains('winter') || e.contains('ice') || e.contains('freeze')) {
      return Icons.ac_unit;
    }
    if (e.contains('fire')) return Icons.local_fire_department_outlined;
    return Icons.warning_amber_rounded;
  }

  Color severityColor(BuildContext context) {
    switch (severity.toLowerCase()) {
      case 'extreme':
        return Colors.red.shade800;
      case 'severe':
        return Colors.deepOrange.shade800;
      case 'moderate':
        return Colors.amber.shade900;
      case 'minor':
        return Colors.blue.shade700;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }
}

/// Alerts whose active window overlaps [day] (calendar date).
List<WeatherAlert> alertsForDay(DateTime day, List<WeatherAlert> alerts) {
  final start = DateTime(day.year, day.month, day.day);
  final end = start.add(const Duration(days: 1));
  return alerts.where((a) {
    final onset = a.onset ?? start;
    final expires = a.expires ?? end;
    return onset.isBefore(end) && expires.isAfter(start);
  }).toList();
}

String forecastDayLabel(DateTime date, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final d = DateTime(date.year, date.month, date.day);
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return names[date.weekday - 1];
}

/// WMO Weather interpretation codes → human label.
/// https://open-meteo.com/en/docs (Weather Variable Documentation)
String weatherCodeDescription(int code) {
  switch (code) {
    case 0:
      return 'Clear';
    case 1:
      return 'Mostly clear';
    case 2:
      return 'Partly cloudy';
    case 3:
      return 'Overcast';
    case 45:
    case 48:
      return 'Fog';
    case 51:
    case 53:
    case 55:
      return 'Drizzle';
    case 56:
    case 57:
      return 'Freezing drizzle';
    case 61:
    case 63:
    case 65:
      return 'Rain';
    case 66:
    case 67:
      return 'Freezing rain';
    case 71:
    case 73:
    case 75:
      return 'Snow';
    case 77:
      return 'Snow grains';
    case 80:
    case 81:
    case 82:
      return 'Rain showers';
    case 85:
    case 86:
      return 'Snow showers';
    case 95:
      return 'Thunderstorm';
    case 96:
    case 99:
      return 'Thunderstorm w/ hail';
    default:
      return 'Unknown';
  }
}

IconData weatherCodeIcon(int code, bool isDay) {
  if (code == 0) {
    return isDay ? Icons.wb_sunny_outlined : Icons.nightlight_outlined;
  }
  if (code == 1 || code == 2) {
    return isDay
        ? Icons.wb_cloudy_outlined
        : Icons.nights_stay_outlined;
  }
  if (code == 3) return Icons.cloud_outlined;
  if (code == 45 || code == 48) return Icons.foggy;
  if (code >= 51 && code <= 67) return Icons.grain;
  if (code >= 71 && code <= 77) return Icons.ac_unit;
  if (code >= 80 && code <= 82) return Icons.umbrella_outlined;
  if (code == 85 || code == 86) return Icons.ac_unit;
  if (code >= 95 && code <= 99) return Icons.thunderstorm_outlined;
  return Icons.help_outline;
}
