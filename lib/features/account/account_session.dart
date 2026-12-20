import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

typedef Account = ({String uid, String email, bool verified});

String? parseInviteCode(String input) {
  final raw = input.trim();
  final allowed = RegExp(r'^[A-Za-z0-9_-]{24,64}$');
  if (allowed.hasMatch(raw)) return raw;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      !(uri.isScheme('https') || uri.isScheme('http')) ||
      uri.host.isEmpty) {
    return null;
  }
  final code = uri.queryParameters['invite'];
  return code != null && allowed.hasMatch(code) ? code : null;
}

typedef TeamMembership = ({List<String> teamIds, bool cached});

String teamMembershipId(String uid, String teamId) => '$uid~$teamId';

/// Only a server snapshot can grant or revoke access. During a connection
/// interruption, keep the team confirmed by this subscription until it recovers.
Stream<TeamMembership> confirmedMembership(
  Stream<TeamMembership> snapshots, {
  Duration initialTimeout = const Duration(seconds: 15),
}) {
  TeamMembership? confirmed;
  return snapshots
      .map((event) {
        if (!event.cached) {
          confirmed = event;
          return event;
        }
        final teams = confirmed?.teamIds;
        return teams == null ? null : (teamIds: teams, cached: true);
      })
      .where((event) => event != null)
      .cast<TeamMembership>()
      .distinct(
        (a, b) => a.cached == b.cached && listEquals(a.teamIds, b.teamIds),
      )
      .timeout(
        initialTimeout,
        onTimeout: (sink) {
          if (confirmed == null) {
            sink.addError(StateError('Could not check team membership.'));
            sink.close();
          }
        },
      );
}

abstract interface class AccountSession {
  Stream<Account?> accounts();
  Stream<TeamMembership> membership(String uid);
  Future<void> signIn(String email, String password);
  bool get supportsGoogleSignIn;
  Future<void> signInWithGoogle();
  Future<void> register(String email, String password);
  Future<void> sendVerification();
  Future<void> refreshVerification();
  Future<void> resetPassword(String email);
  Future<String> joinTeam(String uid, String code, {String? displayName});
  Future<void> signOut();
}

class InviteUnavailable implements Exception {
  const InviteUnavailable();
}

class FirebaseAccountSession implements AccountSession {
  FirebaseAccountSession(
    this._auth,
    this._firestore, {
    Future<String?> Function()? iosGoogleToken,
  }) : _iosGoogleToken = iosGoogleToken ?? _authenticateGoogle;

  final Future<String?> Function() _iosGoogleToken;
  static final _googleReady = GoogleSignIn.instance.initialize();

  static Future<String?> _authenticateGoogle() async {
    await _googleReady;
    final account = await GoogleSignIn.instance.authenticate();
    return account.authentication.idToken;
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<Account?> accounts() => _auth.idTokenChanges().map(
    (user) => user == null
        ? null
        : (
            uid: user.uid,
            email: user.email ?? '',
            verified: user.emailVerified,
          ),
  );

  DocumentReference<Map<String, dynamic>> _membership(String uid) =>
      _firestore.collection('memberships').doc(uid);

  Query<Map<String, dynamic>> _teamMemberships(String uid) =>
      _firestore.collection('teamMemberships').where('uid', isEqualTo: uid);

  @override
  Stream<TeamMembership> membership(String uid) => confirmedMembership(
    Stream.multi((output) {
      DocumentSnapshot<Map<String, dynamic>>? legacy;
      QuerySnapshot<Map<String, dynamic>>? current;

      void publish() {
        final old = legacy;
        final records = current;
        if (old == null || records == null) return;
        final ids = {
          if (old.data()?['teamId'] case final String id) id,
          for (final record in records.docs) record.data()['teamId'] as String,
        };
        output.add((
          teamIds: List.unmodifiable(ids.toList()..sort()),
          cached: old.metadata.isFromCache || records.metadata.isFromCache,
        ));
      }

      final oldSubscription = _membership(uid)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.hasPendingWrites)
          .listen((snapshot) {
            legacy = snapshot;
            publish();
          }, onError: output.addError);
      final newSubscription = _teamMemberships(uid)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.hasPendingWrites)
          .listen((snapshot) {
            current = snapshot;
            publish();
          }, onError: output.addError);
      output.onCancel = () =>
          Future.wait([oldSubscription.cancel(), newSubscription.cancel()]);
    }),
  );

  @override
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  bool get supportsGoogleSignIn =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<void> signInWithGoogle() async {
    if (!kIsWeb) {
      if (!supportsGoogleSignIn) throw UnsupportedError('Google sign-in');
      try {
        final token = await _iosGoogleToken();
        if (token == null || token.isEmpty) {
          throw FirebaseAuthException(code: 'google-sign-in-failed');
        }
        await _auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: token),
        );
      } on GoogleSignInException catch (error) {
        if (error.code == GoogleSignInExceptionCode.canceled) return;
        throw FirebaseAuthException(code: 'google-sign-in-failed');
      }
      return;
    }
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await _auth.signInWithPopup(provider);
  }

  @override
  Future<void> register(String email, String password) async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> sendVerification() => _auth.currentUser!.sendEmailVerification();

  @override
  Future<void> refreshVerification() async {
    final user = _auth.currentUser!;
    await user.reload();
    await _auth.currentUser?.getIdToken(true);
  }

  @override
  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<String> joinTeam(
    String uid,
    String code, {
    String? displayName,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{24,64}$').hasMatch(code)) {
      throw const InviteUnavailable();
    }
    try {
      final invite = await _firestore
          .collection('teamInvites')
          .doc(code)
          .get(const GetOptions(source: Source.server));
      final teamId = invite.data()?['teamId'] as String?;
      if (teamId == null) throw const InviteUnavailable();
      final name = (displayName ?? _auth.currentUser?.displayName)?.trim();
      final rosterName = name != null && name.isNotEmpty && name.length <= 100
          ? name
          : null;
      const server = GetOptions(source: Source.server);
      final (legacy, existing) = await (
        _membership(uid).get(server),
        _teamMemberships(uid).where('teamId', isEqualTo: teamId).get(server),
      ).wait;
      if (legacy.data()?['teamId'] != teamId && existing.docs.isEmpty) {
        await _firestore
            .collection('teamMemberships')
            .doc(teamMembershipId(uid, teamId))
            .set({
              'uid': uid,
              'teamId': teamId,
              'inviteCode': code,
              'displayName': ?rosterName,
            });
      }
      return teamId;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') throw const InviteUnavailable();
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}
