import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Row in Punchlist Items (781).
class PunchlistItem {
  const PunchlistItem({
    required this.id,
    required this.title,
    required this.projectId,
    required this.status,
    required this.priority,
    required this.assignedTo,
    required this.location,
    required this.description,
    required this.dueDate,
    required this.beforePhotos,
    required this.afterPhotos,
    required this.completedDate,
    required this.createdBy,
  });

  final int id;
  final String title;
  final int projectId;
  final String status;
  final String priority;
  final String assignedTo;
  final String location;
  final String description;
  final String dueDate;
  final List<FileEntry> beforePhotos;
  final List<FileEntry> afterPhotos;
  final String completedDate;
  final String createdBy;

  factory PunchlistItem.fromJson(Map<String, dynamic> json) {
    return PunchlistItem(
      id: asInt(json['id']),
      title: asString(json['Title']),
      projectId: firstLinkId(json['Project']),
      status: asString(json['Status']),
      priority: asString(json['Priority']),
      assignedTo: firstLinkValue(json['Assigned To']),
      location: asString(json['Location']),
      description: asString(json['Description']),
      dueDate: asString(json['Due Date']),
      beforePhotos: parseFileField(json['Before Photo']),
      afterPhotos: parseFileField(json['After Photo']),
      completedDate: asString(json['Completed Date']),
      createdBy: firstLinkValue(json['Created By']),
    );
  }
}
