import 'dart:async';

import 'package:flutter/foundation.dart';

import 'captain_repository.dart';

class CaptainController extends ChangeNotifier {
  CaptainController(this.repository, {this.currentTeam}) {
    _listen();
  }

  final CaptainRepository repository;
  final CaptainTeam? currentTeam;
  StreamSubscription<List<CaptainTeam>>? _subscription;
  List<CaptainTeam>? teams;
  final details = <String, CaptainTeamDetails>{};
  bool busy = false;
  bool failed = false;
  bool _disposed = false;

  void _listen() {
    final team = currentTeam;
    _subscription = (team == null ? repository.teams() : Stream.value([team]))
        .listen(
          (value) {
            if (_disposed) return;
            teams = value;
            notifyListeners();
            for (final team in value) {
              if (!details.containsKey(team.id)) {
                unawaited(_initialDetails(team.id));
              }
            }
          },
          onError: (Object error) {
            if (_disposed) return;
            failed = true;
            notifyListeners();
          },
        );
  }

  Future<void> _initialDetails(String id) async {
    try {
      final value = await repository.details(id);
      if (!_disposed) details.putIfAbsent(id, () => value);
    } catch (_) {
      if (!_disposed) failed = true;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> retry() async {
    failed = false;
    await _subscription?.cancel();
    if (_disposed) return;
    _listen();
    notifyListeners();
  }

  Future<bool> run(
    Future<void> Function() operation, {
    String? refreshTeam,
  }) async {
    if (busy || _disposed) return false;
    busy = true;
    failed = false;
    notifyListeners();
    try {
      await operation();
      if (refreshTeam != null) {
        details[refreshTeam] = await repository.details(refreshTeam);
      }
      return true;
    } catch (_) {
      failed = true;
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> refresh(String teamId) => run(() async {}, refreshTeam: teamId);

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
