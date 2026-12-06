import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class SystemNotificationService with WidgetsBindingObserver {
  SystemNotificationService._();

  static final instance = SystemNotificationService._();

  final _notifications = FlutterLocalNotificationsPlugin();
  AppLifecycleState? _lifecycleState;
  NotificationDetails? _messageDetails;
  int _nextNotificationId = 0;

  Future<void> initialize() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isWindows)) return;

    final binding = WidgetsBinding.instance;
    _lifecycleState = binding.lifecycleState;
    binding.addObserver(this);

    try {
      // Use the activation GUID as the AUMID to work around missing toast icons.
      // https://github.com/MaikuB/flutter_local_notifications/issues/2738
      const windowsActivatorGuid = 'ba20f217-6fbd-4abe-b581-9c79cbf61fa6';
      final windowsIconPath = Platform.isWindows
          ? Uri.file(Platform.resolvedExecutable)
                .resolve('data/flutter_assets/assets/pancake_icon.png')
                .toFilePath()
          : null;
      final initialized = await _notifications.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          windows: WindowsInitializationSettings(
            appName: 'Pancake',
            appUserModelId: windowsActivatorGuid,
            guid: windowsActivatorGuid,
            iconPath: windowsIconPath,
          ),
        ),
      );
      if (initialized != true) return;

      final avatar = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'ink.zako.pancake.notification_avatar.png',
      );
      final image = await rootBundle.load('assets/yachiyo_circle_icon.png');
      await avatar.writeAsBytes(
        image.buffer.asUint8List(image.offsetInBytes, image.lengthInBytes),
      );

      _messageDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          'pancake_messages',
          'Pancake Messages',
          importance: Importance.high,
          priority: Priority.high,
          largeIcon: FilePathAndroidBitmap(avatar.path),
        ),
        windows: WindowsNotificationDetails(
          images: [
            WindowsImage(
              avatar.uri,
              altText: 'Yachiyo',
              placement: WindowsImagePlacement.appLogoOverride,
              crop: WindowsImageCrop.circle,
            ),
          ],
        ),
      );

      if (Platform.isAndroid) {
        await _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }
    } catch (_) {
      // System notifications are optional at startup.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
  }

  Future<void> showMessageNotification({
    required String title,
    required String body,
  }) async {
    final details = _messageDetails;
    final canNotify = switch (_lifecycleState) {
      AppLifecycleState.inactive ||
      AppLifecycleState.hidden ||
      AppLifecycleState.paused => true,
      _ => false,
    };
    if (details == null || !canNotify) return;

    try {
      await _notifications.show(
        id: _nextNotificationId++,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {
      // A failed notification should not interrupt message delivery.
    }
  }
}
