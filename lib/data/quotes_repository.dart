import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/quote.dart';
import 'baserow_client.dart';

final quotesRepositoryProvider = Provider<QuotesRepository>(
  (ref) => QuotesRepository(ref.watch(baserowClientProvider)),
);

class QuotesRepository {
  QuotesRepository(this._client);
  final BaserowClient _client;

  /// Quotes (764) where the `Job #` link_row points at the given project.
  Future<List<Quote>> fetchByProject(int projectId) async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.quotesTableId),
      query: {
        'filter__Job #__link_row_has': '$projectId',
        'order_by': '-Date',
      },
    );
    return rows.map(Quote.fromJson).toList();
  }
}
