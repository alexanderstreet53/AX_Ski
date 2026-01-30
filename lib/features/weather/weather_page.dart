import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../widgets/header_bar.dart';
import '../../utils/open_external_url.dart';

class WeatherPage extends StatelessWidget {
  const WeatherPage({super.key});

  static const _mountainForecastUrl = 'https://www.snow-forecast.com/resorts/Glencoe/6day/mid';
  static const _metOfficeUrl =
      'https://weather.metoffice.gov.uk/forecast/gfhd4hnq0#?date=2026-01-13';
  static const _snowGatesUrl = 'https://www.traffic.gov.scot/traffic-information/snowgates';

  WebViewController _buildController({
    required Uri uri,
    String? injectJsOnStart,
    String? injectJsOnFinish,
  }) {
    final controller = WebViewController();
    controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) async {
          if (injectJsOnStart == null) return;
          try {
            await controller.runJavaScript(injectJsOnStart);
          } catch (_) {
            // Ignore JS injection errors; page still renders.
          }
        },
        onPageFinished: (url) async {
          if (injectJsOnFinish == null) return;
          try {
            await controller.runJavaScript(injectJsOnFinish);
          } catch (_) {
            // Ignore JS injection errors; page still renders.
          }
        },
      ),
    );
    controller.loadRequest(uri);
    return controller;
  }

  WebViewWidget _webView(WebViewController controller) {
    // Ensure the WebView wins vertical drag gestures (especially on iOS and
    // inside TabBarView). We disable swipe-to-change-tabs below so the WebView
    // can claim gestures without breaking navigation.
    final gestureRecognizers = kIsWeb
        ? const <Factory<OneSequenceGestureRecognizer>>{}
        : <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
          };

    return WebViewWidget(
      controller: controller,
      gestureRecognizers: gestureRecognizers,
    );
  }

  Widget _linkFallback(BuildContext context) {
    Future<void> open(String url) async {
      final uri = Uri.parse(url);
      final ok = await openExternalUrl(uri);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    }

    return Scaffold(
      appBar: const HeaderBar(title: 'Weather'),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'This platform does not support in-app WebView. '
                'Open the forecasts in your browser instead.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => open(_mountainForecastUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open Snow Forecast'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => open(_metOfficeUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open Met Office'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => open(_snowGatesUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open SnowGates'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Flutter Web: webview_flutter registers via an <iframe>, but controller APIs
    // like setJavaScriptMode are not implemented on web, so use link fallback.
    if (kIsWeb) return _linkFallback(context);

    // On web, webview_flutter is implemented via an <iframe>. It only works if:
    // - the plugin is registered (WebViewPlatform.instance != null)
    // - the target site allows embedding (not blocked by X-Frame-Options / CSP)
    //
    // In widget tests, WebViewPlatform is not set; show link fallback.
    if (WebViewPlatform.instance == null) return _linkFallback(context);

    final mfController = _buildController(
      uri: Uri.parse(_mountainForecastUrl),
      // JS injection generally won't work cross-origin in web iframes, so skip it.
      injectJsOnStart: kIsWeb ? null : _blockFullscreenAndAdsJs,
      injectJsOnFinish: kIsWeb ? null : _trimAndScrubForecastContentJs,
    );
    final metController = _buildController(uri: Uri.parse(_metOfficeUrl));
    final snowController = _buildController(uri: Uri.parse(_snowGatesUrl));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: const HeaderBar(
          title: 'Weather',
          bottom: TabBar(
            tabs: [
              Tab(text: 'Snow Forecast'),
              Tab(text: 'Met Office'),
              Tab(text: 'Snow Gates'),
            ],
          ),
        ),
        body: TabBarView(
          // Let users switch tabs via tapping the TabBar (not swipe),
          // so vertical scrolling always goes to the embedded page.
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _webView(mfController),
            _webView(metController),
            _webView(snowController),
          ],
        ),
      ),
    );
  }
}

