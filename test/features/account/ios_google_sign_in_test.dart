import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/features/account/account_session.dart';
import 'package:google_sign_in/google_sign_in.dart';

class _Firestore extends Fake implements FirebaseFirestore {}

class _Result extends Fake implements UserCredential {}

class _Auth extends Fake implements FirebaseAuth {
  AuthCredential? received;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    received = credential;
    return _Result();
  }
}

void main() {
  late _Auth auth;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    auth = _Auth();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  FirebaseAccountSession session(Future<String?> Function() token) =>
      FirebaseAccountSession(auth, _Firestore(), iosGoogleToken: token);

  test(
    'iPhone offers Google and sends the native ID token to Firebase',
    () async {
      final account = session(() async => 'test-id-token');
      expect(account.supportsGoogleSignIn, isTrue);
      await account.signInWithGoogle();
      expect(auth.received?.providerId, 'google.com');
      expect((auth.received as OAuthCredential).idToken, 'test-id-token');
    },
  );

  test(
    'canceling the iPhone account picker leaves Firebase signed out',
    () async {
      await session(
        () async => throw const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        ),
      ).signInWithGoogle();
      expect(auth.received, isNull);
    },
  );

  test('an absent ID token never reaches Firebase', () async {
    await expectLater(
      session(() async => null).signInWithGoogle(),
      throwsA(isA<FirebaseAuthException>()),
    );
    expect(auth.received, isNull);
  });
}
