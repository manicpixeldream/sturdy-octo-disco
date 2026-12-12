import 'package:material_ui/material_ui.dart';

import '../captain/captain_page.dart';
import '../captain/captain_repository.dart';
import 'account_page.dart';
import 'account_session.dart';
import 'team_switcher_page.dart';

typedef TeamAccess = ({bool approved, bool captain});

class AccountGate extends StatefulWidget {
  const AccountGate({
    super.key,
    required this.session,
    required this.workspace,
    this.captainRepository,
    this.approval,
    this.teamName,
    this.inviteBase,
    this.inviteCode,
    this.captainWorkspace,
  });

  final AccountSession session;
  final CaptainRepository Function(Account)? captainRepository;
  final Stream<TeamAccess> Function(String uid, String teamId)? approval;
  final Future<String?> Function(String teamId)? teamName;
  final Uri? inviteBase;
  final String? inviteCode;
  final Widget Function(Account, String, bool, VoidCallback, WidgetBuilder?)?
  captainWorkspace;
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
        teamName: widget.teamName,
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
    this.teamName,
    this.inviteBase,
    this.inviteCode,
  });

  final AccountSession session;
  final Account account;
  final Widget Function(Account, String, bool) workspace;
  final Widget Function(Account, String, bool, VoidCallback, WidgetBuilder?)?
  captainWorkspace;
  final CaptainRepository? captainRepository;
  final Stream<TeamAccess> Function(String uid, String teamId)? approval;
  final Future<String?> Function(String teamId)? teamName;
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
  late final _ownedTeams = _captain?.teams();
  String? _selected;
  bool _switching = false;
  bool _joining = false;
  bool _creating = false;
  bool _inviteAttempted = false;
  final _names = <String, Future<String?>>{};

  void _switchTeams() => setState(() {
    _switching = true;
    _joining = false;
    _creating = false;
    _names.clear();
  });

  void _join() => setState(() {
    _joining = true;
    _switching = false;
    _creating = false;
  });

  void _select(String id) => setState(() {
    _selected = id;
    _switching = _joining = _creating = false;
  });

  Widget _accountPage({
    bool loading = false,
    VoidCallback? retry,
    bool canBack = false,
  }) => AccountPage(
    session: widget.session,
    account: widget.account,
    loading: loading,
    onRetry: retry,
    inviteCode: widget.inviteCode,
    autoRequest:
        !loading &&
            retry == null &&
            widget.inviteCode != null &&
            !_inviteAttempted
        ? () {
            _inviteAttempted = true;
            _joining = true;
          }
        : null,
    collectDisplayName: _captain != null,
    onJoined: _select,
    onBackToTeams: canBack ? _switchTeams : null,
  );

  Future<String?>? _name(String id) => widget.teamName == null
      ? null
      : _names.putIfAbsent(id, () => widget.teamName!(id));

  Widget _dashboard({CaptainTeam? current, VoidCallback? back}) => CaptainPage(
    repository: _captain!,
    inviteBase: widget.inviteBase!,
    currentTeam: current,
    openTeam: (id) {
      back?.call();
      _select(id);
    },
    onBack: back ?? _switchTeams,
    joinAsMember: () {
      back?.call();
      _join();
    },
    signOut: widget.session.signOut,
  );

  Widget _workspace(String id, bool cached, bool captain, String? ownedName) {
    final builder = widget.captainWorkspace;
    final showDashboard =
        captain && _captain != null && widget.inviteBase != null;
    return KeyedSubtree(
      key: ValueKey((id, showDashboard)),
      child: builder == null
          ? widget.workspace(widget.account, id, cached)
          : builder(
              widget.account,
              id,
              cached,
              _switchTeams,
              showDashboard
                  ? (context) => FutureBuilder<String?>(
                      future: _name(id),
                      builder: (inner, name) => _dashboard(
                        current: (id: id, name: ownedName ?? name.data ?? id),
                        back: () => Navigator.of(context).pop(),
                      ),
                    )
                  : null,
            ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<TeamMembership>(
    stream: _membership,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _accountPage(
          retry: () => setState(
            () => _membership = widget.session.membership(widget.account.uid),
          ),
        );
      }
      if (!snapshot.hasData) return _accountPage(loading: true);
      final membership = snapshot.data!;
      return StreamBuilder<List<CaptainTeam>>(
        stream: _ownedTeams,
        builder: (context, owned) {
          final ownedNames = {
            for (final team in owned.data ?? <CaptainTeam>[])
              team.id: team.name,
          };
          final ids = {...membership.teamIds, ...ownedNames.keys}.toList()
            ..sort();
          final incoming = widget.inviteCode != null && !_inviteAttempted;
          if (_creating) return _dashboard();
          if (_joining || incoming) {
            return _accountPage(canBack: ids.isNotEmpty);
          }
          if (_switching ||
              (ids.isEmpty && _captain != null && widget.inviteCode == null)) {
            if (!_switching &&
                _ownedTeams != null &&
                owned.connectionState == ConnectionState.waiting) {
              return _accountPage(loading: true);
            }
            return TeamSwitcherPage(
              teamIds: ids,
              selected: _selected,
              ownedNames: ownedNames,
              teamName: _name,
              onSelect: _select,
              onJoin: _join,
              onCreate: _captain == null || widget.inviteBase == null
                  ? null
                  : () => setState(() => _creating = true),
              signOut: widget.session.signOut,
            );
          }
          final selected = _selected;
          if (selected != null && !ids.contains(selected)) {
            // Creation and invite writes can complete ahead of their query snapshots.
            // Never open the requested team until it appears in a confirmed list.
            if (ids.isEmpty) return _accountPage();
            return TeamSwitcherPage(
              teamIds: ids,
              selected: null,
              ownedNames: ownedNames,
              teamName: _name,
              onSelect: _select,
              onJoin: _join,
              signOut: widget.session.signOut,
            );
          }
          if (ids.isEmpty) return _accountPage();
          final id = _selected ??= ids.first;
          final ownedName = ownedNames[id];
          final approval = widget.approval;
          if (approval == null) {
            return _workspace(
              id,
              membership.cached,
              ownedName != null,
              ownedName,
            );
          }
          return _ApprovalGate(
            key: ValueKey(id),
            watch: () => approval(widget.account.uid, id),
            session: widget.session,
            account: widget.account,
            back: _switchTeams,
            workspace: (access) => _workspace(
              id,
              membership.cached,
              access.captain || ownedName != null,
              ownedName,
            ),
          );
        },
      );
    },
  );
}

class _ApprovalGate extends StatefulWidget {
  const _ApprovalGate({
    super.key,
    required this.watch,
    required this.session,
    required this.account,
    required this.workspace,
    required this.back,
  });
  final Stream<TeamAccess> Function() watch;
  final AccountSession session;
  final Account account;
  final Widget Function(TeamAccess) workspace;
  final VoidCallback back;

  @override
  State<_ApprovalGate> createState() => _ApprovalGateState();
}

class _ApprovalGateState extends State<_ApprovalGate> {
  late Stream<TeamAccess> _approval = widget.watch();

  @override
  Widget build(BuildContext context) => StreamBuilder<TeamAccess>(
    stream: _approval,
    builder: (context, snapshot) {
      final access = snapshot.data;
      if (!snapshot.hasError && access != null && access.approved) {
        return widget.workspace(access);
      }
      return AccountPage(
        key: const ValueKey('captain_approval_state'),
        session: widget.session,
        account: widget.account,
        loading: snapshot.connectionState == ConnectionState.waiting,
        waitingApproval: true,
        onBackToTeams: widget.back,
        onRetry: snapshot.hasError
            ? () => setState(() => _approval = widget.watch())
            : null,
      );
    },
  );
}
