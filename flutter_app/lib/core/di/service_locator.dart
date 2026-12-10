import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/bias_incident_repository.dart';
import '../../data/repositories/bus_repository.dart';
import '../../data/repositories/care_repository.dart';
import '../../data/repositories/chatbot_repository.dart';
import '../../data/repositories/clinic_repository.dart';
import '../../data/repositories/document_repository.dart';
import '../../data/repositories/equipment_repository.dart';
import '../../data/repositories/medication_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/pharmacy_inventory_repository.dart';
import '../../data/repositories/pickup_repository.dart';
import '../../data/repositories/school_admin_repository.dart';
import '../../data/repositories/staff_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../../data/repositories/system_repository.dart';
import '../../features/auth/data/auth_repository.dart';
import '../network/api_client.dart';

final GetIt sl = GetIt.instance;

/// Registers app-wide singletons: storage, the API client and repositories.
Future<void> setupServiceLocator() async {
  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);
  sl.registerSingleton<ApiClient>(ApiClient(prefs));
  final api = sl<ApiClient>();

  sl.registerSingleton<AuthRepository>(AuthRepository(api));
  sl.registerSingleton<StudentRepository>(StudentRepository(api));
  sl.registerSingleton<MedicationRepository>(MedicationRepository(api));
  sl.registerSingleton<CareRepository>(CareRepository(api));
  sl.registerSingleton<ClinicRepository>(ClinicRepository(api));
  sl.registerSingleton<DocumentRepository>(DocumentRepository(api));
  sl.registerSingleton<PickupRepository>(PickupRepository(api));
  sl.registerSingleton<BusRepository>(BusRepository(api));
  sl.registerSingleton<NotificationRepository>(NotificationRepository(api));
  sl.registerSingleton<SystemRepository>(SystemRepository(api));
  sl.registerSingleton<MessageRepository>(MessageRepository(api));
  sl.registerSingleton<ChatbotRepository>(ChatbotRepository(api));
  sl.registerSingleton<StaffRepository>(StaffRepository(api));
  sl.registerSingleton<SchoolAdminRepository>(SchoolAdminRepository(api));
  sl.registerSingleton<AnalyticsRepository>(AnalyticsRepository(api));
  sl.registerSingleton<EquipmentRepository>(EquipmentRepository(api));
  sl.registerSingleton<PharmacyInventoryRepository>(PharmacyInventoryRepository(api));
  sl.registerSingleton<BiasIncidentRepository>(BiasIncidentRepository(api));
}
