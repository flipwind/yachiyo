import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/application/settings/settings_controller.dart';
import 'package:pancake/core/network/connection.dart';

class AndroidKeepAliveService with WidgetsBindingObserver {
  AndroidKeepAliveService.attach(this._provider, this._settings) {
    if (!isSupported) return;
    _provider.addListener(_sync);
    _settings.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  static const _channel = MethodChannel('ink.zako.pancake/keep_alive');
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  final PancakeProvider _provider;
  final SettingsController _settings;
  bool _requested = false;

  void _sync() {
    final requested =
        _settings.settings.enableBackgroundKeepAlive &&
        _provider.status == ConnectionStatus.connected &&
        _provider.data.registered;
    if (_requested == requested) return;
    _requested = requested;
    if (requested) {
      _startIfVisible();
    } else {
      unawaited(_invoke('stop'));
    }
  }

  void _startIfVisible() {
    if (!_requested) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive) {
      unawaited(_invoke('start'));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Retry when visible if Android deferred or rejected the service start.
    if (state == AppLifecycleState.resumed) _startIfVisible();
  }

  static Future<void> openBatterySettings() => _invoke('openBatterySettings');

  static Future<void> _invoke(String method) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException catch (error) {
      debugPrint('Android keep-alive $method failed: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Android keep-alive channel unavailable: $error');
    }
  }
}
