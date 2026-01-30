import 'dart:io';

import 'package:background_fetch/background_fetch.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart' as wm;

import '../services/notification_service.dart';
import 'background_checker.dart';

class BackgroundTasks {
  static const _androidTaskName = 'glencoe_periodic_check';

  static Future<void> init() async {
    await NotificationService.instance.init();

    if (kIsWeb) return;

    if (Platform.isAndroid) {
      await wm.Workmanager().initialize(callbackDispatcher, isInDebugMode: kDebugMode);
      // Minimum period on Android is 15 minutes.
      await wm.Workmanager().registerPeriodicTask(
        _androidTaskName,
        _androidTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: wm.ExistingWorkPolicy.keep,
        constraints: wm.Constraints(networkType: wm.NetworkType.connected),
      );
    } else if (Platform.isIOS) {
      BackgroundFetch.registerHeadlessTask(backgroundFetchHeadlessTask);
      await BackgroundFetch.configure(
        BackgroundFetchConfig(
          minimumFetchInterval: 15,
          stopOnTerminate: false,
          enableHeadless: true,
          requiredNetworkType: NetworkType.ANY,
        ),
        (taskId) async {
          await BackgroundChecker().runOnce();
          BackgroundFetch.finish(taskId);
        },
        (taskId) async {
          BackgroundFetch.finish(taskId);
        },
      );
      await BackgroundFetch.start();
    }
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  wm.Workmanager().executeTask((task, inputData) async {
    // Workmanager runs in a background isolate.
    // ignore: avoid_print
    // print('Background task: $task');
    await NotificationService.instance.init();
    await BackgroundChecker().runOnce();
    return Future.value(true);
  });
}

@pragma('vm:entry-point')
void backgroundFetchHeadlessTask(HeadlessTask task) async {
  final taskId = task.taskId;
  final timeout = task.timeout;

  if (timeout) {
    BackgroundFetch.finish(taskId);
    return;
  }

  await NotificationService.instance.init();
  await BackgroundChecker().runOnce();
  BackgroundFetch.finish(taskId);
}

