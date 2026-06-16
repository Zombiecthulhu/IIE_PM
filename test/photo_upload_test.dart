import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/data/baserow_client.dart';
import 'package:iie_pm/data/daily_reports_repository.dart';
import 'package:iie_pm/data/documents_repository.dart';
import 'package:iie_pm/data/file_uploader.dart';
import 'package:iie_pm/features/project/widgets/daily_report_form.dart';
import 'package:iie_pm/features/project/widgets/daily_report_view_dialog.dart';
import 'package:iie_pm/features/project/widgets/file_thumbnail.dart';
import 'package:iie_pm/features/project/widgets/photo_picker_field.dart';
import 'package:iie_pm/features/project/widgets/document_upload_dialog.dart';
import 'package:iie_pm/features/project/widgets/photo_upload_dialog.dart';
import 'package:iie_pm/models/daily_report.dart';
import 'package:iie_pm/models/document.dart';
import 'package:iie_pm/models/document_folder.dart';
import 'package:iie_pm/state/cross_project_providers.dart';
import 'package:iie_pm/state/project_data_providers.dart';

import 'auth_test_bypass.dart';
import 'test_helpers.dart';

class _FakeUploader extends FileUploader {
  _FakeUploader(ProviderContainer container, {this.shouldFail = false})
      : super(container.read(baserowClientProvider));
  bool shouldFail;
  final List<List<PickedPhoto>> calls = [];

  @override
  Future<List<UploadedFile>> uploadAll(List<PickedPhoto> photos) async {
    calls.add(List.of(photos));
    if (shouldFail) {
      throw UploadException(
        message: 'simulated upload failure',
        uploaded: const [],
        failedAt: 0,
      );
    }
    return [
      for (final p in photos)
        UploadedFile(
          name: 'srv-${p.name}',
          visibleName: p.name,
          url: 'https://example.com/${p.name}',
          mimeType: p.mimeType,
          isImage: true,
          size: p.size,
        ),
    ];
  }
}

class _FakeReportsRepo implements DailyReportsRepository {
  final List<DailyReportInput> created = [];

  @override
  Future<DailyReport> create(DailyReportInput input) async {
    created.add(input);
    return DailyReport(
      id: 1,
      date: input.date,
      projectId: input.projectId,
      weather: input.weather,
      temperature: input.temperature,
      workPerformed: input.workPerformed,
      equipmentUsed: input.equipmentUsed,
      materialDelivered: input.materialDelivered,
      manpower: input.manpower,
      crew: const [],
      visitors: input.visitors,
      safetyIncidents: input.safetyIncidents,
      delays: input.delays,
      workHours: input.workHours,
      percentComplete: input.percentComplete,
      submittedBy: '',
      notes: input.notes,
      createdOn: '',
      photos: const [],
    );
  }

  @override
  Future<List<DailyReport>> fetchByProject(int projectId) async => const [];
  @override
  Future<List<DailyReport>> fetchAll() async => const [];
}

class _FakeDocumentsRepo implements DocumentsRepository {
  final List<DocumentInput> created = [];

  @override
  Future<Document> create(DocumentInput input) async {
    created.add(input);
    return Document(
      id: 1,
      title: input.title,
      projectId: input.projectId,
      category: input.category,
      description: input.description,
      isCoverPhoto: input.isCoverPhoto,
      uploadDate: '',
      uploadedBy: '',
      files: const [],
      folderId: 0,
      folderName: '',
    );
  }

  @override
  Future<List<Document>> fetchByProject(int projectId) async => const [];
  @override
  Future<List<Document>> fetchAll({String? category}) async => const [];

  @override
  Future<Document> setFolder(
      {required int documentId, int? folderId}) async {
    return Document(
      id: documentId,
      title: '',
      projectId: 0,
      category: '',
      description: '',
      isCoverPhoto: false,
      uploadDate: '',
      uploadedBy: '',
      files: const [],
      folderId: folderId ?? 0,
      folderName: '',
    );
  }

