import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/keys.dart';
import '../../core/widgets/load_failure.dart';
import '../../core/router/routes.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../core/widgets/workspace_columns.dart';
import '../../core/widgets/workspace_page.dart';
import '../../core/widgets/workspace_scroll_view.dart';
import '../../state/case_controller.dart';
import '../../state/exam_controller.dart';
import '../../data/models/exam_script.dart';
import '../../data/models/timing_rule.dart';
import '../../state/session_controller.dart';
import '../../state/task_controller.dart';
import '../../state/team_controller.dart';
import 'widgets/active_case_card.dart';
import 'widgets/ask_case_card.dart';
import 'widgets/assignment_tile.dart';
import 'widgets/team_readiness_card.dart';
import 'widgets/workspace_notices.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final caseCtrl = context.watch<CaseController>();
    final team = context.watch<TeamController>();
    final exams = context.watch<ExamController>();
    ExamScript? assignedScript(String? route) {
      if (route == null) return null;
      final uri = Uri.tryParse(route);
      final path = uri?.pathSegments;
      if (path == null ||
          path.length != 4 ||
          path[0] != 'case' ||
          path[1] != 'witness' ||
          path[3] != 'exam') {
        return null;
      }
      return exams.scriptFor(
        path[2],
        uri!.queryParameters['phase'] == 'cross'
            ? TrialPhase.cross
            : TrialPhase.direct,
      );
    }

    final tasks = context.watch<TaskController>();
    final assignments = tasks.tasksFor(session.currentTeammateId);
    final loaded = caseCtrl.isLoaded && team.isLoaded && tasks.isLoaded;
    final me = team.byId(session.currentTeammateId);
    final greeting = greetingFor(session.clock.now());

    return WorkspacePage(
      actions: session.sharedWorkspace ? const [WorkspaceNotices()] : null,
      title: me == null ? 'Home' : '$greeting, ${me.firstName}',
      child: caseCtrl.loadFailed || team.loadFailed || tasks.loadFailed
          ? Center(
              child: LoadFailure(
                title: 'Could not load your workspace',
                onRetry: () async {
                  await Future.wait([
                    if (caseCtrl.loadFailed) caseCtrl.load(),
                    if (team.loadFailed) team.load(),
                    if (tasks.loadFailed) tasks.load(),
                  ]);
                },
              ),
            )
          : loaded
          ? WorkspaceScrollView(
              storageKey: const PageStorageKey('home_scroll'),
              children: [
                ActiveCaseCard(
                  key: GavelKeys.homeActiveCase,
                  caseFile: caseCtrl.activeCase!,
                  daysUntilTrial: caseCtrl.daysUntilTrial,
                  readiness: tasks.teamReadiness,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  !session.persistsLocalWork
                      ? session.sharedWorkspace
                            ? 'Shared workspace · Private drafts stay in this session'
                            : 'Demo workspace · Work stays in this session'
                      : session.sharedWorkspace
                      ? 'Shared workspace · Drafts are saved in this browser'
                      : 'Demo workspace · Work is saved in this browser',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.xxl),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        key: GavelKeys.homeStatExhibits,
                        value: '${caseCtrl.exhibits.length}',
                        label: 'Exhibits',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        key: GavelKeys.homeStatWitnesses,
                        value: '${caseCtrl.witnesses.length}',
                        label: 'Witnesses',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        key: GavelKeys.homeStatTasks,
                        value: '${tasks.tasks.length}',
                        label: 'Team tasks',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xxl),
                const Divider(),
                const SizedBox(height: Spacing.lg),
                WorkspaceColumns(
                  primary: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(title: 'Your assignments'),
                      if (assignments.isEmpty)
                        const Text('You have no assignments yet.'),
                      for (final (task, script) in assignments.map(
                        (task) => (task, assignedScript(task.workRoute)),
                      ))
                        AssignmentTile(
                          key: GavelKeys.homeAssignment(task.id),
                          task: task,
                          script: script,
                          reviewerName: team
                              .byId(script?.reviewerId ?? '')
                              ?.name,
                          onOpen: () => context.push(
                            task.workRoute ?? Routes.teamTask(task.id),
                          ),
                          dueLabel: dueLabel(task.dueDate, session.clock.now()),
                        ),
                    ],
                  ),
                  secondary: Column(
                    children: [
                      AskCaseCard(
                        key: GavelKeys.homeAskCase,
                        onTap: () => context.go(Routes.research),
                      ),
                      const SizedBox(height: Spacing.xxl),
                      TeamReadinessCard(
                        key: GavelKeys.homeTeamReadiness,
                        readiness: tasks.teamReadiness,
                        doneCount: tasks.doneCount,
                        taskCount: tasks.tasks.length,
                        teammates: team.teammates,
                        readinessFor: tasks.readinessFor,
                      ),
                    ],
                  ),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
