import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/app.dart';
import 'package:gavel/data/mock/mock_schedule_repository.dart';
import 'package:gavel/data/models/practice_session.dart';
import 'package:gavel/features/account/account_gate.dart';
import 'package:gavel/features/account/account_session.dart';
import 'package:gavel/features/captain/mock_captain_repository.dart';
import 'package:material_ui/material_ui.dart';

class _Session implements AccountSession {
  final auth = StreamController<Account?>();
  final teams = <String, StreamController<TeamMembership>>{};
  final joins = <(String, String)>[];

  @override
  Stream<Account?> accounts() => auth.stream;

  @override
  Stream<TeamMembership> membership(String uid) => confirmedMembership(
    teams.putIfAbsent(uid, StreamController<TeamMembership>.broadcast).stream,
  );

  @override
  Future<String> joinTeam(
    String uid,
    String code, {
    String? displayName,
  }) async {
    joins.add((uid, code));
    if (code == 'invalidcode0000000000000000') throw const InviteUnavailable();
    final second = code == 'second-invite000000000000000';
    teams[uid]!.add((
      teamIds: ['trial-team', if (second) 'second-team'],
      cached: false,
    ));
    return second ? 'second-team' : 'trial-team';
  }

  var googleAttempts = 0;

  @override
  bool get supportsGoogleSignIn => true;

  @override
  Future<void> signInWithGoogle() async {
    if (++googleAttempts == 1) {
      throw FirebaseAuthException(code: 'popup-blocked');
    }
    auth.add((uid: 'google', email: 'student@example.com', verified: true));
  }

  @override
  Future<void> signOut() async => auth.add(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('switching teams or accounts replaces workspace notices', (
    tester,
  ) async {
    final session = _Session();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await session.auth.close();
      for (final team in session.teams.values) {
        await team.close();
      }
    });
    late VoidCallback switchTeams;
    final startsAt = DateTime.now().add(const Duration(hours: 1));
    await tester.pumpWidget(
      AccountGate(
        session: session,
        workspace: (_, _, _) => throw StateError('Expected team switcher'),
        captainWorkspace: (account, team, cached, switcher, dashboard) {
          switchTeams = switcher;
          return GavelApp(
            sharedMemberId: account.uid,
            scheduleRepository: MockScheduleRepository([
              PracticeSession(
                id: 'same',
                title: '${account.uid}/$team',
                startsAt: startsAt,
                durationMinutes: 30,
                location: 'School',
                participantIds: [account.uid],
              ),
            ]),
          );
        },
      ),
    );
    Future<void> signIn(String uid, List<String> teams) async {
      session.auth.add((uid: uid, email: '$uid@example.com', verified: true));
      await tester.pump();
      await tester.pump();
      session.teams[uid]!.add((teamIds: teams, cached: false));
      await tester.pumpAndSettle();
    }

    Future<void> openNotices() async {
      final button = find.byKey(const ValueKey('team_notifications'));
      expect(
        find.descendant(of: button, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await signIn('tm_sofia', ['a', 'b']);
    await openNotices();
    expect(find.text('Upcoming practice: tm_sofia/a'), findsOneWidget);
    switchTeams();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('switch_team_b')));
    await tester.pumpAndSettle();
    await openNotices();
    expect(find.text('Upcoming practice: tm_sofia/a'), findsNothing);
    expect(find.text('Upcoming practice: tm_sofia/b'), findsOneWidget);
    await signIn('tm_other', ['b']);
    await openNotices();
    expect(find.text('Upcoming practice: tm_sofia/b'), findsNothing);
    expect(find.text('Upcoming practice: tm_other/b'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('dismiss_notice_practice_same')),
    );
    await tester.pumpAndSettle();
    expect(find.text('You’re all caught up.'), findsOneWidget);
    await tester.tapAt(const Offset(400, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('team_notifications')), findsNothing);
  });

