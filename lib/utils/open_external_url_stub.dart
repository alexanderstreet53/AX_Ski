import 'package:url_launcher/url_launcher.dart';

Future<bool> openExternalUrl(Uri uri, {String? webWindowName}) {
  // webWindowName is ignored on non-web platforms.
  return launchUrl(uri, mode: LaunchMode.platformDefault);
}

