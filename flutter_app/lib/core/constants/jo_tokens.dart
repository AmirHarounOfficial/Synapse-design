/// Country values for the Hashemite Kingdom of Jordan.
///
/// Items marked "to check" are the best current understanding and should be
/// confirmed by someone who knows the Jordanian rules before launch.
abstract final class JoTokens {
  // Emergency: one number for ambulance, civil defence and police.
  static const String emergencyNumber = '911';

  // Phone: +962, mobiles 077 / 078 / 079 followed by 7 digits.
  static const String countryCode = '+962';
  static const String phoneHint = '07X XXX XXXX';

  // Dates and time.
  static const String dateFormat = 'dd/MM/yyyy';
  static const String timeZone = 'Asia/Amman';

  /// School week: Sunday to Thursday (weekend Friday and Saturday).
  static const List<int> schoolDays = [DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday];

  // Currency (not used in the app today; kept for invoices and reports).
  static const String currencyCode = 'JOD';
  static const String currencySymbol = 'JD';
  static const String currencySymbolAr = 'د.أ';
  static const int currencyDecimals = 3;

  // The 12 governorates.
  static const List<({String en, String ar})> governorates = [
    (en: 'Amman', ar: 'عمّان'),
    (en: 'Irbid', ar: 'إربد'),
    (en: 'Zarqa', ar: 'الزرقاء'),
    (en: 'Balqa', ar: 'البلقاء'),
    (en: 'Madaba', ar: 'مأدبا'),
    (en: 'Mafraq', ar: 'المفرق'),
    (en: 'Jerash', ar: 'جرش'),
    (en: 'Ajloun', ar: 'عجلون'),
    (en: 'Karak', ar: 'الكرك'),
    (en: 'Tafilah', ar: 'الطفيلة'),
    (en: "Ma'an", ar: 'معان'),
    (en: 'Aqaba', ar: 'العقبة'),
  ];

  // Default map position: Amman.
  static const double defaultLat = 31.9539;
  static const double defaultLng = 35.9106;

  // Authorities (to check).
  static const String healthAuthority = 'Ministry of Health (Jordan)';
  static const String healthAuthorityAr = 'وزارة الصحة الأردنية';
  static const String educationAuthority = 'Ministry of Education (Jordan)';
  static const String educationAuthorityAr = 'وزارة التربية والتعليم الأردنية';
  static const String nursingLicenceAuthority = 'Jordan Nursing Council';
  static const String nursingLicenceAuthorityAr = 'المجلس التمريضي الأردني';
  static const String foodDrugAuthority = 'Jordan Food and Drug Administration (JFDA)';
  static const String foodDrugAuthorityAr = 'المؤسسة العامة للغذاء والدواء';
  static const String weatherService = 'Jordan Meteorological Department';
  static const String weatherServiceAr = 'دائرة الأرصاد الجوية الأردنية';
  static const List<String> licenseAuthorities = [nursingLicenceAuthority, healthAuthority];

  // Data protection (to check).
  static const String dataProtectionLaw = 'Personal Data Protection Law No. 24 of 2023';
  static const String dataProtectionLawAr = 'قانون حماية البيانات الشخصية رقم 24 لسنة 2023';

  // Curricula offered in Jordanian schools.
  static const List<String> curricula = ['Jordanian National', 'British (IGCSE)', 'American', 'IB', 'Other'];
}
