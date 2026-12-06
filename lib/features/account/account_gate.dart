import 'package:material_ui/material_ui.dart';

import '../../core/theme/gavel_theme.dart';
import '../captain/captain_page.dart';
import '../captain/captain_repository.dart';
import 'account_page.dart';
import 'account_session.dart';

class AccountGate extends StatefulWidget {
  const AccountGate({
    super.key,
    required this.session,
    required this.workspace,
    this.captainRepository,
    this.approval,
    this.inviteBase,
    this.inviteCode,
    this.captainWorkspace,
  });

  final AccountSession session;
  final CaptainRepository Function(Account)? captainRepository;
  final Stream<bool> Function(String uid, String teamId)? approval;
  final Uri? inviteBase;
  final String? inviteCode;
  final Widget Function(Account, String, bool, VoidCallback)? captainWorkspace;
  final Widget Function(Account account, String teamId, bool cached) workspace;

  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  late Stream<Account?> _accounts = widget.session.accounts();

  @override
  Widget build(BuildContext context) => StreamBuilder<Account?>(
    stream: _accounts,
    builder: (context, snapshot) {
      final account = snapshot.data;
      if (snapshot.hasError) {
        return AccountPage(
          session: widget.session,
          onRetry: () => setState(() => _accounts = widget.session.accounts()),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return AccountPage(session: widget.session, loading: true);
      }
      if (account == null || !account.verified) {
        return AccountPage(
          key: ValueKey(account?.uid),
          session: widget.session,
          account: account,
        );
      }
      return _MembershipGate(
        key: ValueKey(account.uid),
        session: widget.session,
        account: account,
        workspace: widget.workspace,
        captainWorkspace: widget.captainWorkspace,
        captainRepository: widget.captainRepository?.call(account),
        approval: widget.approval,
        inviteBase: widget.inviteBase,
        inviteCode: widget.inviteCode,
      );
    },
  );
}

class _MembershipGate extends StatefulWidget {
  const _MembershipGate({
    super.key,
    required this.session,
    required this.account,
    required this.workspace,
    this.captainWorkspace,
    this.captainRepository,
    this.approval,
    this.inviteBase,
    this.inviteCode,
  });

  final AccountSession session;
  final Account account;
  final Widget Function(Account, String, bool) workspace;
  final Widget Function(Account, String, bool, VoidCallback)? captainWorkspace;
  final CaptainRepository? captainRepository;
  final Stream<bool> Function(String uid, String teamId)? approval;
  final Uri? inviteBase;
  final String? inviteCode;

  @override
  State<_MembershipGate> createState() => _MembershipGateState();
}

class _MembershipGateState extends State<_MembershipGate> {
  late Stream<TeamMembership> _membership = widget.session.membership(
    widget.account.uid,
  );
  late final _captain = widget.captainRepository;

  late Stream<List<CaptainTeam>>? _captainTeams = _captain?.teams();
  bool? _chooseCaptain;
  bool _showRoleChoice = false;
  String? _openTeam;

  Widget _dashboard() => CaptainPage(
    repository: _captain!,
    inviteBase: widget.inviteBase!,
    openTeam: (id) => setState(() {
      _chooseCaptain = true;
      _openTeam = id;
    }),
    onBack: () => setState(() {
      _chooseCaptain = null;
      _showRoleChoice = true;
      _membership = widget.session.membership(widget.account.uid);
      _captainTeams = _captain.teams();
    }),
    signOut: widget.session.signOut,
  );

  Widget _accountPage({bool loading = false, VoidCallback? retry}) =>
      AccountPage(
        session: widget.session,
        account: widget.account,
        loading: loading,
        onRetry: retry,
        inviteCode: widget.inviteCode,
        collectDisplayName: _captain != null,
        onChooseRole: _chooseCaptain == false && widget.inviteCode == null
            ? () => setState(() {
                _chooseCaptain = null;
                _showRoleChoice = true;
                _captainTeams = _captain?.teams();
              })
            : null,
      );

  @override
  Widget build(BuildContext context) {
    if (_openTeam case final team?) {
      return KeyedSubtree(
        key: ValueKey(team),
        child: widget.captainWorkspace!(
          widget.account,
          team,
          false,
          () => setState(() => _openTeam = null),
        ),
      );
    }
    if (_chooseCaptain == true) return _dashboard();
    return StreamBuilder<TeamMembership>(
      stream: _membership,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _accountPage(
            retry: () => setState(
              () => _membership = widget.session.membership(widget.account.uid),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.active) {
          return _accountPage(loading: true);
        }
        final data = snapshot.data!;
        if (data.teamId case final team?) {
          final approval = widget.approval;
          return KeyedSubtree(
            key: ValueKey(team),
            child: approval == null
                ? widget.workspace(widget.account, team, data.cached)
                : _ApprovalGate(
                    watch: () => approval(widget.account.uid, team),
                    session: widget.session,
                    account: widget.account,
                    workspace: widget.workspace(
                      widget.account,
                      team,
                      data.cached,
                    ),
                  ),
          );
        }
        if (_captain == null ||
            _chooseCaptain == false ||
            widget.inviteCode != null) {
          return _accountPage();
        }
        return StreamBuilder<List<CaptainTeam>>(
          stream: _captainTeams,
          builder: (context, owned) {
            if (!_showRoleChoice && owned.data?.isNotEmpty == true) {
              return _dashboard();
            }
            if (owned.connectionState == ConnectionState.waiting) {
              return _accountPage(loading: true);
            }
            return MaterialApp(
              title: 'Gavel',
              debugShowCheckedModeBanner: false,
              theme: GavelThemeVariant.light.data,
              home: Scaffold(
                body: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          const Text('How will you use Gavel?'),
                          FilledButton(
                            key: const ValueKey('choose_team_captain'),
                            onPressed: () =>
                                setState(() => _chooseCaptain = true),
                            child: const Text('Team captain'),
                          ),
                          OutlinedButton(
                            key: const ValueKey('choose_team_member'),
                            onPressed: () =>
                                setState(() => _chooseCaptain = false),
                            child: const Text('Team member'),
                          ),
                          TextButton(
                            onPressed: widget.session.signOut,
                            child: const Text('Sign out'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ApprovalGate extends StatefulWidget {
  const _ApprovalGate({
    required this.watch,
    required this.session,
    required this.account,
    required this.workspace,
  });
  final Stream<bool> Function() watch;
  final AccountSession session;
  final Account account;
  final Widget workspace;

  @override
  State<_ApprovalGate> createState() => _ApprovalGateState();
}

class _ApprovalGateState extends State<_ApprovalGate> {
  late Stream<bool> _approval = widget.watch();

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _approval,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.active &&
          snapshot.data == true) {
        return widget.workspace;
      }
      return AccountPage(
        key: const ValueKey('captain_approval_state'),
        session: widget.session,
        account: widget.account,
        loading: snapshot.connectionState == ConnectionState.waiting,
        waitingApproval: true,
        onRetry: snapshot.hasError
            ? () => setState(() => _approval = widget.watch())
            : null,
      );
    },
  );
}
