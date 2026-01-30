import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../widgets/header_bar.dart';
import '../../utils/open_external_url.dart';

class BuyTicketsPage extends StatelessWidget {
  const BuyTicketsPage({super.key});

  static const _ticketsUrl = 'https://glencoe.axess.shop/en/Products/Tickets/';

  Widget _linkFallback(BuildContext context) {
    Future<void> open() async {
      final uri = Uri.parse(_ticketsUrl);
      final ok = await openExternalUrl(uri);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open tickets site.')),
        );
      }
    }

    return Scaffold(
      appBar: const HeaderBar(title: 'Buy tickets'),
      body: Center(
        child: FilledButton.icon(
          onPressed: open,
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open tickets in browser'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Flutter Web: webview_flutter controller APIs are not implemented on web.
    if (kIsWeb) return _linkFallback(context);

    // In widget tests, WebViewPlatform is not set; render a placeholder.
    if (WebViewPlatform.instance == null) return _linkFallback(context);

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(_ticketsUrl));

    return Scaffold(
      appBar: const HeaderBar(title: 'Buy tickets'),
      body: WebViewWidget(
        controller: controller,
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
        },
      ),
    );
  }
}

