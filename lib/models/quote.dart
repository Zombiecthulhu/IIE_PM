import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Row in Quotes / Bids (764). Linked to Customers (746) and Projects (749).
class Quote {
  const Quote({
    required this.id,
    required this.quoteNumber,
    required this.customer,
    required this.awarded,
    required this.date,
    required this.contacts,
    required this.description,
    required this.quoteTypes,
    required this.quoteTotal,
    required this.quoteAttachments,
    required this.poAttachments,
    required this.jobIds,
    required this.changeOrders,
    required this.notes,
    required this.bidDocuments,
    required this.bidMeeting,
    required this.bidDueDate,
    required this.status,
  });

  final int id;
  final String quoteNumber;
  final String customer;
  final bool awarded;
  final String date;
  final List<String> contacts;
  final String description;
  final List<String> quoteTypes;
  final num quoteTotal;
  final List<FileEntry> quoteAttachments;
  final List<FileEntry> poAttachments;
  final List<int> jobIds;
  final List<String> changeOrders;
  final String notes;
  final List<FileEntry> bidDocuments;
  final String bidMeeting;
  final String bidDueDate;
  final String status;

  factory Quote.fromJson(Map<String, dynamic> json) {
    return Quote(
      id: asInt(json['id']),
      quoteNumber: asString(json['IIE Quote #']),
      customer: firstLinkValue(json['Customer']),
      awarded: asBool(json['Awarded']),
      date: asString(json['Date']),
      contacts: linkValues(json['Contacts']),
      description: asString(json['Description']),
      quoteTypes: linkValues(json['Quote Type']),
      quoteTotal: asNum(json['Quote Total']),
      quoteAttachments: parseFileField(json['Quote Attachment']),
      poAttachments: parseFileField(json['PO Attachment']),
      jobIds: linkIds(json['Job #']),
      changeOrders: linkValues(json['C/O']),
      notes: asString(json['Notes']),
      bidDocuments: parseFileField(json['Bid Documents']),
      bidMeeting: asString(json['Bid Meeting']),
      bidDueDate: asString(json['Bid Due Date']),
      status: asString(json['Status']),
    );
  }
}
