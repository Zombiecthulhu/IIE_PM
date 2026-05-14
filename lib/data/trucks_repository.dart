import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/truck.dart';
import 'baserow_client.dart';

final trucksRepositoryProvider = Provider<TrucksRepository>(
  (ref) => TrucksRepository(ref.watch(baserowClientProvider)),
);

class TrucksRepository {
  TrucksRepository(this._client);
  final BaserowClient _client;

  Future<List<Truck>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.trucksTableId),
      query: {'order_by': 'Truck #'},
    );
    return rows.map(Truck.fromJson).toList();
  }
}
