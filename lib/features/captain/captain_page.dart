import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/gavel_theme.dart';
import 'captain_controller.dart';
import 'captain_repository.dart';

class CaptainPage extends StatefulWidget {
  const CaptainPage({
    super.key,
    required this.repository,
    required this.openTeam,
    required this.onBack,
    required this.joinAsMember,
    this.openNewTeam = true,
    this.currentTeam,
    required this.signOut,
    required this.inviteBase,
  });

  final CaptainRepository repository;
  final ValueChanged<String> openTeam;
  final VoidCallback onBack, joinAsMember;
  final bool openNewTeam;
  final CaptainTeam? currentTeam;
  final Future<void> Function() signOut;
  final Uri inviteBase;

  @override
  State<CaptainPage> createState() => _CaptainPageState();
}

class _CaptainPageState extends State<CaptainPage> {
  late final _controller = CaptainController(
    widget.repository,
    currentTeam: widget.currentTeam,
  );
  final _name = TextEditingController();
  final _case = TextEditingController();
  final _form = GlobalKey<FormState>();
  DateTime _date = DateTime.now().add(const Duration(days: 23));
  int _days = 7;

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    _case.dispose();
    super.dispose();
  }

  String _link(String code) => widget.inviteBase
      .replace(queryParameters: {'invite': code}, fragment: '')
      .toString();

  Future<void> _share(
    BuildContext context,
    String code, {
    required bool text,
  }) async {
    final link = _link(code);
    var feedback = 'Invite link copied.';
    try {
      if (text) {
        final launched = await launchUrl(
          Uri(scheme: 'sms', query: 'body=${Uri.encodeComponent(link)}'),
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
        feedback = 'Text messaging is unavailable here. Invite link copied.';
      }
      await Clipboard.setData(ClipboardData(text: link));
    } catch (_) {
      feedback =
          'Could not share the invite. You can select and copy the link below.';
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(feedback)));
    }
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    String? created;
    final saved = await _controller.run(() async {
      created = await widget.repository.createTeam(
        _name.text.trim(),
        _case.text.trim(),
        _date,
      );
    });
    if (saved && mounted) {
      _name.clear();
      _case.clear();
      if (widget.openNewTeam && created != null) widget.openTeam(created!);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gavel',
    debugShowCheckedModeBanner: false,
    theme: GavelThemeVariant.light.data,
    home: Builder(
      builder: (context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: const Text('Captain dashboard'),
            leading: BackButton(onPressed: widget.onBack),
            actions: [
              TextButton(
                onPressed: _controller.busy
                    ? null
                    : () => _controller.run(widget.signOut),
                child: const Text('Sign out'),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  spacing: 16,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton(
                      key: const ValueKey('captain_join_as_member'),
                      onPressed: _controller.busy ? null : widget.joinAsMember,
                      child: const Text('Join a team as a member'),
                    ),
                    if (_controller.busy) const LinearProgressIndicator(),
                    if (_controller.failed) ...[
                      const Text('Could not complete the request. Try again.'),
                      if (_controller.teams == null)
                        TextButton(
                          onPressed: _controller.retry,
                          child: const Text('Reload teams'),
                        ),
                    ],
                    Form(
                      key: _form,
                      child: Column(
                        spacing: 16,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Create a team',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          TextFormField(
                            key: const ValueKey('captain_team_name'),
                            controller: _name,
                            maxLength: 100,
                            decoration: const InputDecoration(
                              labelText: 'Team name',
                            ),
                            validator: (value) =>
                                value?.trim().isNotEmpty == true
                                ? null
                                : 'Enter a team name.',
                          ),
                          TextFormField(
                            key: const ValueKey('captain_case_title'),
                            controller: _case,
                            maxLength: 160,
                            decoration: const InputDecoration(
                              labelText: 'Case name',
                            ),
                            validator: (value) =>
                                value?.trim().isNotEmpty == true
                                ? null
                                : 'Enter a case name.',
                          ),
                          OutlinedButton(
                            key: const ValueKey('captain_trial_date'),
                            onPressed: _controller.busy
                                ? null
                                : () async {
                                    final now = DateTime.now();
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _date,
                                      firstDate: DateTime(now.year - 1),
                                      lastDate: DateTime(now.year + 5),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _date = picked);
                                    }
                                  },
                            child: Text(
                              'Trial date · ${MaterialLocalizations.of(context).formatMediumDate(_date)}',
                            ),
                          ),
                          FilledButton(
                            key: const ValueKey('captain_create_team'),
                            onPressed: _controller.busy ? null : _create,
                            child: const Text('Create team'),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      widget.currentTeam == null
                          ? 'Your teams'
                          : 'Current team',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    for (final team in _controller.teams ?? <CaptainTeam>[])
                      _teamCard(context, team),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _teamCard(BuildContext context, CaptainTeam team) {
    final data = _controller.details[team.id];
    final available =
        data?.invites
            .where(
              (item) => item.active && item.expiresAt.isAfter(DateTime.now()),
            )
            .toList() ??
        [];
    final disabled = _controller.busy;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(team.name, style: Theme.of(context).textTheme.titleLarge),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: ValueKey('captain_open_${team.id}'),
                  onPressed: disabled ? null : () => widget.openTeam(team.id),
                  child: const Text('Open workspace'),
                ),
                TextButton(
                  key: ValueKey('captain_refresh_${team.id}'),
                  onPressed: disabled
                      ? null
                      : () => _controller.refresh(team.id),
                  child: const Text('Refresh invites and requests'),
                ),
              ],
            ),
            if (data != null) ...[
              const Text('Active invites'),
              if (available.isEmpty) const Text('No active invites.'),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<int>(
                    key: ValueKey('captain_expiry_${team.id}'),
                    value: _days,
                    items: [
                      for (final days in [1, 7, 30])
                        DropdownMenuItem(
                          value: days,
                          child: Text(
                            'Expires in $days ${days == 1 ? 'day' : 'days'}',
                          ),
                        ),
                    ],
                    onChanged: disabled
                        ? null
                        : (value) => setState(() => _days = value ?? 7),
                  ),
                  FilledButton(
                    key: ValueKey('captain_invite_${team.id}'),
                    onPressed: disabled
                        ? null
                        : () => _controller.run(
                            () => widget.repository.createInvite(
                              team.id,
                              DateTime.now().add(Duration(days: _days)),
                            ),
                            refreshTeam: team.id,
                          ),
                    child: const Text('Create invite'),
                  ),
                ],
              ),
              for (final invite in available) ...[
                SelectableText(
                  invite.code,
                  key: ValueKey('captain_code_${invite.code}'),
                ),
                SelectableText(_link(invite.code)),
                Text(
                  'Expires ${MaterialLocalizations.of(context).formatMediumDate(invite.expiresAt)}',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: ValueKey('captain_text_${invite.code}'),
                      onPressed: () => _share(context, invite.code, text: true),
                      child: const Text('Text'),
                    ),
                    TextButton(
                      key: ValueKey('captain_copy_${invite.code}'),
                      onPressed: () =>
                          _share(context, invite.code, text: false),
                      child: const Text('Copy link'),
                    ),
                    TextButton(
                      key: ValueKey('captain_copy_code_${invite.code}'),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: invite.code),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Invite code copied.'),
                            ),
                          );
                        }
                      },
                      child: const Text('Copy code'),
                    ),
                    TextButton(
                      key: ValueKey('captain_deactivate_${invite.code}'),
                      onPressed: disabled
                          ? null
                          : () => _controller.run(
                              () => widget.repository.deactivateInvite(
                                invite.code,
                              ),
                              refreshTeam: team.id,
                            ),
                      child: const Text('Deactivate'),
                    ),
                  ],
                ),
              ],
              const Text('Pending members'),
              if (data.pending.isEmpty) const Text('No pending requests.'),
              for (final member in data.pending)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(member.name),
                    TextButton(
                      key: ValueKey('captain_accept_${member.uid}'),
                      onPressed: disabled
                          ? null
                          : () => _controller.run(
                              () => widget.repository.approve(team.id, member),
                              refreshTeam: team.id,
                            ),
                      child: const Text('Accept'),
                    ),
                    TextButton(
                      key: ValueKey('captain_decline_${member.uid}'),
                      onPressed: disabled
                          ? null
                          : () => _controller.run(
                              () => widget.repository.decline(
                                team.id,
                                member.uid,
                              ),
                              refreshTeam: team.id,
                            ),
                      child: const Text('Decline'),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
