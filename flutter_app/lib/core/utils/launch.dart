import 'package:url_launcher/url_launcher.dart';

/// Opening the phone's dialler and other apps.
abstract final class Launch {
  /// Opens the dialler with [number] (for example 911). Returns false where
  /// the device cannot place calls (web, desktop, tablets without a SIM), so
  /// the caller can show the number instead.
  static Future<bool> call(String number) async {
    final uri = Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[\s\-()]'), ''));
    try {
      return await launchUrl(uri);
    } on Object {
      return false;
    }
  }

  /// Opens a link (for example an uploaded prescription) in the browser or the
  /// app that handles the file. Returns false if nothing could open it.
  static Future<bool> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
