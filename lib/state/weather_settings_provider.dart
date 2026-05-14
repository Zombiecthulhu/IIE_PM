import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../models/weather.dart';

/// Tiny storage interface so tests can provide an in-memory fake without
/// touching Hive / IndexedDB / disk.
abstract class SettingsStorage {
  String? readString(String key);
  Future<void> writeString(String key, String value);
}

class HiveSettingsStorage implements SettingsStorage {
  HiveSettingsStorage(this._box);
  final Box<String> _box;

  @override
  String? readString(String key) => _box.get(key);

  @override
  Future<void> writeString(String key, String value) =>
      _box.put(key, value);
}

class MemorySettingsStorage implements SettingsStorage {
  MemorySettingsStorage([Map<String, String>? seed])
      : _store = {...?seed};
  final Map<String, String> _store;

  @override
  String? readString(String key) => _store[key];

  @override
  Future<void> writeString(String key, String value) async {
    _store[key] = value;
  }
}

/// Resolves to the live Hive-backed storage by default. If the box isn't
/// open (e.g. unit tests that don't run `main`, or a startup race), falls
/// back to ephemeral in-memory storage so the app never crashes on read.
/// Tests can override this with `MemorySettingsStorage` for full control.
final settingsStorageProvider = Provider<SettingsStorage>((ref) {
  if (Hive.isBoxOpen('settings')) {
    return HiveSettingsStorage(Hive.box<String>('settings'));
  }
  return MemorySettingsStorage();
});

const _weatherCitiesKey = 'weather.cities.v1';

/// Holds the user's chosen weather cities. Always exactly 3 slots; an empty
/// slot is represented by `null`. Persisted as JSON in `SettingsStorage`.
class WeatherCitiesNotifier
    extends StateNotifier<List<WeatherLocation?>> {
  WeatherCitiesNotifier(this._storage) : super(_load(_storage));

  final SettingsStorage _storage;

  static List<WeatherLocation?> _load(SettingsStorage storage) {
    final raw = storage.readString(_weatherCitiesKey);
    if (raw == null || raw.isEmpty) {
      return List<WeatherLocation?>.filled(3, null, growable: false);
    }
    try {
      final list = (jsonDecode(raw) as List).cast<dynamic>();
      final result = List<WeatherLocation?>.filled(3, null, growable: false);
      for (var i = 0; i < list.length && i < 3; i++) {
        final entry = list[i];
        if (entry is Map<String, dynamic>) {
          result[i] = WeatherLocation.fromJson(entry);
        }
      }
      return result;
    } catch (_) {
      return List<WeatherLocation?>.filled(3, null, growable: false);
    }
  }

  Future<void> setSlot(int index, WeatherLocation? loc) async {
    if (index < 0 || index >= 3) return;
    final next = List<WeatherLocation?>.from(state);
    next[index] = loc;
    state = next;
    await _persist();
  }

  Future<void> clearSlot(int index) => setSlot(index, null);

  Future<void> _persist() async {
    final encoded = state.map((c) => c?.toJson()).toList();
    await _storage.writeString(_weatherCitiesKey, jsonEncode(encoded));
  }
}

final weatherCitiesProvider = StateNotifierProvider<WeatherCitiesNotifier,
    List<WeatherLocation?>>((ref) {
  return WeatherCitiesNotifier(ref.watch(settingsStorageProvider));
});
