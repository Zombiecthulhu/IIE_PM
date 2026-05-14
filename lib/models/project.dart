import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Immutable representation of a row in the Baserow Projects table (749).
///
/// We capture both display values (e.g. `clientDisplay`) and link ids
/// (e.g. `clientId`) so child tabs can filter related tables.
class Project {
  const Project({
    required this.id,
    required this.projectNumber,
    required this.name,
    required this.client,
    required this.clientId,
    required this.status,
    required this.startDate,
    required this.targetCompletionDate,
    required this.projectManager,
    required this.pmId,
    required this.budgetedHours,
    required this.actualHours,
    required this.description,
    required this.contact,
    required this.contactId,
    required this.contractType,
    required this.contractAmount,
    required this.hasMaterial,
    required this.purchaseOrder,
    required this.city,
    required this.state,
    required this.workOrder,
    required this.payscale,
    required this.quoteIds,
    required this.hasOutageWork,
    required this.hasJobFolder,
    required this.photos,
  });

  final int id;
  final String projectNumber;
  final String name;
  final List<String> client;
  final int clientId;
  final String status;
  final String startDate;
  final String targetCompletionDate;
  final List<String> projectManager;
  final int pmId;
  final num budgetedHours;
  final num actualHours;
  final String description;
  final List<String> contact;
  final int contactId;
  final String contractType;
  final String contractAmount;
  final bool hasMaterial;
  final String purchaseOrder;
  final String city;
  final String state;
  final String workOrder;
  final String payscale;
  final List<int> quoteIds;
  final bool hasOutageWork;
  final bool hasJobFolder;
  final List<FileEntry> photos;

  String get clientDisplay => client.isEmpty ? '—' : client.join(', ');
  String get pmDisplay => projectManager.isEmpty ? '—' : projectManager.join(', ');
  String get contactDisplay => contact.isEmpty ? '—' : contact.join(', ');
  String get locationDisplay {
    final parts = [city, state].where((s) => s.isNotEmpty).toList();
    return parts.isEmpty ? '—' : parts.join(', ');
  }

  /// Natural-style comparator on `projectNumber` so e.g. "21-100" sorts after
  /// "21-99" instead of before, and "BCI-5005" groups with the BCI prefix.
  ///
  /// Splits each string into alternating digit/non-digit runs and compares
  /// digit runs as numbers, others case-insensitively.
  static int compareByJobNumber(Project a, Project b) =>
      _naturalCompare(a.projectNumber, b.projectNumber);

  /// Falls back to lexical comparison on the project name when numbers tie or
  /// are both blank.
  static int compareByJobNumberThenName(Project a, Project b) {
    final n = _naturalCompare(a.projectNumber, b.projectNumber);
    if (n != 0) return n;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: asInt(json['id']),
      projectNumber: asString(json['Project #']),
      name: asString(json['Project Name']),
      client: linkValues(json['Client']),
      clientId: firstLinkId(json['Client']),
      status: asString(json['Status']),
      startDate: asString(json['Start Date']),
      targetCompletionDate: asString(json['Target Completion Date']),
      projectManager: linkValues(json['Project Manager']),
      pmId: firstLinkId(json['Project Manager']),
      budgetedHours: asNum(json['Budgeted Hours']),
      actualHours: asNum(json['Actual Hours']),
      description: asString(json['Description']),
      contact: linkValues(json['Contact']),
      contactId: firstLinkId(json['Contact']),
      contractType: asString(json['Contract Type']),
      contractAmount: asString(json['Contract Amount']),
      hasMaterial: asBool(json['Material?']),
      purchaseOrder: asString(json['Purchase Order #']),
      city: asString(json['City']),
      state: asString(json['State']),
      workOrder: asString(json['Work Order #']),
      payscale: asString(json['Payscale']),
      quoteIds: linkIds(json['IIE Quote #']),
      hasOutageWork: asBool(json['2026 AO Outage Work']),
      hasJobFolder: asBool(json['Job Folder']),
      photos: parseFileField(json['Photos']),
    );
  }
}

int _naturalCompare(String a, String b) {
  // Empty values sort to the bottom so unfilled rows don't dominate the top.
  final ae = a.isEmpty;
  final be = b.isEmpty;
  if (ae && be) return 0;
  if (ae) return 1;
  if (be) return -1;

  final aSegs = _splitNatural(a.toLowerCase());
  final bSegs = _splitNatural(b.toLowerCase());
  final n = aSegs.length < bSegs.length ? aSegs.length : bSegs.length;
  for (var i = 0; i < n; i++) {
    final av = aSegs[i];
    final bv = bSegs[i];
    final aNum = int.tryParse(av);
    final bNum = int.tryParse(bv);
    final int cmp;
    if (aNum != null && bNum != null) {
      cmp = aNum.compareTo(bNum);
    } else {
      cmp = av.compareTo(bv);
    }
    if (cmp != 0) return cmp;
  }
  return aSegs.length.compareTo(bSegs.length);
}

List<String> _splitNatural(String s) {
  final out = <String>[];
  final buf = StringBuffer();
  bool? wasDigit;
  for (final ch in s.codeUnits) {
    final isDigit = ch >= 0x30 && ch <= 0x39;
    if (wasDigit != null && isDigit != wasDigit) {
      out.add(buf.toString());
      buf.clear();
    }
    buf.writeCharCode(ch);
    wasDigit = isDigit;
  }
  if (buf.isNotEmpty) out.add(buf.toString());
  return out;
}
