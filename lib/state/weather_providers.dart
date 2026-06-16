import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/weather_repository.dart';
import '../models/weather.dart';

/// Current weather for a single location, refetched when the location changes.
/// Cached for the location's lifetime; manual `ref.invalidate(...)` refreshes.
final weatherForLocationProvider =
    FutureProvider.family<WeatherForecast, WeatherLocation>(
  (ref, loc) => ref.watch(weatherRepositoryProvider).fetchForecast(loc),
);
