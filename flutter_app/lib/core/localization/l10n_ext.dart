import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'locale_cubit.dart';

/// Bilingual helpers on [BuildContext] that mirror the React export's inline
/// `isRTL ? 'عربى' : 'English'` pattern.
extension L10nContext on BuildContext {

  /// Reads the language from [Localizations], which also registers the widget
  /// to rebuild when the language changes (in every build mode; the earlier
  /// check used a debug-only flag, so release builds never rebuilt).
  bool get isRTL => languageCode == 'ar';

  bool get isRTLRead => read<LocaleCubit>().state.isRTL;

  String get languageCode =>
      Localizations.maybeLocaleOf(this)?.languageCode ?? read<LocaleCubit>().state.languageCode;

  /// Pick the string for the active language: `context.tr(en: 'Home', ar: 'الرئيسية')`.
  String tr({required String en, required String ar}) => isRTL ? ar : en;

  /// Read-only translation lookup for async callbacks & event handlers.
  String trRead({required String en, required String ar}) => isRTLRead ? ar : en;
}
