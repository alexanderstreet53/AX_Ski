import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class WebcamEmbedView extends StatefulWidget {
  const WebcamEmbedView({super.key, required this.url});

  final String url;

  @override
  State<WebcamEmbedView> createState() => _WebcamEmbedViewState();
}

class _WebcamEmbedViewState extends State<WebcamEmbedView> {
  late final String _viewType;

  static final Set<String> _registeredViewTypes = <String>{};

  @override
  void initState() {
    super.initState();
    _viewType = 'webcam-iframe-${widget.url.hashCode.abs()}';
    if (_registeredViewTypes.add(_viewType)) {
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final iframe = web.HTMLIFrameElement()
          ..src = widget.url
          ..style.border = '0'
          ..style.width = '100%'
          ..style.height = '100%'
          ..allowFullscreen = true;
        return iframe;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}

