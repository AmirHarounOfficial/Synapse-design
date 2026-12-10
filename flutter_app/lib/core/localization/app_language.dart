/// The app's current language, for code without a BuildContext (for example
/// error messages built in repositories). Kept in step by [LocaleCubit].
abstract final class AppLanguage {
  static String code = 'en';

  static bool get isArabic => code == 'ar';

  static String pick({required String en, required String ar}) => isArabic ? ar : en;
}
