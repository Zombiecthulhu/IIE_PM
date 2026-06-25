import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

abstract final class KioskHiveKeys {
  static const active = 'kiosk_mode_active';
  static const workDate = 'kiosk_work_date';
}

class KioskModeState {
  const KioskModeState({
    this.active = false,
    this.workDateYmd = '',
  });

  final bool active;
  final String workDateYmd;

  KioskModeState copyWith({bool? active, String? workDateYmd}) {
    return KioskModeState(
      active: active ?? this.active,
      workDateYmd: workDateYmd ?? this.workDateYmd,
    );
  }
}

class KioskModeNotifier extends Notifier<KioskModeState> {
  Box<String> get _box => Hive.box<String>('settings');

  @override
  KioskModeState build() {
    final active = _box.get(KioskHiveKeys.active) == '1';
    final ymd = _box.get(KioskHiveKeys.workDate)?.trim() ?? '';
    return KioskModeState(active: active, workDateYmd: ymd);
  }

  Future<void> enter({String? workDateYmd}) async {
    final ymd = workDateYmd ?? _todayYmd();
    await _box.put(KioskHiveKeys.active, '1');
    await _box.put(KioskHiveKeys.workDate, ymd);
    state = KioskModeState(active: true, workDateYmd: ymd);
  }

  Future<void> exit() async {
    await _box.delete(KioskHiveKeys.active);
    state = state.copyWith(active: false);
  }

  Future<void> setWorkDate(String ymd) async {
    await _box.put(KioskHiveKeys.workDate, ymd);
    state = state.copyWith(workDateYmd: ymd);
  }

  String _todayYmd() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }
}

final kioskModeProvider =
    NotifierProvider<KioskModeNotifier, KioskModeState>(
  KioskModeNotifier.new,
);