// Prevent "fullscreen takeover" overlays (best-effort).
// This runs early, before the page fully finishes loading.
const _blockFullscreenAndAdsJs = r"""
(function () {
  try {
    // Block fullscreen APIs commonly used by interstitial ads.
    var block = function () { return Promise.reject('fullscreen blocked'); };
    if (Element && Element.prototype) {
      Element.prototype.requestFullscreen = block;
      Element.prototype.webkitRequestFullscreen = block;
      Element.prototype.mozRequestFullScreen = block;
      Element.prototype.msRequestFullscreen = block;
    }
    if (document) {
      document.exitFullscreen = function () {};
      document.webkitExitFullscreen = function () {};
      document.mozCancelFullScreen = function () {};
      document.msExitFullscreen = function () {};
    }
  } catch (_) {}

  try {
    // Pre-install an "ad hiding" stylesheet; if the page later injects ad nodes,
    // they get hidden immediately.
    var css = [
      '[id*="ad"], [class*="ad"], [class*="ads"], [id*="ads"],',
      '.ads, .ad, .advert, .advertisement, .ad-container, .ad-wrapper,',
      '.modal, .overlay, .popup, .interstitial, .takeover, .lightbox,',
      'iframe[src*="doubleclick"], iframe[src*="googlesyndication"],',
      'iframe[id*="google_ads"], iframe[class*="google_ads"]',
      '{ display: none !important; visibility: hidden !important; }',
      // If anything tries to pin itself over the whole page, kill it.
      'body { overflow: auto !important; }',
    ].join(' ');
    var style = document.getElementById('__cg_adblock_style__');
    if (!style) {
      style = document.createElement('style');
      style.id = '__cg_adblock_style__';
      style.type = 'text/css';
      style.appendChild(document.createTextNode(css));
      (document.head || document.documentElement).appendChild(style);
    }
  } catch (_) {}
})();
""";

// Tries for a few seconds to find .forecast-content, then replaces the document
// with it, removing ad/overlay nodes and scripts so they can’t take over.
const _trimAndScrubForecastContentJs = r"""
(function () {
  function removeAll(root, selectors) {
    try {
      for (var i = 0; i < selectors.length; i++) {
        var sel = selectors[i];
        var nodes = root.querySelectorAll(sel);
        for (var j = 0; j < nodes.length; j++) {
          if (nodes[j] && nodes[j].remove) nodes[j].remove();
        }
      }
    } catch (_) {}
  }

  var killSelectors = [
    'script',
    'iframe',
    '[id*="ad"]',
    '[class*="ad"]',
    '[class*="ads"]',
    '[id*="ads"]',
    '.ads',
    '.advert',
    '.advertisement',
    '.ad-container',
    '.ad-wrapper',
    '.modal',
    '.overlay',
    '.popup',
    '.interstitial',
    '.takeover',
    '.lightbox',
  ];

  function attempt(triesLeft) {
    var el = document.querySelector('.forecast-content');
    if (!el) {
      if (triesLeft <= 0) return;
      setTimeout(function () { attempt(triesLeft - 1); }, 400);
      return;
    }

    // Clone to avoid removing it while iterating existing nodes.
    var clone = el.cloneNode(true);
    removeAll(clone, killSelectors);

    document.documentElement.style.background = 'white';
    document.body.innerHTML = '';
    document.body.style.margin = '0';
    document.body.style.padding = '0';
    document.body.appendChild(clone);

    // Keep scrubbing for a few seconds in case late JS manages to inject
    // overlays even after the trim.
    var start = Date.now();
    var tick = function () {
      if (Date.now() - start > 8000) return;
      try {
        removeAll(document, killSelectors);
        // Also remove any full-screen fixed overlays with huge z-index.
        var all = document.querySelectorAll('*');
        for (var i = 0; i < all.length; i++) {
          var n = all[i];
          if (!n || !n.style) continue;
          var pos = window.getComputedStyle(n).position;
          if (pos !== 'fixed') continue;
          var z = parseInt(window.getComputedStyle(n).zIndex || '0', 10);
          if (z > 999) {
            n.remove();
          }
        }
      } catch (_) {}
      setTimeout(tick, 500);
    };
    tick();
  }
  attempt(15);
})();
""";

