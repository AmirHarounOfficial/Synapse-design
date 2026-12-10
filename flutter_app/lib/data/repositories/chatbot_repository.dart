import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/chatbot.dart';

/// The help assistant and parents' questions to the nurse.
///
/// The AI is called only through the server (`/chatbot/ask`), which holds the
/// key and decides the role from the account. The app never holds an AI key.
class ChatbotRepository {
  ChatbotRepository(this._api);

  final ApiClient _api;

  Future<Paginated<ChatbotConversation>> list({String? status}) async {
    final res = await _api.dio.get('/chatbot-conversations', queryParameters: {
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, ChatbotConversation.fromJson);
  }

  Future<ChatbotConversation> show(int id) async =>
      ChatbotConversation.fromJson(dataOf(await _api.dio.get('/chatbot-conversations/$id')));

  /// Adds a message to a conversation; returns the updated conversation.
  Future<ChatbotConversation> postMessage(int conversationId, String body) async => ChatbotConversation.fromJson(
      dataOf(await _api.dio.post('/chatbot-conversations/$conversationId/messages', data: {'body': body})));

  /// Parent opens a question to the nurse.
  Future<ChatbotConversation> start({required String subject, required String body, String? priority}) async {
    final res = await _api.dio.post('/chatbot-conversations', data: {
      'subject': subject,
      'body': body,
      'priority': ?priority,
    });
    return ChatbotConversation.fromJson(dataOf(res));
  }

  /// Nurse closes a conversation.
  Future<ChatbotConversation> resolve(int id) async =>
      ChatbotConversation.fromJson(dataOf(await _api.dio.post('/chatbot-conversations/$id/resolve')));

  /// Asks the AI assistant. [history] items: `{'role': 'user'|'assistant', 'content': '…'}`.
  Future<String> ask(String message, {List<Map<String, String>> history = const [], int? conversationId}) async {
    final res = await _api.dio.post('/chatbot/ask', data: {
      'message': message,
      'history': history,
      'conversation_id': ?conversationId,
    });
    return (res.data as Map<String, dynamic>)['reply'] as String? ?? '';
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
