import '../models/chat_message.dart';

abstract interface class ChatRepository {
  Future<List<ChatMessage>> fetchMessages(String caseId);

  /// Retrying the same message ID/payload is idempotent. Failure leaves data unchanged.
  Future<ChatMessage> sendMessage(ChatMessage message);
}

abstract interface class LiveChatRepository implements ChatRepository {
  Stream<List<ChatMessage>> watchMessages(String caseId);
}

/// Includes snapshot provenance for consumers that need fresh server data.
abstract interface class ChatFeedRepository implements LiveChatRepository {
  Stream<({List<ChatMessage> messages, bool fromCache})> watchChatFeed(
    String caseId,
  );
}
