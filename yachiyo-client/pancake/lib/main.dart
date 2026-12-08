import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/app/app.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/application/settings/settings_controller.dart';
import 'package:pancake/features/keep_alive/android_keep_alive_service.dart';
import 'package:pancake/features/notification/system_notification_service.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemNotificationService.instance.initialize());

  final provider = await PancakeProvider.create();
  final settings = await SettingsController.create();
  await settings.load();

  debugPaintSizeEnabled = false;

  if (AndroidKeepAliveService.isSupported) {
    AndroidKeepAliveService.attach(provider, settings);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: provider),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: PancakeApp(),
    ),
  );
}
