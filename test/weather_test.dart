import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/features/dashboard/widgets/weather_widget.dart';
import 'package:iie_pm/models/weather.dart';
import 'package:iie_pm/state/weather_providers.dart';
import 'package:iie_pm/state/weather_settings_provider.dart';

import 'test_helpers.dart';

void main() {
  group('WeatherCitiesNotifier', () {
    test('defaults to 3 empty slots when storage is empty', () {
      final n = WeatherCitiesNotifier(MemorySettingsStorage());
      expect(n.state.length, 3);
      expect(n.state.every((c) => c == null), isTrue);
    });

    test('setSlot persists JSON to storage and updates state', () async {
      final storage = MemorySettingsStorage();
      final n = WeatherCitiesNotifier(storage);

      const brunswick = WeatherLocation(
        name: 'Brunswick',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 31.15,
        longitude: -81.50,
      );
      await n.setSlot(0, brunswick);
      expect(n.state[0], brunswick);

      // Reload from the same storage and verify round-trip.
      final n2 = WeatherCitiesNotifier(storage);
      expect(n2.state[0], brunswick);

      // Stored as JSON, slot 0 only.
      final raw = storage.readString('weather.cities.v1');
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as List;
      expect(decoded.length, 3);
      expect(decoded[0], isMap);
      expect(decoded[1], isNull);
      expect(decoded[2], isNull);
    });

    test('clearSlot removes the entry but keeps slot count at 3', () async {
      final storage = MemorySettingsStorage();
      final n = WeatherCitiesNotifier(storage);
      const a = WeatherLocation(
        name: 'Atlanta',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 33.75,
        longitude: -84.39,
      );
      await n.setSlot(1, a);
      expect(n.state[1], a);
      await n.clearSlot(1);
      expect(n.state[1], isNull);
      expect(n.state.length, 3);
    });

    test('out-of-range setSlot is a no-op', () async {
      final storage = MemorySettingsStorage();
      final n = WeatherCitiesNotifier(storage);
      await n.setSlot(5, const WeatherLocation(
        name: 'X', admin1: '', country: '', latitude: 0, longitude: 0));
      expect(n.state.every((c) => c == null), isTrue);
    });
  });

  group('WeatherWidget', () {
    testWidgets('shows three "Add city" CTAs when no cities are saved',
        (tester) async {
      await pumpHarness(
        tester,
        const WeatherWidget(),
        overrides: [
          settingsStorageProvider
              .overrideWithValue(MemorySettingsStorage()),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Weather'), findsOneWidget);
      expect(find.text('Add city'), findsNWidgets(3));
      expect(find.text('Slot 1'), findsOneWidget);
      expect(find.text('Slot 2'), findsOneWidget);
      expect(find.text('Slot 3'), findsOneWidget);
    });

    testWidgets('renders temperature + description for a populated slot',
        (tester) async {
      const brunswick = WeatherLocation(
        name: 'Brunswick',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 31.15,
        longitude: -81.50,
      );
      // Pre-seed storage so the notifier loads a single populated slot.
      final storage = MemorySettingsStorage({
        'weather.cities.v1': jsonEncode([brunswick.toJson(), null, null]),
      });

      await pumpHarness(
        tester,
        const WeatherWidget(),
        overrides: [
          settingsStorageProvider.overrideWithValue(storage),
          weatherForLocationProvider(brunswick).overrideWith((_) async =>
              WeatherForecast(
                temperatureF: 78.4,
                apparentF: 80.1,
                humidity: 56,
                windMph: 9.3,
                weatherCode: 2,
                isDay: true,
                observedAt: DateTime(2026, 5, 1, 14),
                daily: [
                  WeatherDayForecast(
                    date: DateTime(2026, 5, 1),
                    weatherCode: 2,
                    highF: 84,
                    lowF: 64,
                    apparentHighF: 86,
                    apparentLowF: 62,
                    precipProbabilityMax: 20,
                    windMaxMph: 12,
                    uvIndexMax: 7,
                    sunrise: DateTime(2026, 5, 1, 6, 42),
                    sunset: DateTime(2026, 5, 1, 20, 15),
                  ),
                  WeatherDayForecast(
                    date: DateTime(2026, 5, 2),
                    weatherCode: 0,
                    highF: 86,
                    lowF: 65,
                  ),
                  WeatherDayForecast(
                    date: DateTime(2026, 5, 3),
                    weatherCode: 61,
                    highF: 72,
                    lowF: 58,
                  ),
                ],
              )),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Brunswick'), findsOneWidget);
      expect(find.text('78°F'), findsOneWidget);
      expect(find.text('Partly cloudy'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      // Other two slots are still empty.
      expect(find.text('Add city'), findsNWidgets(2));
    });

    testWidgets('day chip opens detail sheet with extended forecast info',
        (tester) async {
      const brunswick = WeatherLocation(
        name: 'Brunswick',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 31.15,
        longitude: -81.50,
      );
      final storage = MemorySettingsStorage({
        'weather.cities.v1': jsonEncode([brunswick.toJson(), null, null]),
      });
      final tomorrowHours = [
        for (var h = 8; h <= 20; h++)
          WeatherHourForecast(
            time: DateTime(2026, 5, 2, h),
            weatherCode: h == 15 ? 95 : 61,
            temperatureF: 70 + h * 0.5,
            precipProbability: h == 15 ? 90 : 40,
            precipInches: h == 15 ? 0.1 : 0,
            windMph: 12,
            isDay: h >= 6 && h <= 19,
          ),
      ];

      await pumpHarness(
        tester,
        const WeatherWidget(),
        overrides: [
          settingsStorageProvider.overrideWithValue(storage),
          weatherForLocationProvider(brunswick).overrideWith((_) async =>
              WeatherForecast(
                temperatureF: 78,
                apparentF: 80,
                humidity: 56,
                windMph: 9,
                weatherCode: 2,
                isDay: true,
                observedAt: DateTime(2026, 5, 1, 14),
                alerts: const [
                  WeatherAlert(
                    event: 'Heat Advisory',
                    severity: 'Moderate',
                    headline: 'Heat Advisory until 8 PM EDT',
                  ),
                ],
                daily: [
                  WeatherDayForecast(
                    date: DateTime(2026, 5, 1),
                    weatherCode: 2,
                    highF: 84,
                    lowF: 64,
                    hourly: [
                      WeatherHourForecast(
                        time: DateTime(2026, 5, 1, 16),
                        weatherCode: 2,
                        temperatureF: 82,
                      ),
                    ],
                  ),
                  WeatherDayForecast(
                    date: DateTime(2026, 5, 2),
                    weatherCode: 61,
                    highF: 72,
                    lowF: 58,
                    precipProbabilityMax: 80,
                    precipInches: 0.25,
                    windMaxMph: 18,
                    uvIndexMax: 4,
                    sunrise: DateTime(2026, 5, 2, 6, 40),
                    sunset: DateTime(2026, 5, 2, 20, 16),
                    hourly: tomorrowHours,
                  ),
                ],
              )),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Heat Advisory'), findsOneWidget);

      await tester.tap(find.text('Tomorrow'));
      await tester.pumpAndSettle();

      expect(find.text('Hour by hour'), findsOneWidget);
      expect(find.text('Daily outlook'), findsOneWidget);
      expect(find.text('Precip chance'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Sunrise'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
    });

    testWidgets('shows error UI when the forecast call fails',
        (tester) async {
      const atlanta = WeatherLocation(
        name: 'Atlanta',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 33.75,
        longitude: -84.39,
      );
      final storage = MemorySettingsStorage({
        'weather.cities.v1': jsonEncode([atlanta.toJson(), null, null]),
      });

      await pumpHarness(
        tester,
        const WeatherWidget(),
        overrides: [
          settingsStorageProvider.overrideWithValue(storage),
          weatherForLocationProvider(atlanta).overrideWith(
              (_) => Future<WeatherForecast>.error('boom')),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Forecast unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('on phone swipes horizontally between city slots', (tester) async {
      const brunswick = WeatherLocation(
        name: 'Brunswick',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 31.15,
        longitude: -81.50,
      );
      const savannah = WeatherLocation(
        name: 'Savannah',
        admin1: 'Georgia',
        country: 'United States',
        latitude: 32.08,
        longitude: -81.09,
      );
      final storage = MemorySettingsStorage({
        'weather.cities.v1':
            jsonEncode([brunswick.toJson(), savannah.toJson(), null]),
      });
      final forecast = WeatherForecast(
        temperatureF: 78,
        apparentF: 80,
        humidity: 50,
        windMph: 8,
        weatherCode: 0,
        isDay: true,
        observedAt: DateTime(2026, 5, 1, 14),
        daily: const [],
      );

      await pumpHarness(
        tester,
        const WeatherWidget(),
        size: const Size(400, 900),
        overrides: [
          settingsStorageProvider.overrideWithValue(storage),
          weatherForLocationProvider(brunswick)
              .overrideWith((_) async => forecast),
          weatherForLocationProvider(savannah)
              .overrideWith((_) async => forecast),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Brunswick'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Savannah')).dx,
        greaterThan(200),
      );

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-380, 0),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Savannah')).dx,
        lessThan(50),
      );
    });
  });
}
