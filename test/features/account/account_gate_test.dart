import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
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
  Future<void> joinTeam(String uid, String code, {String? displayName}) async {
    joins.add((uid, code));
    if (code == 'invalidcode0000000000000000') throw const InviteUnavailable();
    teams[uid]!.add((teamId: 'trial-team', cached: false));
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
    session.teams['first']!.add((teamId: 'stale-team', cached: true));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('first/stale-team'), findsNothing);
    expect(find.text('Join your team'), findsNothing);
    session.teams['first']!.add((teamId: null, cached: false));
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
    session.teams['first']!.add((teamId: 'stale-other-team', cached: true));
    await tester.pumpAndSettle();
    expect(find.text('first/trial-team cached'), findsOneWidget);
    session.teams['first']!.add((teamId: 'trial-team', cached: false));
    await tester.pumpAndSettle();
    expect(find.text('first/trial-team'), findsOneWidget);

    session.auth.add((
      uid: 'second',
      email: 'other@example.com',
      verified: true,
    ));
    await tester.pump();
    await tester.pump();
    session.teams['second']!.add((teamId: null, cached: false));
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
    session.teams['google']!.add((teamId: null, cached: false));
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
      final approval = StreamController<bool>.broadcast();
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
      session.teams['student']!.add((teamId: null, cached: false));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(session.joins, [('student', code)]);
      approval.add(false);
      await tester.pumpAndSettle();
      expect(find.text('Waiting for captain approval'), findsOneWidget);
      expect(find.text('Approved workspace'), findsNothing);
      approval.add(true);
      await tester.pumpAndSettle();
      expect(find.text('Approved workspace'), findsOneWidget);
    },
  );
}