  @override
  Future<Document> updateTitle({
    required int documentId,
    required String title,
  }) async {
    return Document(
      id: documentId,
      title: title,
      projectId: 0,
      category: '',
      description: '',
      isCoverPhoto: false,
      uploadDate: '',
      uploadedBy: '',
      files: const [],
      folderId: 0,
      folderName: '',
    );
  }

  @override
  Future<void> delete({required int documentId}) async {}
}

void main() {
  late ProviderContainer uploadTestContainer;

  setUp(() {
    uploadTestContainer =
        ProviderContainer(overrides: authTestBypassOverrides);
  });

  tearDown(() {
    uploadTestContainer.dispose();
  });

  group('UploadedFile', () {
    test('fromBaserow normalises descriptor JSON', () {
      final u = UploadedFile.fromBaserow(const {
        'name': 'abc.jpg',
        'original_name': 'photo.jpg',
        'url': 'https://files.example.com/abc.jpg',
        'mime_type': 'image/jpeg',
        'is_image': true,
        'size': 12345,
      });
      expect(u.name, 'abc.jpg');
      expect(u.visibleName, 'photo.jpg');
      expect(u.isImage, isTrue);
      expect(u.size, 12345);
    });

    test('falls back to name when original_name missing', () {
      final u = UploadedFile.fromBaserow(const {'name': 'abc.jpg'});
      expect(u.visibleName, 'abc.jpg');
      expect(u.isImage, isFalse);
      expect(u.size, 0);
    });

    test('toFileFieldEntry yields the shape Baserow expects', () {
      const u = UploadedFile(
        name: 'abc.jpg',
        visibleName: 'site-1.jpg',
        url: '',
        mimeType: 'image/jpeg',
        isImage: true,
        size: 1,
      );
      expect(u.toFileFieldEntry(), {
        'name': 'abc.jpg',
        'visible_name': 'site-1.jpg',
      });
    });
  });

  group('Body shapes', () {
    test('DailyReportInput.toBaserowBody attaches Photos when set', () {
      final input = DailyReportInput(
        projectId: 1,
        date: '2026-05-01',
        workPerformed: 'pulled wire',
        photos: const [
          UploadedFile(
            name: 'srv-1.jpg',
            visibleName: 'a.jpg',
            url: '',
            mimeType: 'image/jpeg',
            isImage: true,
            size: 1,
          ),
          UploadedFile(
            name: 'srv-2.jpg',
            visibleName: 'b.jpg',
            url: '',
            mimeType: 'image/jpeg',
            isImage: true,
            size: 1,
          ),
        ],
      );
      final body = input.toBaserowBody();
      expect(body['Photos'], [
        {'name': 'srv-1.jpg', 'visible_name': 'a.jpg'},
        {'name': 'srv-2.jpg', 'visible_name': 'b.jpg'},
      ]);
    });

    test('DailyReportInput.toBaserowBody omits Photos when empty', () {
      const input = DailyReportInput(
        projectId: 1,
        date: '2026-05-01',
        workPerformed: 'x',
      );
      expect(input.toBaserowBody().containsKey('Photos'), isFalse);
    });

    test('DocumentInput.toBaserowBody serialises File and Project links', () {
      final input = DocumentInput(
        title: 'Photos · 2026-05-01',
        projectId: 749,
        files: const [
          UploadedFile(
            name: 'srv-1.jpg',
            visibleName: 'a.jpg',
            url: '',
            mimeType: 'image/jpeg',
            isImage: true,
            size: 1,
          ),
        ],
        description: 'site walk',
      );
      final body = input.toBaserowBody();
      expect(body['Title'], 'Photos · 2026-05-01');
      expect(body['Project'], [749]);
      expect(body['Category'], 'Photos');
      expect(body['Description'], 'site walk');
      expect(body['Is Cover Photo'], false);
      expect(body['File'], [
        {'name': 'srv-1.jpg', 'visible_name': 'a.jpg'},
      ]);
    });
  });

  group('DailyReportFormDialog · photos', () {
    testWidgets(
        'submits picked photos through FileUploader and attaches descriptors to repo.create',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeReportsRepo();
      final uploader = _FakeUploader(uploadTestContainer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dailyReportsRepositoryProvider.overrideWithValue(repo),
            fileUploaderProvider.overrideWithValue(uploader),
            allEmployeesProvider.overrideWith((_) async => const []),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: _FormHarness(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<State>(
        find.byType(_FormHarness),
      ) as _FormHarnessState;
      state.injectPhotos([_samplePhoto1, _samplePhoto2]);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'What the crew did today'),
        'work',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pumpAndSettle();

      expect(uploader.calls, hasLength(1));
      expect(uploader.calls.single.map((p) => p.name).toList(),
          ['a.jpg', 'b.jpg']);
      expect(repo.created, hasLength(1));
      expect(repo.created.single.photos.map((p) => p.name).toList(),
          ['srv-a.jpg', 'srv-b.jpg']);
    });

    testWidgets('upload failure surfaces inline; repo is not called',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeReportsRepo();
      final uploader =
          _FakeUploader(uploadTestContainer, shouldFail: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dailyReportsRepositoryProvider.overrideWithValue(repo),
            fileUploaderProvider.overrideWithValue(uploader),
            allEmployeesProvider.overrideWith((_) async => const []),
          ],
          child: MaterialApp(
            home: Scaffold(body: _FormHarness()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state =
          tester.state<State>(find.byType(_FormHarness)) as _FormHarnessState;
      state.injectPhotos([_samplePhoto1]);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'What the crew did today'),
        'work',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pumpAndSettle();

      expect(repo.created, isEmpty);
      expect(find.textContaining('simulated upload failure'), findsOneWidget);
    });
  });

  group('PhotoUploadDialog', () {
    testWidgets('rejects submit with no photos picked', (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final docs = _FakeDocumentsRepo();
      final uploader = _FakeUploader(uploadTestContainer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            documentsRepositoryProvider.overrideWithValue(docs),
            fileUploaderProvider.overrideWithValue(uploader),
            foldersByProjectProvider(749)
                .overrideWith((_) async => <DocumentFolder>[]),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: PhotoUploadDialog(project: mkProject(id: 749)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Upload 0 photos'));
      await tester.pump();

      expect(find.textContaining('Pick at least one photo'), findsOneWidget);
      expect(uploader.calls, isEmpty);
      expect(docs.created, isEmpty);
    });

    testWidgets(
        'happy path: uploads selected photos and creates a Documents row',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final docs = _FakeDocumentsRepo();
      final uploader = _FakeUploader(uploadTestContainer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            documentsRepositoryProvider.overrideWithValue(docs),
            fileUploaderProvider.overrideWithValue(uploader),
            foldersByProjectProvider(749)
                .overrideWith((_) async => <DocumentFolder>[]),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: _PhotoUploadHarness(project: mkProject(id: 749)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<State>(find.byType(_PhotoUploadHarness))
          as _PhotoUploadHarnessState;
      state.injectPhotos([_samplePhoto1, _samplePhoto2]);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Upload 2 photos'));
      await tester.pumpAndSettle();

      expect(uploader.calls.single.length, 2);
      expect(docs.created, hasLength(1));
      final created = docs.created.single;
      expect(created.projectId, 749);
      expect(created.category, 'Photos');
      expect(created.files.map((f) => f.name).toList(),
          ['srv-a.jpg', 'srv-b.jpg']);
    });
  });

  group('DailyReportViewDialog', () {
    testWidgets('renders all populated fields and a photo gallery',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const report = DailyReport(
        id: 1,
        date: '2026-05-01',
        projectId: 749,
        weather: 'Clear',
        temperature: '72°F',
        workPerformed: 'Pulled wire to MCC-2',
        equipmentUsed: 'Scissor lift',
        materialDelivered: 'Conduit',
        manpower: 4,
        crew: ['Anthony', 'Bob'],
        visitors: 'GC walked through',
        safetyIncidents: 'None',
        delays: 'Material late',
        workHours: '7am – 3:30pm',
        percentComplete: 35,
        submittedBy: 'Anthony White',
        notes: 'Looking good',
        createdOn: '',
        photos: [
          FileEntry(
            name: 'a.jpg',
            url: 'https://example.com/a.jpg',
            mimeType: 'image/jpeg',
            thumbUrl: 'https://example.com/a-thumb.jpg',
            size: 1,
          ),
          FileEntry(
            name: 'b.jpg',
            url: 'https://example.com/b.jpg',
            mimeType: 'image/jpeg',
            thumbUrl: 'https://example.com/b-thumb.jpg',
            size: 1,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: authTestBypassOverrides,
          child: MaterialApp(
            home: Scaffold(
              body: DailyReportViewDialog(
                project: mkProject(id: 749, projectNumber: 'BCI-5005'),
                report: report,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('May 1, 2026'), findsOneWidget);
      expect(find.text('Pulled wire to MCC-2'), findsOneWidget);
      expect(find.text('Conduit'), findsOneWidget);
      expect(find.text('Scissor lift'), findsOneWidget);
      expect(find.text('Anthony, Bob'), findsOneWidget);
      expect(find.text('GC walked through'), findsOneWidget);
      expect(find.text('Material late'), findsOneWidget);
      expect(find.text('Looking good'), findsOneWidget);
      expect(find.text('Photos · 2'), findsOneWidget);
      expect(find.byType(FileThumbnail), findsNWidgets(2));
      expect(find.textContaining('Submitted by Anthony White'), findsOneWidget);
    });
  });
}

/// 1x1 transparent PNG — decodable by Flutter's image pipeline so test
/// thumbnails don't throw "Invalid image data" during pumpAndSettle.
final _png1x1 = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0xF8, 0x0F, 0x00, 0x00,
  0x01, 0x01, 0x01, 0x00, 0x9A, 0x9C, 0x18, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

final _samplePhoto1 = PickedPhoto(
  name: 'a.jpg',
  bytes: _png1x1,
  mimeType: 'image/jpeg',
);
final _samplePhoto2 = PickedPhoto(
  name: 'b.jpg',
  bytes: _png1x1,
  mimeType: 'image/jpeg',
);

/// Wraps [DailyReportFormDialog] so a test can reach into the dialog state
/// and inject already-picked photos without invoking the OS file picker.
class _FormHarness extends StatefulWidget {
  @override
  State<_FormHarness> createState() => _FormHarnessState();
}

class _FormHarnessState extends State<_FormHarness> {
  final GlobalKey _dialogKey = GlobalKey();

  void injectPhotos(List<PickedPhoto> photos) {
    final dialog = _dialogKey.currentState;
    if (dialog == null) return;
    (dialog as dynamic).debugAddPhotos(photos);
  }

  @override
  Widget build(BuildContext context) {
    return DailyReportFormDialog(key: _dialogKey, project: mkProject(id: 1));
  }
}

class _PhotoUploadHarness extends StatefulWidget {
  const _PhotoUploadHarness({required this.project});
  final dynamic project;

  @override
  State<_PhotoUploadHarness> createState() => _PhotoUploadHarnessState();
}

class _PhotoUploadHarnessState extends State<_PhotoUploadHarness> {
  final GlobalKey _dialogKey = GlobalKey();

  void injectPhotos(List<PickedPhoto> photos) {
    final dialog = _dialogKey.currentState;
    if (dialog == null) return;
    (dialog as dynamic).debugAddPhotos(photos);
  }

  @override
  Widget build(BuildContext context) {
    return DocumentUploadDialog(
      key: _dialogKey,
      project: widget.project,
      mode: UploadDialogMode.photos,
    );
  }
}
