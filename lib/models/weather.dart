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
}

/// A snapshot of "right-now" weather plus today's high/low.
class WeatherCurrent {
  const WeatherCurrent({
    required this.temperatureF,
    required this.apparentF,
    required this.humidity,
    required this.windMph,
    required this.weatherCode,
    required this.isDay,
    required this.todayHighF,
    required this.todayLowF,
    required this.observedAt,
  });

  final double temperatureF;
  final double apparentF;
  final num humidity;
  final double windMph;
  final int weatherCode;
  final bool isDay;
  final double todayHighF;
  final double todayLowF;
  final DateTime observedAt;

  String get description => weatherCodeDescription(weatherCode);
  IconData get icon => weatherCodeIcon(weatherCode, isDay);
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
