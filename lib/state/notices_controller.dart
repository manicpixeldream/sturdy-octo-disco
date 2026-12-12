import 'package:flutter/foundation.dart';

import '../core/storage/workspace_storage.dart';
import '../data/models/chat_message.dart';
import 'case_controller.dart';
import 'chat_controller.dart';
import 'role_controller.dart';

typedef _MessagePosition = ({DateTime time, String id});

class NoticesController extends ChangeNotifier {
  NoticesController(
    this.cases,
    this.roles,
    this.chat,
    this.memberId,
    WorkspaceStorage? storage,
  ) : _storage = storage ?? WorkspaceStorage.memory() {
    cases.addListener(_update);
    roles.addListener(_update);
    chat.addListener(_update);
    _update();
  }

  final CaseController cases;
  final RoleController roles;
  final ChatController chat;
  final String memberId;
  final WorkspaceStorage _storage;

  String? _caseId;
  bool _chatVisible = false;
  Set<String> _assignedRoles = {};
  final _dismissedRoles = <String>{};
  final _dismissedPractices = <String, String>{};
  _MessagePosition? _seen;
  int unreadMessages = 0;

  String get _key =>
      'notices.${Uri.encodeComponent(memberId)}.${Uri.encodeComponent(_caseId!)}';

  Iterable<String> get roleIds =>
      _assignedRoles.where((id) => !_dismissedRoles.contains(id));

  bool practiceDismissed(String id, DateTime startsAt) =>
      _dismissedPractices[id] == startsAt.toUtc().toIso8601String();

  void dismissRole(String id) {
    if (!_assignedRoles.contains(id)) return;
    _dismissedRoles.add(id);
    _save();
    notifyListeners();
  }

  void dismissPractice(String id, DateTime startsAt) {
    if (_caseId == null) return;
    _dismissedPractices[id] = startsAt.toUtc().toIso8601String();
    _save();
    notifyListeners();
  }

  void setChatVisible(bool visible) {
    if (_chatVisible == visible) return;
    _chatVisible = visible;
    _update();
  }

  void _update() {
    final nextCase = cases.activeCase?.id;
    if (nextCase != _caseId) {
      _caseId = nextCase;
      _assignedRoles = {};
      _dismissedRoles.clear();
      _dismissedPractices.clear();
      _seen = null;
      unreadMessages = 0;
      if (nextCase != null) {
        _storage.read(_key, (value) {
          final data = value as Map<String, dynamic>;
          _dismissedRoles.addAll(List<String>.from(data['roles'] as List));
          _dismissedPractices.addAll(
            Map<String, String>.from(data['practices'] as Map),
          );
          if (data['time'] case final String time) {
            _seen = (time: DateTime.parse(time), id: data['message'] as String);
          }
          return true;
        });
      }
    }
    if (nextCase != null) {
      if (roles.caseId == nextCase && !roles.loadFailed) {
        _assignedRoles = {
          for (final role in roles.assignments)
            if (role.teammateId == memberId) role.roleId,
        };
        final previousCount = _dismissedRoles.length;
        _dismissedRoles.retainAll(_assignedRoles);
        if (_dismissedRoles.length != previousCount) _save();
      }
      final messages = chat.serverMessages;
      if (chat.caseId == nextCase && messages != null) {
        _applyMessages(messages);
      }
    }
    notifyListeners();
  }

  void _applyMessages(List<ChatMessage> messages) {
    final latest = messages.fold<_MessagePosition>(
      (time: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true), id: ''),
      (latest, message) => _after(message, latest)
          ? (time: message.createdAt, id: message.id)
          : latest,
    );
    final seen = _seen;
    if (seen == null ||
        (_chatVisible &&
            (latest.time.isAfter(seen.time) ||
                (latest.time.isAtSameMomentAs(seen.time) &&
                    latest.id.compareTo(seen.id) > 0)))) {
      _seen = latest;
      _save();
    }
    unreadMessages = messages
        .where(
          (message) => message.senderId != memberId && _after(message, _seen!),
        )
        .length;
  }

  static bool _after(ChatMessage message, _MessagePosition marker) =>
      message.createdAt.isAfter(marker.time) ||
      (message.createdAt.isAtSameMomentAs(marker.time) &&
          message.id.compareTo(marker.id) > 0);

  void _save() => _storage.write(_key, {
    'roles': _dismissedRoles.toList(),
    'practices': _dismissedPractices,
    'time': _seen?.time.toUtc().toIso8601String(),
    'message': _seen?.id,
  });

  @override
  void dispose() {
    cases.removeListener(_update);
    roles.removeListener(_update);
    chat.removeListener(_update);
    super.dispose();
  }
}
