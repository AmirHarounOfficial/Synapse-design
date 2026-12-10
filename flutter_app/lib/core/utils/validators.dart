/// Jordanian phone numbers and national numbers.
abstract final class Validators {
  /// Mobile: 077 / 078 / 079 + 7 digits, written 07X XXX XXXX, +962 7X XXX XXXX or 00962 7X…
  static final RegExp _jordanMobile = RegExp(r'^(?:\+962|00962|0)7[789]\d{7}$');

  /// Landline: area code 2, 3, 5 or 6 + 7 digits (for example 06 555 0100 in Amman).
  static final RegExp _jordanLandline = RegExp(r'^(?:\+962|00962|0)[2356]\d{7}$');

  static String _strip(String phone) => phone.replaceAll(RegExp(r'[\s\-()]'), '');

  static bool isValidJordanMobile(String phone) => _jordanMobile.hasMatch(_strip(phone));

  static bool isValidJordanPhone(String phone) {
    final p = _strip(phone);
    return _jordanMobile.hasMatch(p) || _jordanLandline.hasMatch(p);
  }

  /// The number in the form the server expects for mobiles: 07XXXXXXXX.
  static String normalizeJordanMobile(String phone) {
    final digits = _strip(phone).replaceAll('+', '');
    if (digits.startsWith('00962')) return '0${digits.substring(5)}';
    if (digits.startsWith('962')) return '0${digits.substring(3)}';
    return digits;
  }

  /// Formats as the user types: `+962 79 123 4567` or `079 123 4567`.
  static String formatJordanPhone(String raw) {
    final cleaned = raw.trim();
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (cleaned.startsWith('+')) {
      if (!digits.startsWith('962')) return cleaned;
      final main = digits.substring(3);
      if (main.isEmpty) return '+962';
      if (main.length <= 2) return '+962 $main';
      if (main.length <= 5) return '+962 ${main.substring(0, 2)} ${main.substring(2)}';
      return '+962 ${main.substring(0, 2)} ${main.substring(2, 5)} ${main.substring(5, main.length.clamp(5, 9))}';
    }
    if (digits.length <= 3) return digits;
    if (digits.length <= 6) return '${digits.substring(0, 3)} ${digits.substring(3)}';
    return '${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6, digits.length.clamp(6, 10))}';
  }

  /// Jordanian national number: 10 digits. Non-Jordanian students may have a
  /// personal number or passport instead, so this field is optional in forms.
  static bool isValidNationalId(String id) => RegExp(r'^\d{10}$').hasMatch(id.replaceAll(RegExp(r'\s'), ''));

  static String formatNationalId(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10) digits = digits.substring(0, 10);
    return digits;
  }
}
