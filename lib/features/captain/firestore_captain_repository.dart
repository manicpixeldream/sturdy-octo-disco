import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'captain_repository.dart';

class FirestoreCaptainRepository implements CaptainRepository {
  FirestoreCaptainRepository(this.db, this.uid, this.name);

  final FirebaseFirestore db;
  final String uid, name;
  final _random = Random.secure();

  @override
  Stream<List<CaptainTeam>> teams() => db
      .collection('teams')
      .where('captainUid', isEqualTo: uid)
      .snapshots(includeMetadataChanges: true)
      .where(
        (snapshot) =>
            !snapshot.metadata.isFromCache &&
            !snapshot.metadata.hasPendingWrites,
      )
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            (id: doc.id, name: doc.data()['name'] as String),
        ],
      );

  @override
  Future<CaptainTeamDetails> details(String teamId) async {
    final (invites, memberships, roster) = await (
      db.collection('teamInvites').where('teamId', isEqualTo: teamId).get(),
      db.collection('memberships').where('teamId', isEqualTo: teamId).get(),
      db.collection('teams').doc(teamId).collection('members').get(),
    ).wait;
    final memberIds = roster.docs.map((doc) => doc.id).toSet();
    return (
      invites: [
        for (final doc in invites.docs)
          (
            code: doc.id,
            expiresAt: (doc.data()['expiresAt'] as Timestamp).toDate(),
            active: doc.data()['active'] == true,
          ),
      ],
      pending: [
        for (final doc in memberships.docs)
          if (!memberIds.contains(doc.id))
            (
              uid: doc.id,
              name: doc.data()['displayName'] as String? ?? 'Team member',
            ),
      ],
    );
  }

  @override
  Future<String> createTeam(
    String name,
    String caseTitle,
    DateTime trialDate,
  ) async {
    final team = db.collection('teams').doc();
    final batch = db.batch();
    batch.set(team, {
      'name': name,
      'captainUid': uid,
      'activeCaseId': 'first_case',
    });
    batch.set(team.collection('members').doc(uid), {
      'id': uid,
      'name': this.name,
      'teamRole': 'captain',
    });
    batch.set(team.collection('cases').doc('first_case'), {
      'title': caseTitle,
      'summary': '',
      'trialDate': DateFormat('yyyy-MM-dd', 'en_US').format(trialDate),
    });
    await batch.commit();
    return team.id;
  }

  @override
  Future<void> createInvite(String teamId, DateTime expiresAt) {
    final code = List.generate(
      24,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return db.collection('teamInvites').doc(code).set({
      'teamId': teamId,
      'active': true,
      'expiresAt': Timestamp.fromDate(expiresAt),
    });
  }

  @override
  Future<void> deactivateInvite(String code) =>
      db.collection('teamInvites').doc(code).update({'active': false});

  @override
  Future<void> approve(String teamId, PendingMember member) => db
      .collection('teams')
      .doc(teamId)
      .collection('members')
      .doc(member.uid)
      .set({'id': member.uid, 'name': member.name});

  @override
  Future<void> decline(String teamId, String uid) {
    final document = db.collection('memberships').doc(uid);
    return db.runTransaction((transaction) async {
      final request = await transaction.get(document);
      if (!request.exists) return;
      if (request.data()?['teamId'] != teamId) {
        throw StateError('The request belongs to another team.');
      }
      transaction.delete(document);
    });
  }
}
