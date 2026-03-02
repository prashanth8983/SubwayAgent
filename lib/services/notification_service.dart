import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

const _taskName = 'commuteNotification';
const _channelId = 'mta_delays';
const _channelName = 'MTA Alerts';

final _plugin = FlutterLocalNotificationsPlugin();

Future<void> initNotifications() async {
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  await _plugin.initialize(const InitializationSettings(android: android));

  // Create high-importance channel
  const channel = AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: 'Train delay and commute alerts',
    importance: Importance.high,
  );
  await _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);
}

Future<void> showDelayNotification({
  required String route,
  required String station,
  required int delayMin,
}) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Train delay and commute alerts',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
  );
  await _plugin.show(
    route.hashCode,
    '$route Train Delay',
    '$station: approximately $delayMin min delay',
    details,
  );
}

Future<void> showArrivalNotification({
  required String route,
  required String station,
  required int minsAway,
}) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Train delay and commute alerts',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
  );
  await _plugin.show(
    42,
    '$route Train arriving in $minsAway min',
    'At $station',
    details,
  );
}

/// Schedule WorkManager task for commute notification.
/// [hour] and [minute] are the local time to notify.
Future<void> scheduleCommuteTask({
  required int hour,
  required int minute,
  required String originName,
  required String destName,
  required String taskTag,
}) async {
  final now = DateTime.now();
  var scheduled = DateTime(now.year, now.month, now.day, hour, minute);
  if (scheduled.isBefore(now)) {
    scheduled = scheduled.add(const Duration(days: 1));
  }
  final delay = scheduled.difference(now);

  await Workmanager().registerOneOffTask(
    taskTag,
    _taskName,
    initialDelay: delay,
    inputData: {
      'originName': originName,
      'destName': destName,
    },
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

Future<void> cancelAllCommuteTasks() async {
  await Workmanager().cancelAll();
}

/// Called by WorkManager in background isolate.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task == _taskName) {
      await initNotifications();
      final origin = inputData?['originName'] as String? ?? 'your station';
      final dest = inputData?['destName'] as String? ?? 'destination';
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Train delay and commute alerts',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      );
      await _plugin.show(
        99,
        'Time to commute!',
        'Check trains from $origin to $dest',
        details,
      );
    }
    return Future.value(true);
  });
}
