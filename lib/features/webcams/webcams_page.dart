import 'package:flutter/material.dart';

import '../../widgets/header_bar.dart';

class WebcamsPage extends StatefulWidget {
  const WebcamsPage({super.key});

  @override
  State<WebcamsPage> createState() => _WebcamsPageState();
}

class _WebcamsPageState extends State<WebcamsPage> {
  // Use a minute-based cache buster so images refresh without hammering.
  int _cacheBust = DateTime.now().millisecondsSinceEpoch ~/ 60000;

  static const _cams = <({String name, String url})>[
    (name: 'Summit', url: 'https://www.winterhighland.info/cams/glencoe/summit.jpeg'),
    (name: 'Sledge', url: 'https://www.winterhighland.info/cams/glencoe/sledge.jpeg'),
    (name: 'Cliffy', url: 'https://www.winterhighland.info/cams/glencoe/cliffy.jpeg'),
    (name: 'Wall', url: 'https://www.winterhighland.info/cams/glencoe/wall.jpeg'),
    (name: 'Dry Slope', url: 'https://www.winterhighland.info/cams/glencoe/dryslope.jpeg'),
    (name: 'New Chair', url: 'https://www.winterhighland.info/cams/glencoe/newchair.jpeg'),
    (name: 'Access 2200', url: 'https://www.winterhighland.info/cams/glencoe/access2200.jpeg'),
    (name: 'Pollach', url: 'https://www.winterhighland.info/cams/glencoe/pollach.jpeg'),
    (name: 'Spring', url: 'https://www.winterhighland.info/cams/glencoe/spring.jpeg'),
    (name: 'Main Basin', url: 'https://www.winterhighland.info/cams/glencoe/mainbasin.jpeg'),
    (name: 'Rannoch', url: 'https://www.winterhighland.info/cams/glencoe/rannoch.jpeg'),
  ];

  Future<void> _refresh() async {
    setState(() => _cacheBust = DateTime.now().millisecondsSinceEpoch ~/ 60000);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: HeaderBar(
        title: 'Webcams',
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final cam in _cams) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        border: Border(bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))),
                      ),
                      child: Text(cam.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(
                        '${cam.url}?t=$_cacheBust',
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          final total = progress.expectedTotalBytes;
                          final loaded = progress.cumulativeBytesLoaded;
                          final value = total == null ? null : (loaded / total).clamp(0.0, 1.0);
                          return Center(
                            child: SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(strokeWidth: 2, value: value),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stack) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Could not load webcam image.',
                                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

