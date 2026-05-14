import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../models/contact.dart';
import 'baserow_client.dart';

final contactsRepositoryProvider = Provider<ContactsRepository>(
  (ref) => ContactsRepository(ref.watch(baserowClientProvider)),
);

class ContactInput {
  const ContactInput({
    required this.firstName,
    required this.lastName,
    required this.companyId,
    this.phone = '',
    this.email = '',
    this.active = true,
  });

  final String firstName;
  final String lastName;
  final int companyId;
  final String phone;
  final String email;
  final bool active;

  Map<String, dynamic> toBaserowBody() {
    return {
      'First Name': firstName,
      'Last Name': lastName,
      'Company': [companyId],
      if (phone.isNotEmpty) 'Phone number': phone,
      if (email.isNotEmpty) 'Email': email,
      'Active': active,
    };
  }
}

class ContactsRepository {
  ContactsRepository(this._client);
  final BaserowClient _client;

  /// Contacts at a Company (746). The project's `Client` link_row resolves
  /// to a company id which we pass here. Use 0 to fetch all contacts.
  Future<List<Contact>> fetchByCompany(int companyId) async {
    final query = <String, dynamic>{'order_by': 'First Name'};
    if (companyId > 0) {
      query['filter__Company__link_row_has'] = '$companyId';
    }
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.contactsTableId),
      query: query,
    );
    return rows.map(Contact.fromJson).toList();
  }

  Future<Contact?> fetchById(int id) async {
    if (id <= 0) return null;
    final rows = await _client.getRows(
      AppConstants.tableRowsEndpoint(AppConstants.contactsTableId),
      query: {'filter__id__equal': '$id'},
    );
    if (rows.isEmpty) return null;
    return Contact.fromJson(rows.first);
  }

  Future<Contact> create(ContactInput input) async {
    final created = await _client.createRow(
      AppConstants.tableRowsEndpoint(AppConstants.contactsTableId),
      input.toBaserowBody(),
    );
    return Contact.fromJson(created);
  }
}
