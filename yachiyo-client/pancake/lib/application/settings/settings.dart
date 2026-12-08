enum ThemeModeType { dark, light, system }

class PancakeSettings {
  final ThemeModeType themeMode;
  final bool enableReconnectOnStart;
  final bool enableBackgroundKeepAlive;

  PancakeSettings({
    this.themeMode = ThemeModeType.system,
    this.enableReconnectOnStart = false,
    this.enableBackgroundKeepAlive = false,
  });

  PancakeSettings copyWith({
    ThemeModeType? themeMode,
    bool? enableReconnectOnStart,
    bool? enableBackgroundKeepAlive,
  }) {
    return PancakeSettings(
      themeMode: themeMode ?? this.themeMode,
      enableReconnectOnStart:
          enableReconnectOnStart ?? this.enableReconnectOnStart,
      enableBackgroundKeepAlive:
          enableBackgroundKeepAlive ?? this.enableBackgroundKeepAlive,
    );
  }
}
