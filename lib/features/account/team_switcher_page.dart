import 'package:material_ui/material_ui.dart';

import '../../core/theme/gavel_theme.dart';

class TeamSwitcherPage extends StatelessWidget {
  const TeamSwitcherPage({
    super.key,
    required this.teamIds,
    required this.selected,
    required this.ownedNames,
    required this.teamName,
    required this.onSelect,
    required this.onJoin,
    required this.signOut,
    this.onCreate,
  });

  final List<String> teamIds;
  final String? selected;
  final Map<String, String> ownedNames;
  final Future<String?>? Function(String) teamName;
  final ValueChanged<String> onSelect;
  final VoidCallback onJoin;
  final VoidCallback? onCreate;
  final Future<void> Function() signOut;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gavel',
    debugShowCheckedModeBanner: false,
    theme: GavelThemeVariant.light.data,
    home: Scaffold(
      appBar: AppBar(title: const Text('Your teams')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final id in teamIds)
                  FutureBuilder<String?>(
                    future: ownedNames.containsKey(id) ? null : teamName(id),
                    builder: (context, name) => ListTile(
                      key: ValueKey('switch_team_$id'),
                      title: Text(ownedNames[id] ?? name.data ?? 'Team $id'),
                      selected: selected == id,
                      onTap: () => onSelect(id),
                    ),
                  ),
                FilledButton(
                  key: const ValueKey('choose_team_member'),
                  onPressed: onJoin,
                  child: Text(
                    teamIds.isEmpty ? 'Join a team' : 'Join another team',
                  ),
                ),
                if (onCreate != null)
                  OutlinedButton(
                    key: const ValueKey('choose_team_captain'),
                    onPressed: onCreate,
                    child: const Text('Create a team'),
                  ),
                TextButton(onPressed: signOut, child: const Text('Sign out')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
