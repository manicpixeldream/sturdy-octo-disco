import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/core/storage/workspace_storage.dart';
import 'package:gavel/data/mock/mock_case_repository.dart';
import 'package:gavel/data/mock/mock_chat_repository.dart';
import 'package:gavel/data/mock/mock_role_repository.dart';
import 'package:gavel/data/mock/mock_schedule_repository.dart';
import 'package:gavel/data/mock/seed_data.dart';
import 'package:gavel/data/models/case_file.dart';
import 'package:gavel/data/models/chat_message.dart';
import 'package:gavel/data/models/practice_session.dart';
import 'package:gavel/data/models/role_assignment.dart';
import 'package:gavel/data/repositories/chat_repository.dart';
import 'package:gavel/data/repositories/role_repository.dart';
import 'package:gavel/state/notices_controller.dart';
import 'package:gavel/state/role_controller.dart';
import 'package:gavel/state/schedule_controller.dart';

import '../helpers/chat_fixture.dart';

typedef _Snapshot = ({List<ChatMessage> messages, bool fromCache});

class _Feed extends MockChatRepository implements ChatFeedRepository {
  final snapshots = StreamController<_Snapshot>.broadcast();
  int subscriptions = 0;

  @override
  Stream<_Snapshot> watchChatFeed(String caseId) async* {
    subscriptions++;
    yield (messages: [], fromCache: true);
    yield* snapshots.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String caseId) =>
      watchChatFeed(caseId).map((snapshot) => snapshot.messages);
}

class _Roster extends MockRoleRepository implements LiveRoleRepository {
  _Roster() : super(memberIds: {'tm_sofia'}, dueDate: DateTime.utc(2027));
  final snapshots = StreamController<RoleRoster>.broadcast();

  @override
  Stream<RoleRoster> watchRoleRoster() async* {
    yield ('case_harmon', MockRoleRepository.roles, []);
    yield* snapshots.stream;
  }

  @override
  Future<RoleAssignment> assignForCase(
    String caseId,
    String roleId,
    String teammateId,
  ) => throw UnimplementedError();
}

class _Cases extends MockCaseRepository {
  _Cases(SeedData seed)
    : active = seed.caseFile,
      super(activeCase: seed.caseFile, exhibits: [], witnesses: []);

  CaseFile active;

  @override
  Future<CaseFile> fetchActiveCase() async => active;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('chat reuses one feed, ignores cache and self, and keeps read state by account and case', () async {
    final feed = _Feed();
    final seed = SeedData.harmon(today: DateTime.utc(2027));
    final cases = _Cases(seed);
    final fixture = await ChatFixture.create(
      repository: feed,
      caseRepository: cases,
    );
    final roles = RoleController(_Roster(), fixture.tasks);
    final storage = WorkspaceStorage.memory();
    final notices = NoticesController(
      fixture.cases,
      roles,
      fixture.chat,
      'tm_sofia',
      storage,
    );
    addTearDown(() async {
      notices.dispose();
      roles.dispose();
      fixture.dispose();
      await feed.snapshots.close();
    });
    final activeSubscriptions = feed.subscriptions;
    ChatMessage message(
      String id,
      int minute, {
      String sender = 'other',
      String? caseId,
    }) => ChatMessage(
      id: id,
      caseId: caseId ?? seed.caseFile.id,
      senderId: sender,
      text: 'Ready',
      createdAt: DateTime.utc(2027, 1, 1, 0, minute),
    );
    final old = message('old', 1);
    final incoming = message('incoming', 2);
    final own = message('own', 3, sender: 'tm_sofia');

    Future<void> emit(List<ChatMessage> messages, {bool cache = false}) async {
      feed.snapshots.add((messages: messages, fromCache: cache));
      await _settle();
    }

    await emit([old], cache: true);
    expect(notices.unreadMessages, 0);
    await emit([old]);
    expect(notices.unreadMessages, 0);
    await emit([old, incoming, own], cache: true);
    expect(notices.unreadMessages, 0);
    await emit([old, incoming, own]);
    await emit([old, incoming, own]);
    expect(notices.unreadMessages, 1);
    expect(feed.subscriptions, activeSubscriptions);

    notices.setChatVisible(true);
    expect(notices.unreadMessages, 0);
    final newer = message('newer', 4);
    await emit([old, incoming, own, newer]);
    expect(notices.unreadMessages, 0);
    notices.setChatVisible(false);
    final later = message('later', 5);
    await emit([old, incoming, own, newer, later]);
    expect(notices.unreadMessages, 1);

    final otherAccount = NoticesController(
      fixture.cases,
      roles,
      fixture.chat,
      'other',
      storage,
    );
    addTearDown(otherAccount.dispose);
    expect(otherAccount.unreadMessages, 0);

    cases.active = seed.caseFile.copyWith(id: 'next_case');
    await fixture.cases.load();
    await _settle();
    await emit([message('next', 1, caseId: 'next_case')]);
    expect(notices.unreadMessages, 0);
    cases.active = seed.caseFile;
    await fixture.cases.load();
    await _settle();
    await emit([old, incoming, own, newer, later]);
    expect(notices.unreadMessages, 1);
  });

  test('a role returning after reassignment reappears and rescheduled practice can notify again', () async {
    final fixture = await ChatFixture.create();
    final repository = _Roster();
    final roles = RoleController(repository, fixture.tasks);
    await roles.load();
    await _settle();
    final notices = NoticesController(
      fixture.cases,
      roles,
      fixture.chat,
      'tm_sofia',
      null,
    );
    addTearDown(() async {
      notices.dispose();
      roles.dispose();
      fixture.dispose();
      await repository.snapshots.close();
    });
    final caseId = fixture.cases.activeCase!.id;
    final role = MockRoleRepository.roles.first;
    Future<void> assignTo(String member) async {
      repository.snapshots.add((
        caseId,
        [role],
        [RoleAssignment(roleId: role.id, teammateId: member, tasks: [])],
      ));
      await _settle();
    }

    await assignTo('tm_sofia');
    expect(notices.roleIds, [role.id]);
    notices.dismissRole(role.id);
    expect(notices.roleIds, isEmpty);
    await assignTo('someone_else');
    await assignTo('tm_sofia');
    expect(notices.roleIds, [role.id]);

    final now = DateTime.utc(2027, 1, 3, 23);
    final practice = PracticeSession(
      id: 'practice',
      title: 'Rehearsal',
      startsAt: now.add(const Duration(hours: 2)),
      durationMinutes: 30,
      location: 'School',
      participantIds: ['tm_sofia'],
    );
    final other = practice.copyWith(id: 'other', participantIds: ['other']);
    final schedule = ScheduleController(
      MockScheduleRepository([practice, other]),
      fixture.chat.clock,
      'tm_sofia',
    );
    addTearDown(schedule.dispose);
    await schedule.load();
    expect(schedule.upcomingForNotices(now), [practice]);
    expect(
      schedule.upcomingForNotices(now.add(const Duration(hours: 3))),
      isEmpty,
    );
    notices.dismissPractice(practice.id, practice.startsAt);
    expect(notices.practiceDismissed(practice.id, practice.startsAt), isTrue);
    expect(
      notices.practiceDismissed(
        practice.id,
        practice.startsAt.add(const Duration(hours: 1)),
      ),
      isFalse,
    );
  });
}
