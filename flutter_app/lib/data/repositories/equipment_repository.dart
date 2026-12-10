import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';
import '../../core/network/paginated.dart';
import '../models/equipment_item.dart';

/// Clinic equipment/supply checklist API (GET/PUT /equipment-items).
class EquipmentRepository {
  EquipmentRepository(this._api);

  final ApiClient _api;

  /// GET /equipment-items?category=  (paginated)
  Future<Paginated<EquipmentItem>> list({String? category}) async {
    final qp = <String, dynamic>{};
    if (category != null && category.isNotEmpty) qp['category'] = category;
    final res = await _api.dio.get('/equipment-items', queryParameters: qp);
    return Paginated.fromJson(
        res.data as Map<String, dynamic>, EquipmentItem.fromJson);
  }

  /// PUT /equipment-items/{id}
  Future<EquipmentItem> update(int id, {String? status, String? location}) async {
    final res = await _api.dio.put('/equipment-items/$id', data: {
      'status': ?status,
      'location': ?location,
    });
    return EquipmentItem.fromJson(
        (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  static String messageFor(Object e) => apiErrorMessage(e);
}
