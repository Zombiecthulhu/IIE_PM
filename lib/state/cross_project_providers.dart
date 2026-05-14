import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_repository.dart';
import '../data/companies_repository.dart';
import '../data/contacts_repository.dart';
import '../data/daily_reports_repository.dart';
import '../data/documents_repository.dart';
import '../data/employees_repository.dart';
import '../data/equipment_repository.dart';
import '../data/fuel_cards_repository.dart';
import '../data/punchlist_repository.dart';
import '../data/time_repository.dart';
import '../data/trucks_repository.dart';
import '../models/calendar_event.dart';
import '../models/company.dart';
import '../models/contact.dart';
import '../models/daily_report.dart';
import '../models/document.dart';
import '../models/employee.dart';
import '../models/equipment.dart';
import '../models/fuel_card.dart';
import '../models/punchlist_item.dart';
import '../models/project.dart';
import '../models/time_entry_line.dart';
import '../models/truck.dart';
import 'projects_provider.dart';

/// Cross-project FutureProviders used by the Menu module pages. Each fans out
/// to a `fetchAll(...)` on the corresponding repository.

final allDailyReportsProvider = FutureProvider<List<DailyReport>>((ref) {
  return ref.watch(dailyReportsRepositoryProvider).fetchAll();
});

final allDocumentsProvider = FutureProvider<List<Document>>((ref) {
  return ref.watch(documentsRepositoryProvider).fetchAll();
});

final allTimeEntriesProvider = FutureProvider<List<TimeEntryLine>>((ref) {
  return ref.watch(timeRepositoryProvider).fetchAll();
});

final allCalendarEventsProvider = FutureProvider<List<CalendarEvent>>((ref) {
  return ref.watch(calendarRepositoryProvider).fetchAll();
});

final allPunchlistProvider = FutureProvider<List<PunchlistItem>>((ref) {
  return ref.watch(punchlistRepositoryProvider).fetchAll();
});

final allEmployeesProvider = FutureProvider<List<Employee>>((ref) {
  return ref.watch(employeesRepositoryProvider).fetchAll();
});

final allCompaniesProvider = FutureProvider<List<Company>>((ref) {
  return ref.watch(companiesRepositoryProvider).fetchAll();
});

final allContactsProvider = FutureProvider<List<Contact>>((ref) {
  return ref.watch(contactsRepositoryProvider).fetchByCompany(0);
});

final allTrucksProvider = FutureProvider<List<Truck>>((ref) {
  return ref.watch(trucksRepositoryProvider).fetchAll();
});

final allEquipmentProvider = FutureProvider<List<Equipment>>((ref) {
  return ref.watch(equipmentRepositoryProvider).fetchAll();
});

final allFuelCardsProvider = FutureProvider<List<FuelCard>>((ref) {
  return ref.watch(fuelCardsRepositoryProvider).fetchAll();
});

/// Map of project.id -> Project, derived from `projectsProvider`. Cross-project
/// pages use this to render a job-# tag next to each row that carries only a
/// project id (e.g. daily reports, time entries).
final projectByIdProvider = FutureProvider<Map<int, Project>>((ref) async {
  final list = await ref.watch(projectsProvider.future);
  return {for (final p in list) p.id: p};
});
