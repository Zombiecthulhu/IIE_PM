import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/employee.dart';
import 'baserow_client.dart';

final employeesRepositoryProvider = Provider<EmployeesRepository>(
  (ref) => EmployeesRepository(ref.watch(baserowClientProvider)),
);

class EmployeesRepository {
  EmployeesRepository(this._client);
  final BaserowClient _client;

  Future<List<Employee>> fetchAll({bool activeOnly = false}) async {
    final query = <String, dynamic>{'order_by': 'First Name'};
    if (activeOnly) {
      query['filter__Active__boolean'] = 'true';
    }
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.employeesTableId),
      query: query,
    );
    return rows.map(Employee.fromJson).toList();
  }
}
