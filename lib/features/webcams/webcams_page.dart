import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/app_theme.dart';
import '../../widgets/header_bar.dart';
import 'webcam_embed_view_stub.dart'
    if (dart.library.html) 'webcam_embed_view_web.dart';

class WebcamsPage extends StatefulWidget {
  const WebcamsPage({super.key});
  @override
  State<WebcamsPage> createState() => _WebcamsPageState();
}

class _WebcamsPageState extends State<WebcamsPage> {
  int _cacheBust = DateTime.now().millisecondsSinceEpoch ~/ 60000;
  final Map<String, WebViewController> _controllers = {};
  int? _fullscreenIndex; // null = grid, int = fullscreen carousel

  static const _cams = <({String name, String url, String elev})>[
    (name: 'Bonascre', url: 'https://pv.viewsurf.com/1124/Ax-3-Domaines-Bonascre?i=NDk5MDp1bmRlZmluZWQ', elev: '1400m'),
    (name: 'Prat', url: 'https://pv.viewsurf.com/2078/Ax-3-Domaines-Prat?i=NzU3ODp1bmRlZmluZWQ', elev: '1600m'),
    (name: 'Saquet 2000', url: 'https://pv.viewsurf.com/1154/Ax-3-Domaines-Saquet-2000?i=NTA5MDp1bmRlZmluZWQ', elev: '2000m'),
    (name: 'Tute', url: 'https://pv.viewsurf.com/1128/Ax-3-Domaines-Tute?i=NTAwMDp1bmRlZmluZWQ', elev: '1800m'),
    (name: 'Tute 2400', url: 'https://pv.viewsurf.com/2716/Ax-3-Domaines-Tute-2400?i=OTAyMDp1bmRlZmluZWQ', elev: '2400m'),
  ];

  Future<void> _refresh() async {
    setState(() => _cacheBust = DateTime.now().millisecondsSinceEpoch ~/ 60000);
    if (!kIsWeb && WebViewPlatform.instance != null) {
      for (final cam in _cams) {
        final c = _controllerFor(cam.url);
        await c.loadRequest(Uri.parse(_cacheBustedUrl(cam.url, _cacheBust)));
      }
    }
  }

  WebViewController _controllerFor(String url) {
    return _controllers.putIfAbsent(url, () {
      return WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..loadRequest(Uri.parse(_cacheBustedUrl(url, _cacheBust)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HeaderBar(
        title: 'Webcams',
        actions: [
          HeaderActionButton(tooltip: 'Refresh', icon: Icons.refresh, onPressed: _refresh),
        ],
      ),
      body: _fullscreenIndex != null
          ? _FullscreenCarousel(
              initialIndex: _fullscreenIndex!,
              cams: _cams,
              cacheBust: _cacheBust,
              controllerFor: _controllerFor,
              onClose: () => setState(() => _fullscreenIndex = null),
            )
          : _CamGrid(
              cams: _cams,
              cacheBust: _cacheBust,
              controllerFor: _controllerFor,
              onTap: (i) => setState(() => _fullscreenIndex = i),
            ),
    );
  }
}

String _cacheBustedUrl(String url, int cacheBust) {
  final sep = url.contains('?') ? '&' : '?';
  return '$url${sep}t=$cacheBust';
}

// ───────────── Grid View ─────────────

class _CamGrid extends StatelessWidget {
  const _CamGrid({required this.cams, required this.cacheBust, required this.controllerFor, required this.onTap});
  final List<({String name, String url, String elev})> cams;
  final int cacheBust;
  final WebViewController Function(String) controllerFor;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8,
        childAspectRatio: 0.85,
      ),
      itemCount: cams.length,
      itemBuilder: (context, i) {
        final cam = cams[i];
        final isFeatured = i == cams.length - 1 && cams.length.isOdd;

        Widget card = GestureDetector(
          onTap: () => onTap(i),
          child: Container(
            decoration: BoxDecoration(
              color: SkiColors.glass,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SkiColors.glassBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    color: Colors.black,
                    child: _camWidget(cam.url),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cam.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      Text(cam.elev, style: const TextStyle(fontSize: 10, color: SkiColors.text3, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Row(children: [
                        Container(width: 5, height: 5, decoration: BoxDecoration(color: SkiColors.green, borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 4),
                        const Text('LIVE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: SkiColors.green)),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        if (isFeatured) {
          // TODO: make featured span 2 columns if desired
        }
        return card;
      },
    );
  }

  Widget _camWidget(String url) {
    if (kIsWeb) return WebcamEmbedView(url: _cacheBustedUrl(url, cacheBust));
    if (WebViewPlatform.instance == null) {
      return Center(child: Icon(Icons.videocam, color: Colors.white.withValues(alpha: 0.2), size: 32));
    }
    return WebViewWidget(
      controller: controllerFor(url),
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
    );
  }
}

// ───────────── Fullscreen Carousel ─────────────

class _FullscreenCarousel extends StatefulWidget {
  const _FullscreenCarousel({required this.initialIndex, required this.cams, required this.cacheBust, required this.controllerFor, required this.onClose});
  final int initialIndex;
  final List<({String name, String url, String elev})> cams;
  final int cacheBust;
  final WebViewController Function(String) controllerFor;
  final VoidCallback onClose;

  @override
  State<_FullscreenCarousel> createState() => _FullscreenCarouselState();
}

class _FullscreenCarouselState extends State<_FullscreenCarousel> {
  late PageController _pageController;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _pageController = PageController(initialPage: _current);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = widget.cams[_current];
    return Container(
      color: Colors.black,
      child: Stack(
        children: [
          // Swipeable pages
          PageView.builder(
            controller: _pageController,
            itemCount: widget.cams.length,
            onPageChanged: (i) => setState(() => _current = i),
            itemBuilder: (context, i) {
              final c = widget.cams[i];
              if (kIsWeb) return WebcamEmbedView(url: _cacheBustedUrl(c.url, widget.cacheBust));
              if (WebViewPlatform.instance == null) {
                return Center(child: Icon(Icons.videocam, color: Colors.white.withValues(alpha: 0.2), size: 48));
              }
              return WebViewWidget(
                controller: widget.controllerFor(c.url),
                gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                  Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                },
              );
            },
          ),

          // Top bar only: back button + title
          Positioned(
            top: 0, left: 0, right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 4, 16, 10),
              color: SkiColors.bg,
              child: Row(children: [
                IconButton(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
                const SizedBox(width: 4),
                Text(
                  '${cam.name} – ${cam.elev}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
