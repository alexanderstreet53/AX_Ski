import 'package:web/web.dart' as web;

Future<bool> openExternalUrl(Uri uri, {String? webWindowName}) async {
  web.window.open(uri.toString(), webWindowName ?? '_blank');
  return true;
}

