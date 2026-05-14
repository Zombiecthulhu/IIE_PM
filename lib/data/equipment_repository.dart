import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/equipment.dart';
import 'baserow_client.dart';

final equipmentRepositoryProvider = Provider<EquipmentRepository>(
  (ref) => EquipmentRepository(ref.watch(baserowClientProvider)),
);

class EquipmentRepository {
  EquipmentRepository(this._client);
  final BaserowClient _client;

  Future<List<Equipment>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.equipmentTableId),
      query: {'order_by': 'Name'},
    );
    return rows.map(Equipment.fromJson).toList();
  }
}
