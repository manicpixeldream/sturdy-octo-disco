typedef CaptainTeam = ({String id, String name});
typedef TeamInvite = ({String code, DateTime expiresAt, bool active});
typedef PendingMember = ({String uid, String name});
typedef CaptainTeamDetails = ({
  List<TeamInvite> invites,
  List<PendingMember> pending,
});

abstract interface class CaptainRepository {
  Stream<List<CaptainTeam>> teams();
  Future<CaptainTeamDetails> details(String teamId);
  Future<String> createTeam(String name, String caseTitle, DateTime trialDate);
  Future<void> createInvite(String teamId, DateTime expiresAt);
  Future<void> deactivateInvite(String code);
  Future<void> approve(String teamId, PendingMember member);
  Future<void> decline(String teamId, String uid);
}