  testWidgets(
    'notification count updates and a tap opens the practice agenda',
    (tester) async {
      final start = DateTime.now().add(const Duration(hours: 1));
      await tester.pumpWidget(
        GavelApp(
          sharedMemberId: 'tm_sofia',
          scheduleRepository: MockScheduleRepository([
            for (final id in ['one', 'two'])
              PracticeSession(
                id: id,
                title: 'Rehearsal $id',
                startsAt: start,
                durationMinutes: 30,
                location: 'School',
                participantIds: ['tm_sofia'],
              ),
          ]),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('team_notifications'));
      expect(
        find.descendant(of: button, matching: find.text('2')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('dismiss_notice_practice_one')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Upcoming practice: Rehearsal one'), findsNothing);
      await tester.tapAt(const Offset(400, 10));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: button, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('notice_practice_two')));
      await tester.pumpAndSettle();
      expect(find.text('Practice agenda'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('invite input accepts a code or a link without following the URL', () {
    const code = 'myTestInvite000000000000000';
    expect(parseInviteCode(code), code);
    expect(parseInviteCode('https://example.test/?invite=$code'), code);
    expect(parseInviteCode('javascript:alert(1)'), isNull);
    expect(parseInviteCode('https://example.test/?invite=short'), isNull);
  });

  testWidgets('workspace requires a verified account and live membership', (
    tester,
  ) async {
    final session = _Session();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await session.auth.close();
      for (final team in session.teams.values) {
        await team.close();
      }
    });
    await tester.pumpWidget(
      AccountGate(
        session: session,
        workspace: (account, teamId, cached) => MaterialApp(
          home: Scaffold(
            body: Text('${account.uid}/$teamId${cached ? ' cached' : ''}'),
          ),
        ),
      ),
    );

    session.auth.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to Gavel'), findsOneWidget);
    const account = (
      uid: 'first',
      email: 'student@example.com',
      verified: false,
    );
    session.auth.add(account);
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    expect(session.teams, isEmpty);

    session.auth.add((uid: account.uid, email: account.email, verified: true));
    await tester.pump();
    await tester.pump();
    session.teams['first']!.add((teamIds: ['stale-team'], cached: true));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('first/stale-team'), findsNothing);
    expect(find.text('Join your team'), findsNothing);
    session.teams['first']!.add((teamIds: [], cached: false));
    await tester.pumpAndSettle();
    expect(find.text('Join your team'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField),
      'invalidcode0000000000000000',
    );
    await tester.tap(find.text('Join team'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This invite is unavailable'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField),
      'sample-invite000000000000000',
    );
    await tester.tap(find.text('Join team'));
    await tester.pumpAndSettle();
    expect(session.joins, [
      ('first', 'invalidcode0000000000000000'),
      ('first', 'sample-invite000000000000000'),
    ]);
    expect(find.text('first/trial-team'), findsOneWidget);
    session.teams['first']!.add((teamIds: ['stale-other-team'], cached: true));
    await tester.pumpAndSettle();
    expect(find.text('first/trial-team cached'), findsOneWidget);
    session.teams['first']!.add((teamIds: ['trial-team'], cached: false));
    await tester.pumpAndSettle();
    expect(find.text('first/trial-team'), findsOneWidget);

    session.auth.add((
      uid: 'second',
      email: 'other@example.com',
      verified: true,
    ));
    await tester.pump();
    await tester.pump();
    session.teams['second']!.add((teamIds: [], cached: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('first/trial-team'), findsNothing);
    expect(find.text('Join your team'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to Gavel'), findsOneWidget);
  });

  testWidgets('Google sign-in can retry and still requires team membership', (
    tester,
  ) async {
    final session = _Session();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await session.auth.close();
      await session.teams['google']!.close();
    });
    await tester.pumpWidget(
      AccountGate(
        session: session,
        workspace: (_, _, _) => const Text('Workspace'),
      ),
    );
    session.auth.add(null);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow pop-ups'), findsOneWidget);
    await tester.tap(find.text('Sign in with Google'));
    await tester.pump();
    await tester.pump();
    session.teams['google']!.add((teamIds: [], cached: false));
    await tester.pumpAndSettle();
    expect(session.googleAttempts, 2);
    expect(find.text('Join your team'), findsOneWidget);
    expect(find.text('Workspace'), findsNothing);
  });
  testWidgets(
    'verified invite link submits automatically and waits for approval',
    (tester) async {
      final session = _Session();
      final repository = MockCaptainRepository();
      final approval = StreamController<TeamAccess>.broadcast();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await session.auth.close();
        await session.teams['student']!.close();
        await approval.close();
        await repository.dispose();
      });
      const code = 'myTestInvite000000000000000';
      await tester.pumpWidget(
        AccountGate(
          session: session,
          captainRepository: (_) => repository,
          inviteBase: Uri.parse('https://example.test/'),
          inviteCode: code,
          approval: (_, _) => approval.stream,
          workspace: (_, _, _) =>
              const MaterialApp(home: Text('Approved workspace')),
        ),
      );
      session.auth.add((
        uid: 'student',
        email: 'student@example.test',
        verified: false,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.text('Teammate'), findsNothing);
      session.auth.add((
        uid: 'student',
        email: 'student@example.test',
        verified: true,
      ));
      await tester.pump();
      await tester.pump();
      session.teams['student']!.add((teamIds: [], cached: false));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(session.joins, [('student', code)]);
      approval.add((approved: false, captain: false));
      await tester.pumpAndSettle();
      expect(find.text('Waiting for captain approval'), findsOneWidget);
      expect(find.text('Approved workspace'), findsNothing);
      approval.add((approved: true, captain: false));
      await tester.pumpAndSettle();
      expect(find.text('Approved workspace'), findsOneWidget);
    },
  );
  testWidgets(
    'existing member joins another team, waits for approval, and can switch back',
    (tester) async {
      final session = _Session();
      final repository = MockCaptainRepository();
      final access = <String, StreamController<TeamAccess>>{};
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await session.auth.close();
        for (final events in [...session.teams.values, ...access.values]) {
          await events.close();
        }
        await repository.dispose();
      });
      await tester.pumpWidget(
        AccountGate(
          session: session,
          workspace: (_, _, _) => const SizedBox.shrink(),
          captainRepository: (_) => repository,
          inviteBase: Uri.parse('https://example.test/'),
          approval: (_, id) => access
              .putIfAbsent(id, StreamController<TeamAccess>.broadcast)
              .stream,
          teamName: (id) async =>
              id == 'trial-team' ? 'First team' : 'Second team',
          captainWorkspace: (_, id, _, switchTeams, dashboard) => MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Text('Workspace $id'),
                  TextButton(
                    onPressed: switchTeams,
                    child: const Text('Switch team'),
                  ),
                  if (dashboard != null)
                    const Text('Captain dashboard available'),
                ],
              ),
            ),
          ),
        ),
      );
      session.auth.add((
        uid: 'student',
        email: 'student@example.test',
        verified: true,
      ));
      await tester.pump();
      await tester.pump();
      session.teams['student']!.add((teamIds: ['trial-team'], cached: false));
      await tester.pump();
      await tester.pump();
      access['trial-team']!.add((approved: true, captain: false));
      await tester.pumpAndSettle();
      expect(find.text('Workspace trial-team'), findsOneWidget);
      expect(find.text('Captain dashboard available'), findsNothing);

      await tester.tap(find.text('Switch team'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join another team'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('join_display_name')),
        'Student',
      );
      await tester.enterText(
        find.byKey(const ValueKey('join_invite_code')),
        'second-invite000000000000000',
      );
      await tester.tap(find.text('Join team'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      access['second-team']!.add((approved: false, captain: false));
      await tester.pumpAndSettle();
      expect(find.text('Waiting for captain approval'), findsOneWidget);
      expect(find.text('Workspace second-team'), findsNothing);

      access['second-team']!.add((approved: true, captain: true));
      await tester.pumpAndSettle();
      expect(find.text('Workspace second-team'), findsOneWidget);
      expect(find.text('Captain dashboard available'), findsOneWidget);
      await tester.tap(find.text('Switch team'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First team'));
      await tester.pump();
      access['trial-team']!.add((approved: true, captain: false));
      await tester.pumpAndSettle();
      expect(find.text('Workspace trial-team'), findsOneWidget);
      expect(find.text('Captain dashboard available'), findsNothing);
    },
  );
}
