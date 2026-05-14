import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/weather.dart';

/// Wraps Open-Meteo's free, unauthenticated APIs:
///   - geocoding-api.open-meteo.com/v1/search
///   - api.open-meteo.com/v1/forecast
///
/// No API key required, https://open-meteo.com/en/terms.
class WeatherRepository {
  WeatherRepository({Dio? dio}) : _dio = dio ?? _defaultDio();

  static Dio _defaultDio() {
    return Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
    ));
  }

  final Dio _dio;

  Future<List<WeatherLocation>> searchCities(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final res = await _dio.get<Map<String, dynamic>>(
      'https://geocoding-api.open-meteo.com/v1/search',
      queryParameters: {
        'name': q,
        'count': 10,
        'language': 'en',
        'format': 'json',
      },
    );
    final results = res.data?['results'];
    if (results is! List) return const [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(WeatherLocation.fromJson)
        .toList();
  }

  Future<WeatherCurrent> fetchCurrent(WeatherLocation loc) async {
    final res = await _dio.get<Map<String, dynamic>>(
      'https://api.open-meteo.com/v1/forecast',
      queryParameters: {
        'latitude': loc.latitude,
        'longitude': loc.longitude,
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m',
        'daily': 'temperature_2m_max,temperature_2m_min',
        'forecast_days': 1,
        'timezone': 'auto',
        'temperature_unit': 'fahrenheit',
        'wind_speed_unit': 'mph',
        'precipitation_unit': 'inch',
      },
    );
    final data = res.data ?? const {};
    final current = (data['current'] as Map?) ?? const {};
    final daily = (data['daily'] as Map?) ?? const {};

    double dbl(Object? v) => (v is num) ? v.toDouble() : 0.0;
    int integer(Object? v) =>
        (v is num) ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
    bool boolean(Object? v) =>
        (v is num) ? v != 0 : (v is bool ? v : false);

    double firstDouble(Object? v) {
      if (v is List && v.isNotEmpty && v.first is num) {
        return (v.first as num).toDouble();
      }
      return 0.0;
    }

    return WeatherCurrent(
      temperatureF: dbl(current['temperature_2m']),
      apparentF: dbl(current['apparent_temperature']),
      humidity: (current['relative_humidity_2m'] as num?) ?? 0,
      windMph: dbl(current['wind_speed_10m']),
      weatherCode: integer(current['weather_code']),
      isDay: boolean(current['is_day']),
      todayHighF: firstDouble(daily['temperature_2m_max']),
      todayLowF: firstDouble(daily['temperature_2m_min']),
      observedAt: DateTime.tryParse('${current['time'] ?? ''}') ??
          DateTime.now(),
    );
  }
}

final weatherRepositoryProvider =
    Provider<WeatherRepository>((ref) => WeatherRepository());
