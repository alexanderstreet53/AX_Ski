import 'package:flutter/services.dart' show rootBundle;

import '../models/run_overlays.dart';

class RunOverlayRepository {
  RunOverlayRepository._();
  static final RunOverlayRepository instance = RunOverlayRepository._();

  RunOverlaySet? _cached;

  Future<RunOverlaySet> load() async {
    if (_cached != null) return _cached!;
    final raw = await rootBundle.loadString('assets/overlays/runs.json');
    _cached = RunOverlaySet.fromRaw(raw);
    return _cached!;
  }
}

