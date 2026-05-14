import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'weather_settings_provider.dart';

const _dashboardCardsKey = 'dashboard.cards.v1';

enum DashboardCardId {
  monthlyCalendar('Monthly Calendar'),
  upcoming('Upcoming Schedule'),
  punchlist('Punchlist Snapshot'),
  projects('Active Projects'),
  reports('Recent Daily Reports');

  const DashboardCardId(this.label);
  final String label;
}

class DashboardCardsNotifier extends StateNotifier<Set<DashboardCardId>> {
  DashboardCardsNotifier(this._storage) : super(_load(_storage));

  final SettingsStorage _storage;

  static Set<DashboardCardId> _load(SettingsStorage storage) {
    final raw = storage.readString(_dashboardCardsKey);
    if (raw == null || raw.isEmpty) return DashboardCardId.values.toSet();
    try {
      final names = (jsonDecode(raw) as List).whereType<String>().toSet();
      final parsed = DashboardCardId.values
          .where((c) => names.contains(c.name))
          .toSet();
      return parsed.isEmpty ? DashboardCardId.values.toSet() : parsed;
    } catch (_) {
      return DashboardCardId.values.toSet();
    }
  }

  Future<void> toggle(DashboardCardId id, bool enabled) async {
    final next = {...state};
    if (enabled) {
      next.add(id);
    } else {
      next.remove(id);
    }
    if (next.isEmpty) return;
    state = next;
    await _persist();
  }

  Future<void> resetDefaults() async {
    state = DashboardCardId.values.toSet();
    await _persist();
  }

  Future<void> _persist() async {
    await _storage.writeString(
      _dashboardCardsKey,
      jsonEncode(state.map((e) => e.name).toList()),
    );
  }
}

final dashboardCardsProvider =
    StateNotifierProvider<DashboardCardsNotifier, Set<DashboardCardId>>((ref) {
      return DashboardCardsNotifier(ref.watch(settingsStorageProvider));
    });
