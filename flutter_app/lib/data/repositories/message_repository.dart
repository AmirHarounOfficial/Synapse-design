import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/message.dart';
import '../models/parent_account.dart';

/// Messages inside the school.
///
/// The nurse writes to one person, all parents, all drivers, a grade
/// (`grade_<n>`) or everyone. Parents and drivers write to the nurses.
class MessageRepository {
  MessageRepository(this._api);

  final ApiClient _api;

  Future<Paginated<Message>> list({String? status, String? category, String? box}) async {
    final res = await _api.dio.get('/messages', queryParameters: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (category != null && category.isNotEmpty) 'category': category,
      'box': ?box,
    });
    return Paginated.fromJson(res.data as Map<String, dynamic>, Message.fromJson);
  }

  Future<Message> show(int id) async => Message.fromJson(dataOf(await _api.dio.get('/messages/$id')));

  /// People the signed-in user may write to.
  Future<List<MessageRecipient>> recipients() async {
    final res = await _api.dio.get('/messages/recipients');
    return ((res.data as Map<String, dynamic>)['data'] as List).cast<Map<String, dynamic>>().map(MessageRecipient.fromJson).toList();
  }

  /// [category]: general | health | attendance | transport | urgent.
  /// [recipientType]: individual | sector | multi | nurses.
  Future<Message> send({
    required String subject,
    required String body,
    String category = 'general',
    String? recipientType,
    int? recipientId,
    String? targetSector,
    List<int>? recipientIds,
  }) async {
    final res = await _api.dio.post('/messages', data: {
      'subject': subject,
      'body': body,
      'category': category,
      'recipient_type': ?recipientType,
      'recipient_id': ?recipientId,
      'target_sector': ?targetSector,
      if (recipientIds != null && recipientIds.isNotEmpty) 'recipient_ids': recipientIds,
    });
    return Message.fromJson(dataOf(res));
  }

  /// Parents and drivers: a message to the school nurses.
  Future<Message> sendToNurses({required String subject, required String body, String category = 'general'}) =>
      send(subject: subject, body: body, category: category, recipientType: 'nurses');

  Future<Message> markRead(int id) async => Message.fromJson(dataOf(await _api.dio.post('/messages/$id/read')));

  Future<Message> reply(int id, String body) async =>
      Message.fromJson(dataOf(await _api.dio.post('/messages/$id/reply', data: {'body': body})));

  static String messageFor(Object e) => apiErrorMessage(e);
}
