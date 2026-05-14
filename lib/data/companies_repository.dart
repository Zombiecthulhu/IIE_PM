import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/company.dart';
import 'baserow_client.dart';

final companiesRepositoryProvider = Provider<CompaniesRepository>(
  (ref) => CompaniesRepository(ref.watch(baserowClientProvider)),
);

class CompanyInput {
  const CompanyInput({
    required this.name,
    this.phone = '',
    this.billingAddress = '',
    this.active = true,
  });

  final String name;
  final String phone;
  final String billingAddress;
  final bool active;

  Map<String, dynamic> toBaserowBody() {
    return {
      'Company Name': name,
      if (phone.isNotEmpty) 'Phone number': phone,
      if (billingAddress.isNotEmpty) 'Billing Address': billingAddress,
      'Active': active,
    };
  }
}

class CompaniesRepository {
  CompaniesRepository(this._client);
  final BaserowClient _client;

  Future<List<Company>> fetchAll() async {
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.companiesTableId),
      query: {'order_by': 'Company Name'},
    );
    return rows.map(Company.fromJson).toList();
  }

  Future<Company> create(CompanyInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.companiesTableId),
      input.toBaserowBody(),
    );
    return Company.fromJson(created);
  }
}
