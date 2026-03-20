import 'package:flutter/material.dart';

class WebcamEmbedView extends StatelessWidget {
  const WebcamEmbedView({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black12,
      child: Center(
        child: Text('Webcam embedding is only available on web.'),
      ),
    );
  }
}

