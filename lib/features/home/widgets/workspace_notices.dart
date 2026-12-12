import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/routes.dart';
import '../../../core/widgets/section_header.dart';
import '../../../state/notices_controller.dart';
import '../../../state/role_controller.dart';
import '../../../state/schedule_controller.dart';
import '../../../state/session_controller.dart';

class WorkspaceNotices extends StatelessWidget {
  const WorkspaceNotices({super.key});

  @override
  Widget build(BuildContext context) {
    final notices = context.watch<NoticesController?>();
    if (notices == null) return const SizedBox.shrink();
    final session = context.watch<SessionController>();
    final roles = context.watch<RoleController>();
    final schedule = context.watch<ScheduleController>();
    final unread = notices.unreadMessages;
    final items = [
      if (!roles.loadFailed)
        for (final id in notices.roleIds)
          if (roles.byId(id) case final role?)
            _notice(
              context,
              key: 'role_${role.id}',
              title: 'Assigned role: ${role.title}',
              route: Routes.assignRole(role.id),
              dismiss: () => notices.dismissRole(role.id),
            ),
      if (unread > 0)
        _notice(
          context,
          key: 'team_chat',
          title: unread == 1
              ? '1 new chat message'
              : '$unread new chat messages',
          route: Routes.teamChat,
        ),
      if (!schedule.loadFailed)
        for (final practice in schedule.upcomingForNotices(session.clock.now()))
          if (!notices.practiceDismissed(practice.id, practice.startsAt))
            _notice(
              context,
              key: 'practice_${practice.id}',
              title: 'Upcoming practice: ${practice.title}',
              detail: DateFormat.MMMd().add_jm().format(
                practice.startsAt.toLocal(),
              ),
              route: Routes.practiceAgenda(practice.id),
              dismiss: () =>
                  notices.dismissPractice(practice.id, practice.startsAt),
            ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        const SectionHeader(title: 'Team notices'),
        ...items,
      ],
    );
  }

  Widget _notice(
    BuildContext context, {
    required String key,
    required String title,
    required String route,
    String? detail,
    VoidCallback? dismiss,
  }) => ListTile(
    key: ValueKey('notice_$key'),
    title: Text(title),
    subtitle: detail == null ? null : Text(detail),
    onTap: () => context.push(route),
    trailing: dismiss == null
        ? null
        : IconButton(
            key: ValueKey('dismiss_notice_$key'),
            icon: const Icon(Icons.close),
            tooltip: 'Dismiss $title',
            onPressed: dismiss,
          ),
  );
}
