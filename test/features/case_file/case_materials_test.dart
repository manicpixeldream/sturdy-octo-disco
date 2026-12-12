import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/core/case_file_url.dart';
import 'package:gavel/data/models/case_file.dart';
import 'package:gavel/data/models/exhibit.dart';
import 'package:gavel/features/case_file/widgets/case_material_editor.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const url = 'https://drive.google.com/file/d/example/view';

  test('case material links round-trip and can be removed', () {
    final caseFile = CaseFile(
      id: 'case',
      title: 'Trial',
      summary: '',
      trialDate: DateTime.utc(2027),
    );
    const exhibit = Exhibit(
      id: 'exhibit',
      caseId: 'case',
      number: 1,
      title: 'Photo',
      description: 'Scene photo',
    );
    expect(CaseFile.fromMap(caseFile.toMap()).packetUrl, isNull);
    expect(Exhibit.fromMap(exhibit.toMap()).fileUrl, isNull);
    final linkedCase = caseFile.copyWith(packetUrl: url);
    final linkedExhibit = exhibit.copyWith(fileUrl: url);
    expect(CaseFile.fromMap(linkedCase.toMap()), linkedCase);
    expect(Exhibit.fromMap(linkedExhibit.toMap()), linkedExhibit);
    expect(linkedCase.copyWith(clearPacketUrl: true).toMap(), caseFile.toMap());
    expect(linkedExhibit.copyWith(clearFileUrl: true).toMap(), exhibit.toMap());
    expect(caseFile.copyWith(packetUrl: '').toMap(), caseFile.toMap());
    expect(exhibit.copyWith(fileUrl: '').toMap(), exhibit.toMap());
  });

  test('file links require HTTPS and reject oversized URLs', () {
    expect(parseCaseFileUrl(url), Uri.parse(url));
    for (final invalid in [
      'http://example.com/file',
      'https://',
      'https://user@example.com/file',
      'https://example.com/a b',
      'https://example.com/${'a' * 2048}',
    ]) {
      expect(parseCaseFileUrl(invalid), isNull, reason: invalid);
    }
  });

  testWidgets('a failed exhibit save keeps the form available for retry', (
    tester,
  ) async {
    final attempts = <(int?, String, String, String?)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CaseMaterialEditor(
                  title: 'Add exhibit',
                  addingExhibit: true,
                  save: (number, title, description, link) async {
                    attempts.add((number, title, description, link));
                    if (attempts.length == 1) throw StateError('Offline');
                  },
                ),
              ),
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    for (final (field, value) in [
      ('exhibit_number', '1'),
      ('exhibit_title', 'Photo'),
      ('exhibit_description', 'Scene photo'),
      ('case_material_url', url),
    ]) {
      final input = find.byKey(ValueKey(field));
      await tester.ensureVisible(input);
      await tester.enterText(input, value);
    }
    final save = find.byKey(const ValueKey('save_case_material'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Scene photo'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(attempts, [
      (1, 'Photo', 'Scene photo', url),
      (1, 'Photo', 'Scene photo', url),
    ]);
    expect(find.byType(CaseMaterialEditor), findsNothing);
  });
}
