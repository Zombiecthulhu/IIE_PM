import 'baserow_parsing.dart';
import 'document.dart';

/// Row in Document Folders (783). `Parent` is a self-link for nested folders
/// (e.g. Drawings → Revisions → Rev C).
class DocumentFolder {
  const DocumentFolder({
    required this.id,
    required this.name,
    required this.projectId,
    required this.parentId,
  });

  final int id;
  final String name;
  final int projectId;
  /// 0 when this folder is at project root.
  final int parentId;

  factory DocumentFolder.fromJson(Map<String, dynamic> json) {
    return DocumentFolder(
      id: asInt(json['id']),
      name: asString(json['Name']),
      projectId: firstLinkId(json['Project']),
      parentId: firstLinkId(json['Parent']),
    );
  }
}

extension DocumentFolderTree on List<DocumentFolder> {
  /// Roots have `parentId == 0` (or missing parent in API).
  List<DocumentFolder> get roots =>
      where((f) => f.parentId == 0).toList()..sortByName();

  List<DocumentFolder> childrenOf(int parentId) {
    final list = where((f) => f.parentId == parentId).toList()..sortByName();
    return list;
  }

  /// Bread-crumb path labels from root to [folderId], inclusive.
  List<String> pathLabelsFor(int folderId) {
    if (folderId == 0) return const [];
    final byId = {for (final f in this) f.id: f};
    final names = <String>[];
    var id = folderId;
    final guard = <int>{};
    while (id != 0 && byId.containsKey(id) && !guard.contains(id)) {
      guard.add(id);
      final f = byId[id]!;
      names.add(f.name);
      id = f.parentId;
    }
    return names.reversed.toList();
  }

  /// This folder and every descendant folder id (for filtering documents).
  Set<int> subtreeFolderIds(int folderId) {
    final out = <int>{folderId};
    void walk(int pid) {
      for (final c in where((f) => f.parentId == pid)) {
        if (out.add(c.id)) walk(c.id);
      }
    }
    walk(folderId);
    return out;
  }
}

/// Documents visible for a folder scope: all items at root, or only direct
/// children when scoped to a specific folder (subfolder files stay hidden).
extension DocumentListScope on List<Document> {
  List<Document> forFolderScope(int? scopeId) {
    if (scopeId == null) return this;
    return where((d) => d.folderId == scopeId).toList();
  }
}

extension on List<DocumentFolder> {
  void sortByName() {
    sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}
