import 'package:flutter/foundation.dart';

/// Release builds (the Play Store app) reach the VisionGuard server only over
/// HTTPS, so sign-in tokens and camera footage never cross the network in
/// plain text. Debug and profile builds also accept http://, for testing
/// against a laptop on the same Wi-Fi.
///
/// Android's cleartext setting doesn't cover Dart's own HTTP client, so the
/// app checks this itself before every request that carries a sign-in token.
const allowPlainHttp = !kReleaseMode;

/// The example address shown in Settings.
const exampleServerUrl = allowPlainHttp ? 'http://192.168.1.10:8000' : 'https://vision.example.com';

const httpsRequiredMessage = 'The server address must start with https://. Change it in Settings.';

/// Marks a request the app refused to send because the server address isn't
/// secure (see [allowPlainHttp]).
class InsecureServerAddress implements Exception {
  const InsecureServerAddress();
  @override
  String toString() => httpsRequiredMessage;
}

/// True if requests to [url] may carry the user's sign-in token.
bool isAllowedServerUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return false;
  return uri.scheme == 'https' || (allowPlainHttp && uri.scheme == 'http');
}

/// Tidies the server address typed in Settings. Throws a [FormatException]
/// with a message for the user if it can't be used.
String normalizeServerUrl(String input) {
  var url = input.trim();
  if (!url.contains('://')) url = '${allowPlainHttp ? 'http' : 'https'}://$url';
  url = url.replaceAll(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw const FormatException('Enter an address such as $exampleServerUrl');
  }
  if (!isAllowedServerUrl(url)) {
    throw const FormatException('Use an https:// address. This app only connects over a secure connection.');
  }
  return url;
}
