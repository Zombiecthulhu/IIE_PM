import 'dart:convert';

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
              WeatherCurrent(
                temperatureF: 78.4,
                apparentF: 80.1,
                humidity: 56,
                windMph: 9.3,
                weatherCode: 2,
                isDay: true,
                todayHighF: 84.0,
                todayLowF: 64.0,
                observedAt: DateTime(2026, 5, 1, 14),
              )),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Brunswick'), findsOneWidget);
      expect(find.text('78°F'), findsOneWidget);
      expect(find.text('Partly cloudy'), findsOneWidget);
      // Other two slots are still empty.
      expect(find.text('Add city'), findsNWidgets(2));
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
              (_) => Future<WeatherCurrent>.error('boom')),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Forecast unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
