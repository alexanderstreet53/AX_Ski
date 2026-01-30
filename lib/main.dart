import 'package:flutter/material.dart';

import 'app/glencoe_app.dart';
import 'background/background_tasks.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  await BackgroundTasks.init();
  runApp(const GlencoeApp());
}
