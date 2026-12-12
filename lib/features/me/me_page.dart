import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/spacing.dart';
import '../../core/widgets/workspace_page.dart';
import '../../core/widgets/workspace_scroll_view.dart';
import '../../core/widgets/workspace_columns.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../core/widgets/initials_avatar.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/load_failure.dart';
import '../../state/team_controller.dart';
import '../../state/task_controller.dart';
import '../../state/role_controller.dart';
import '../../state/session_controller.dart';
import 'widgets/my_task_tile.dart';
import 'widgets/quick_access_grid.dart';

class MePage extends StatelessWidget {
  const MePage({
    super.key,
    this.onSignOut,
    this.accountEmail,
    this.onCaptainDashboard,
  });

  final Future<void> Function()? onSignOut;
  final String? accountEmail;
  final VoidCallback? onCaptainDashboard;
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final roles = session.sharedWorkspace
        ? null
        : context.watch<RoleController>();
    final team = context.watch<TeamController>();
    final tasks = context.watch<TaskController>();
    final member = team.byId(session.currentTeammateId);
    final mine = tasks.tasksFor(session.currentTeammateId);
    final done = mine.where((t) => t.isDone).length;
    return WorkspacePage(
      title: 'Profile',
      child: WorkspaceScrollView(
        children: [
          if (onCaptainDashboard case final dashboard?)
            OutlinedButton(
              key: const ValueKey('profile_captain_dashboard'),
              onPressed: dashboard,
              child: const Text('Switch or join a team'),
            ),
          if (onSignOut case final signOut?) ...[
            Text(accountEmail ?? ''),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  try {
                    await signOut();
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sign out failed. Try again.'),
                      ),
                    );
                  }
                },
                child: const Text('Sign out'),
              ),
            ),
          ],
          if (team.loadFailed || tasks.loadFailed || roles?.loadFailed == true)
            LoadFailure(
              title: 'Your preparation unavailable',
              onRetry: () {
                team.load();
                tasks.load();
                roles?.load();
              },
            )
          else if (!team.isLoaded ||
              !tasks.isLoaded ||
              roles?.isLoaded == false)
            const Center(child: CircularProgressIndicator())
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InitialsAvatar(name: member?.name ?? 'You', size: 56),
                const SizedBox(width: Spacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member?.name ?? 'Your preparation',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const Text('Your preparation, in one place.'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.xl),
            Wrap(
              spacing: Spacing.xxl,
              runSpacing: Spacing.md,
              children: [
                StatTile(
                  key: const ValueKey('me_task_count'),
                  value: '${mine.length}',
                  label: 'Assigned tasks',
                ),
                StatTile(
                  key: const ValueKey('me_done_count'),
                  value: '$done',
                  label: 'Complete',
                ),
                StatTile(value: '${mine.length - done}', label: 'Remaining'),
              ],
            ),
            const SizedBox(height: Spacing.md),
            ProgressBar(value: tasks.readinessFor(session.currentTeammateId)),
            const SizedBox(height: Spacing.sm),
            Text(
              '$done of ${mine.length} personal tasks complete',
              key: const ValueKey('me_completion'),
            ),
            WorkspaceColumns(
              primary: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'My tasks'),
                  if (mine.isEmpty)
                    const Text(
                      'No tasks assigned yet. Visit Team to review your roles.',
                    ),
                  for (final task in mine)
                    MyTaskTile(
                      task: task,
                      today: session.clock.now(),
                      saving: tasks.isSaving(task.id),
                      failed: tasks.saveFailed(task.id),
                      onChanged: (value) => tasks.setCompleted(task.id, value),
                      onRetry: () => tasks.retryCompletion(task.id),
                    ),
                ],
              ),
              secondary: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(title: 'Quick access'),
                  QuickAccessGrid(),
                ],
              ),
            ),
            const SizedBox(height: Spacing.xl),
            Text(
              session.sharedWorkspace
                  ? 'Changes to your task status are shared with your team.'
                  : session.persistsLocalWork
                  ? 'Demo profile · Task completion and assignments are saved in this browser.'
                  : 'Demo profile · Task changes stay in this session.',
            ),
          ],
        ],
      ),
    );
  }
}
