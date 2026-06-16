import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_repository.dart';
import '../data/contacts_repository.dart';
import '../data/daily_reports_repository.dart';
import '../data/document_folders_repository.dart';
import '../data/documents_repository.dart';
import '../data/punchlist_repository.dart';
import '../data/quotes_repository.dart';
import '../data/time_repository.dart';
import '../data/toolbox_talk_topics_repository.dart';
import '../data/toolbox_talks_repository.dart';
import '../models/calendar_event.dart';
import '../models/contact.dart';
import '../models/daily_report.dart';
import '../models/document.dart';
import '../models/document_folder.dart';
import '../models/punchlist_item.dart';
import '../models/quote.dart';
import '../models/time_entry_line.dart';
import '../models/toolbox_talk.dart';
import '../models/toolbox_talk_topic.dart';

/// All `FutureProvider.family<List<T>, int projectId>` declarations live here
/// so individual tab files don't need to import six different providers.

final reportsByProjectProvider =
    FutureProvider.family<List<DailyReport>, int>((ref, id) {
  return ref.watch(dailyReportsRepositoryProvider).fetchByProject(id);
});

final documentsByProjectProvider =
    FutureProvider.family<List<Document>, int>((ref, id) {
  return ref.watch(documentsRepositoryProvider).fetchByProject(id);
});

final foldersByProjectProvider =
    FutureProvider.family<List<DocumentFolder>, int>((ref, id) {
  return ref.watch(documentFoldersRepositoryProvider).fetchByProject(id);
});

final timeByProjectProvider =
    FutureProvider.family<List<TimeEntryLine>, int>((ref, id) {
  return ref.watch(timeRepositoryProvider).fetchByProject(id);
});

final calendarByProjectProvider =
    FutureProvider.family<List<CalendarEvent>, int>((ref, id) {
  return ref.watch(calendarRepositoryProvider).fetchByProject(id);
});

final quotesByProjectProvider =
    FutureProvider.family<List<Quote>, int>((ref, id) {
  return ref.watch(quotesRepositoryProvider).fetchByProject(id);
});

final punchlistByProjectProvider =
    FutureProvider.family<List<PunchlistItem>, int>((ref, id) {
  return ref.watch(punchlistRepositoryProvider).fetchByProject(id);
});

final toolboxTalksByProjectProvider =
    FutureProvider.family<List<ToolboxTalk>, int>((ref, id) {
  return ref.watch(toolboxTalksRepositoryProvider).fetchByProject(id);
});

final toolboxTalkTopicsProvider = FutureProvider<List<ToolboxTalkTopic>>((ref) {
  return ref.watch(toolboxTalkTopicsRepositoryProvider).fetchActive();
});

/// Contacts are filtered by the project's Client (Company) link, not a
/// Project link, so this family is keyed by company id rather than project id.
final contactsByCompanyProvider =
    FutureProvider.family<List<Contact>, int>((ref, id) {
  return ref.watch(contactsRepositoryProvider).fetchByCompany(id);
});
