import '../features/project/widgets/file_thumbnail.dart';
import 'baserow_parsing.dart';

/// Row in Documents (780).
class Document {
  const Document({
    required this.id,
    required this.title,
    required this.files,
    required this.projectId,
    required this.category,
    required this.description,
    required this.isCoverPhoto,
    required this.uploadedBy,
    required this.uploadDate,
    required this.folderId,
    required this.folderName,
  });

  final int id;
  final String title;
  final List<FileEntry> files;
  final int projectId;
  final String category;
  final String description;
  final bool isCoverPhoto;
  final String uploadedBy;
  final String uploadDate;
  final int folderId;
  final String folderName;

  FileEntry? get firstFile => files.isEmpty ? null : files.first;

  factory Document.fromJson(Map<String, dynamic> json) {
    return Document(
      id: asInt(json['id']),
      title: asString(json['Title']),
      files: parseFileField(json['File']),
      projectId: firstLinkId(json['Project']),
      category: asString(json['Category']),
      description: asString(json['Description']),
      isCoverPhoto: asBool(json['Is Cover Photo']),
      uploadedBy: firstLinkValue(json['Uploaded By']),
      uploadDate: asString(json['Upload Date']),
      folderId: firstLinkId(json['Folder']),
      folderName: firstLinkValue(json['Folder']),
    );
  }
}
