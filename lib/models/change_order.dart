import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Workflow state for a change order.
enum ChangeOrderStatus { draft, submitted, approved, rejected, voided }

ChangeOrderStatus changeOrderStatusFromString(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'submitted':
      return ChangeOrderStatus.submitted;
    case 'approved':
      return ChangeOrderStatus.approved;
    case 'rejected':
      return ChangeOrderStatus.rejected;
    case 'void':
    case 'voided':
      return ChangeOrderStatus.voided;
    default:
      return ChangeOrderStatus.draft;
  }
}

String changeOrderStatusLabel(ChangeOrderStatus s) {
  switch (s) {
    case ChangeOrderStatus.draft:
      return 'Draft';
    case ChangeOrderStatus.submitted:
      return 'Submitted';
    case ChangeOrderStatus.approved:
      return 'Approved';
    case ChangeOrderStatus.rejected:
      return 'Rejected';
    case ChangeOrderStatus.voided:
      return 'Void';
  }
}

/// Allowed next states from [from] (used to render status action buttons).
List<ChangeOrderStatus> changeOrderNextStatuses(ChangeOrderStatus from) {
  switch (from) {
    case ChangeOrderStatus.draft:
      return const [ChangeOrderStatus.submitted, ChangeOrderStatus.voided];
    case ChangeOrderStatus.submitted:
      return const [
        ChangeOrderStatus.approved,
        ChangeOrderStatus.rejected,
        ChangeOrderStatus.voided,
      ];
    case ChangeOrderStatus.rejected:
      return const [ChangeOrderStatus.submitted, ChangeOrderStatus.voided];
    case ChangeOrderStatus.approved:
      return const [ChangeOrderStatus.voided];
    case ChangeOrderStatus.voided:
      return const [];
  }
}

/// Row in Change Orders (793).
class ChangeOrder {
  const ChangeOrder({
    required this.id,
    required this.number,
    required this.title,
    required this.projectId,
    required this.status,
    required this.pricingMethod,
    required this.reason,
    required this.description,
    required this.costImpact,
    required this.scheduleImpactDays,
    required this.dateInitiated,
    required this.dateSubmitted,
    required this.dateApproved,
    required this.requestedById,
    required this.requestedBy,
    required this.approvedById,
    required this.approvedBy,
    required this.customerPo,
    required this.notes,
    required this.attachments,
    required this.createdOn,
  });

  final int id;
  final String number;
  final String title;
  final int projectId;
  final ChangeOrderStatus status;
  final String pricingMethod;
  final String reason;
  final String description;
  final num costImpact;
  final num scheduleImpactDays;
  final String dateInitiated;
  final String dateSubmitted;
  final String dateApproved;
  final int requestedById;
  final String requestedBy;
  final int approvedById;
  final String approvedBy;
  final String customerPo;
  final String notes;
  final List<FileEntry> attachments;
  final String createdOn;

  bool get isApproved => status == ChangeOrderStatus.approved;
  bool get isPending =>
      status == ChangeOrderStatus.draft ||
      status == ChangeOrderStatus.submitted;

  factory ChangeOrder.fromJson(Map<String, dynamic> json) {
    return ChangeOrder(
      id: asInt(json['id']),
      number: asString(json['Number']),
      title: asString(json['Title']),
      projectId: firstLinkId(json['Project']),
      status: changeOrderStatusFromString(asString(json['Status'])),
      pricingMethod: asString(json['Pricing Method']),
      reason: asString(json['Reason']),
      description: asString(json['Description']),
      costImpact: asNum(json['Cost Impact']),
      scheduleImpactDays: asNum(json['Schedule Impact Days']),
      dateInitiated: asString(json['Date Initiated']),
      dateSubmitted: asString(json['Date Submitted']),
      dateApproved: asString(json['Date Approved']),
      requestedById: firstLinkId(json['Requested By']),
      requestedBy: firstLinkValue(json['Requested By']),
      approvedById: firstLinkId(json['Approved By']),
      approvedBy: firstLinkValue(json['Approved By']),
      customerPo: asString(json['Customer PO #']),
      notes: asString(json['Notes']),
      attachments: parseFileField(json['Attachments']),
      createdOn: asString(json['Created On']),
    );
  }

  /// Concise field map for audit before/after snapshots.
  Map<String, dynamic> auditSnapshot() => {
        'Number': number,
        'Title': title,
        'Status': changeOrderStatusLabel(status),
        'Pricing Method': pricingMethod,
        'Reason': reason,
        'Cost Impact': costImpact,
        'Schedule Impact Days': scheduleImpactDays,
        'Date Submitted': dateSubmitted,
        'Date Approved': dateApproved,
        'Approved By': approvedBy,
      };
}
