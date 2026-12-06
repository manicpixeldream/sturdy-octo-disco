import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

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

typedef TeamMembership = ({String? teamId, bool cached});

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
        final teamId = confirmed?.teamId;
        return teamId == null ? null : (teamId: teamId, cached: true);
      })
      .where((event) => event != null)
      .cast<TeamMembership>()
      .distinct()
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
  Future<void> joinTeam(String uid, String code, {String? displayName});
  Future<void> signOut();
}

class InviteUnavailable implements Exception {
  const InviteUnavailable();
}

class FirebaseAccountSession implements AccountSession {
  FirebaseAccountSession(this._auth, this._firestore);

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

  @override
  Stream<TeamMembership> membership(String uid) => confirmedMembership(
    _membership(uid)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map(
          (snapshot) => (
            teamId: snapshot.data()?['teamId'] as String?,
            cached: snapshot.metadata.isFromCache,
          ),
        ),
  );

  @override
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  bool get supportsGoogleSignIn => kIsWeb;

  @override
  Future<void> signInWithGoogle() async {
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
  Future<void> joinTeam(String uid, String code, {String? displayName}) async {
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
      await _membership(
        uid,
      ).set({'teamId': teamId, 'inviteCode': code, 'displayName': ?rosterName});
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') throw const InviteUnavailable();
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}
