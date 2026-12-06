import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gavel/features/captain/captain_page.dart';
import 'package:gavel/features/captain/mock_captain_repository.dart';

void main() {
  testWidgets(
    'captain creates a team, manages invites, and accepts a pending member',
    (tester) async {
      final repository = MockCaptainRepository();
      String? openedTeam;
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        CaptainPage(
          repository: repository,
          openTeam: (id) => openedTeam = id,
          onBack: () {},
          joinAsMember: () {},
          signOut: () async {},
          inviteBase: Uri.parse('https://example.test/'),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('captain_team_name')),
        'Mock Trial Team',
      );
      await tester.enterText(
        find.byKey(const ValueKey('captain_case_title')),
        'State v. Harmon',
      );
      Future<void> click(String id) async {
        final button = find.byKey(ValueKey(id));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await click('captain_create_team');
      expect(openedTeam, 'team_1');
      expect(find.text('Mock Trial Team'), findsOneWidget);
      await click('captain_invite_team_1');
      final code = repository.invites['team_1']!.single.code;
      expect(find.textContaining('example.test/?invite=$code'), findsOneWidget);
      await click('captain_deactivate_$code');
      expect(repository.invites['team_1']!.single.active, isFalse);
      repository.pending['team_1'] = [(uid: 'reader', name: 'New member')];
      await click('captain_refresh_team_1');
      await click('captain_accept_reader');
      expect(repository.pending['team_1'], isEmpty);
      expect(repository.roster['team_1']!.last.uid, 'reader');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
