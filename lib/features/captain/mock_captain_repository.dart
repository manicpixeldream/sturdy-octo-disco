import 'dart:async';

import 'captain_repository.dart';

class MockCaptainRepository implements CaptainRepository {
  final _teams = <CaptainTeam>[];
  final _updates = StreamController<List<CaptainTeam>>.broadcast();
  final invites = <String, List<TeamInvite>>{};
  final pending = <String, List<PendingMember>>{};
  final roster = <String, List<PendingMember>>{};
  int _nextCode = 0;

  @override
  Stream<List<CaptainTeam>> teams() async* {
    yield List.unmodifiable(_teams);
    yield* _updates.stream;
  }

  @override
  Future<CaptainTeamDetails> details(String teamId) async => (
    invites: List<TeamInvite>.unmodifiable(invites[teamId] ?? []),
    pending: List<PendingMember>.unmodifiable(pending[teamId] ?? []),
  );

  @override
  Future<String> createTeam(
    String name,
    String caseTitle,
    DateTime trialDate,
  ) async {
    final id = 'team_${_teams.length + 1}';
    _teams.add((id: id, name: name));
    roster[id] = [(uid: 'captain', name: 'Captain')];
    _updates.add(List.unmodifiable(_teams));
    return id;
  }

  @override
  Future<void> createInvite(String teamId, DateTime expiresAt) async {
    (invites[teamId] ??= []).add((
      code: 'mock${(++_nextCode).toString().padLeft(24, '0')}',
      expiresAt: expiresAt,
      active: true,
    ));
  }

  @override
  Future<void> deactivateInvite(String code) async {
    for (final list in invites.values) {
      final index = list.indexWhere((item) => item.code == code);
      if (index >= 0) {
        list[index] = (
          code: code,
          expiresAt: list[index].expiresAt,
          active: false,
        );
      }
    }
  }

  @override
  Future<void> approve(String teamId, PendingMember member) async {
    (roster[teamId] ??= []).add(member);
    await decline(teamId, member.uid);
  }

  @override
  Future<void> decline(String teamId, String uid) async {
    pending[teamId]?.removeWhere((member) => member.uid == uid);
  }

  Future<void> dispose() => _updates.close();
}
