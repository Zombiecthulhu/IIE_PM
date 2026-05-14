import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/fuel_card.dart';
import 'baserow_client.dart';

final fuelCardsRepositoryProvider = Provider<FuelCardsRepository>(
  (ref) => FuelCardsRepository(ref.watch(baserowClientProvider)),
);

class FuelCardsRepository {
  FuelCardsRepository(this._client);
  final BaserowClient _client;

  Future<List<FuelCard>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.fuelCardsTableId),
      query: const {},
    );
    return rows.map(FuelCard.fromJson).toList();
  }
}
