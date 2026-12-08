enum ThemeModeType { dark, light, system }

enum AppLanguage { system, en, zh }

class PancakeSettings {
  final ThemeModeType themeMode;
  final AppLanguage language;
  final bool enableReconnectOnStart;
  final bool enableBackgroundKeepAlive;

  PancakeSettings({
    this.themeMode = ThemeModeType.system,
    this.language = AppLanguage.system,
    this.enableReconnectOnStart = false,
    this.enableBackgroundKeepAlive = false,
  });

  PancakeSettings copyWith({
    ThemeModeType? themeMode,
    AppLanguage? language,
    bool? enableReconnectOnStart,
    bool? enableBackgroundKeepAlive,
  }) {
    return PancakeSettings(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      enableReconnectOnStart:
          enableReconnectOnStart ?? this.enableReconnectOnStart,
      enableBackgroundKeepAlive:
          enableBackgroundKeepAlive ?? this.enableBackgroundKeepAlive,
    );
  }
}
