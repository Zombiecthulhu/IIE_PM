import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/weather.dart';

/// Wraps Open-Meteo's free, unauthenticated APIs plus NWS alerts (US):
///   - geocoding-api.open-meteo.com/v1/search
///   - api.open-meteo.com/v1/forecast
///   - api.weather.gov/alerts/active (US only, no API key)
///
/// Open-Meteo has no official alert feed; NWS provides watches/warnings.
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

  /// Geocode a project job site from its City / State fields.
  Future<WeatherLocation?> searchProjectLocation({
    required String city,
    required String state,
  }) async {
    final c = city.trim();
    final s = state.trim();
    if (c.isEmpty && s.isEmpty) return null;

    if (c.isNotEmpty) {
      final hits = await searchCities(c);
      final picked = pickLocationForProject(
        candidates: hits,
        city: c,
        state: s,
      );
      if (picked != null) return picked;
    }

    if (s.isNotEmpty) {
      final hits = await searchCities(s);
      return pickLocationForProject(
        candidates: hits,
        city: c,
        state: s,
      );
    }
    return null;
  }

  Future<WeatherForecast> fetchForecast(WeatherLocation loc,
      {int days = 5}) async {
    final results = await Future.wait([
      _fetchMeteo(loc, days: days),
      fetchAlerts(loc),
    ]);
    final forecast = results[0] as WeatherForecast;
    final alerts = results[1] as List<WeatherAlert>;
    return WeatherForecast(
      temperatureF: forecast.temperatureF,
      apparentF: forecast.apparentF,
      humidity: forecast.humidity,
      windMph: forecast.windMph,
      weatherCode: forecast.weatherCode,
      isDay: forecast.isDay,
      observedAt: forecast.observedAt,
      daily: forecast.daily,
      alerts: alerts,
    );
  }

  /// Active NWS watches, warnings, and advisories for a point.
  Future<List<WeatherAlert>> fetchAlerts(WeatherLocation loc) async {
    if (!loc.isUnitedStates) return const [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.weather.gov/alerts/active',
        queryParameters: {
          'point': '${loc.latitude},${loc.longitude}',
        },
        options: Options(headers: {
          if (!kIsWeb)
            'User-Agent':
                'IIE-PM/${AppConstants.appVersion} (${AppConstants.companyName})',
          'Accept': 'application/geo+json',
        }),
      );
      final features = res.data?['features'];
      if (features is! List) return const [];
      final alerts = <WeatherAlert>[];
      for (final f in features) {
        if (f is! Map<String, dynamic>) continue;
        final props = f['properties'];
        if (props is! Map<String, dynamic>) continue;
        final event = (props['event'] ?? '').toString();
        if (event.isEmpty) continue;
        alerts.add(WeatherAlert(
          event: event,
          severity: (props['severity'] ?? 'Unknown').toString(),
          headline: (props['headline'] ?? event).toString(),
          description: (props['description'] ?? '').toString(),
          onset: DateTime.tryParse('${props['onset'] ?? ''}'),
          expires: DateTime.tryParse('${props['expires'] ?? ''}'),
          senderName: (props['senderName'] ?? '').toString(),
        ));
      }
      alerts.sort((a, b) {
        int rank(String s) {
          switch (s.toLowerCase()) {
            case 'extreme':
              return 0;
            case 'severe':
              return 1;
            case 'moderate':
              return 2;
            case 'minor':
              return 3;
            default:
              return 4;
          }
        }

        final cmp = rank(a.severity).compareTo(rank(b.severity));
        if (cmp != 0) return cmp;
        return (a.onset ?? DateTime(2100))
            .compareTo(b.onset ?? DateTime(2100));
      });
      return alerts;
    } catch (_) {
      return const [];
    }
  }

  Future<WeatherForecast> _fetchMeteo(WeatherLocation loc,
      {required int days}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      'https://api.open-meteo.com/v1/forecast',
      queryParameters: {
        'latitude': loc.latitude,
        'longitude': loc.longitude,
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max,uv_index_max,sunrise,sunset',
        'hourly':
            'weather_code,temperature_2m,precipitation_probability,precipitation,wind_speed_10m,is_day',
        'forecast_days': days,
        'timezone': 'auto',
        'temperature_unit': 'fahrenheit',
        'wind_speed_unit': 'mph',
        'precipitation_unit': 'inch',
      },
    );
    final data = res.data ?? const {};
    final current = (data['current'] as Map?) ?? const {};
    final daily = (data['daily'] as Map?) ?? const {};
    final hourly = (data['hourly'] as Map?) ?? const {};

    double dbl(Object? v) => (v is num) ? v.toDouble() : 0.0;
    int integer(Object? v) =>
        (v is num) ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
    bool boolean(Object? v) =>
        (v is num) ? v != 0 : (v is bool ? v : false);

    List<T> listOf<T>(Object? v) {
      if (v is! List) return const [];
      return v.cast<T>();
    }

    final hourTimes = listOf<String>(hourly['time']);
    final hourCodes = listOf<num>(hourly['weather_code']);
    final hourTemps = listOf<num>(hourly['temperature_2m']);
    final hourPrecipProb = listOf<num>(hourly['precipitation_probability']);
    final hourPrecip = listOf<num>(hourly['precipitation']);
    final hourWind = listOf<num>(hourly['wind_speed_10m']);
    final hourIsDay = listOf<num>(hourly['is_day']);

    final hoursByDay = <String, List<WeatherHourForecast>>{};
    for (var i = 0; i < hourTimes.length; i++) {
      final time = DateTime.tryParse(hourTimes[i]);
      if (time == null) continue;
      final key = _dayKey(time);
      hoursByDay.putIfAbsent(key, () => []).add(WeatherHourForecast(
            time: time,
            weatherCode: i < hourCodes.length ? hourCodes[i].toInt() : 0,
            temperatureF: i < hourTemps.length ? hourTemps[i].toDouble() : 0,
            precipProbability:
                i < hourPrecipProb.length ? hourPrecipProb[i].toInt() : 0,
            precipInches: i < hourPrecip.length ? hourPrecip[i].toDouble() : 0,
            windMph: i < hourWind.length ? hourWind[i].toDouble() : 0,
            isDay: i < hourIsDay.length ? hourIsDay[i] != 0 : true,
          ));
    }

    final dates = listOf<String>(daily['time']);
    final codes = listOf<num>(daily['weather_code']);
    final highs = listOf<num>(daily['temperature_2m_max']);
    final lows = listOf<num>(daily['temperature_2m_min']);
    final appHighs = listOf<num>(daily['apparent_temperature_max']);
    final appLows = listOf<num>(daily['apparent_temperature_min']);
    final precipProb = listOf<num>(daily['precipitation_probability_max']);
    final precipSum = listOf<num>(daily['precipitation_sum']);
    final windMax = listOf<num>(daily['wind_speed_10m_max']);
    final uvMax = listOf<num>(daily['uv_index_max']);
    final sunrises = listOf<String>(daily['sunrise']);
    final sunsets = listOf<String>(daily['sunset']);

    DateTime? parseTime(String? raw) =>
        raw == null || raw.isEmpty ? null : DateTime.tryParse(raw);

    final outlook = <WeatherDayForecast>[];
    for (var i = 0; i < dates.length; i++) {
      final date = DateTime.tryParse(dates[i]) ?? DateTime.now();
      outlook.add(WeatherDayForecast(
        date: date,
        weatherCode: i < codes.length ? codes[i].toInt() : 0,
        highF: i < highs.length ? highs[i].toDouble() : 0,
        lowF: i < lows.length ? lows[i].toDouble() : 0,
        apparentHighF: i < appHighs.length ? appHighs[i].toDouble() : null,
        apparentLowF: i < appLows.length ? appLows[i].toDouble() : null,
        precipProbabilityMax:
            i < precipProb.length ? precipProb[i].toInt() : 0,
        precipInches: i < precipSum.length ? precipSum[i].toDouble() : 0,
        windMaxMph: i < windMax.length ? windMax[i].toDouble() : 0,
        uvIndexMax: i < uvMax.length ? uvMax[i].toDouble() : 0,
        sunrise: i < sunrises.length ? parseTime(sunrises[i]) : null,
        sunset: i < sunsets.length ? parseTime(sunsets[i]) : null,
        hourly: hoursByDay[_dayKey(date)] ?? const [],
      ));
    }

    return WeatherForecast(
      temperatureF: dbl(current['temperature_2m']),
      apparentF: dbl(current['apparent_temperature']),
      humidity: (current['relative_humidity_2m'] as num?) ?? 0,
      windMph: dbl(current['wind_speed_10m']),
      weatherCode: integer(current['weather_code']),
      isDay: boolean(current['is_day']),
      observedAt:
          DateTime.tryParse('${current['time'] ?? ''}') ?? DateTime.now(),
      daily: outlook,
    );
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}

final weatherRepositoryProvider =
    Provider<WeatherRepository>((ref) => WeatherRepository());
