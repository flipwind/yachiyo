import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/application/settings/settings.dart';
import 'package:pancake/application/settings/settings_controller.dart';
import 'package:pancake/core/model/client_notice.dart';
import 'package:pancake/core/network/connection.dart';
import 'package:pancake/features/connect/reconnecting_icon.dart';
import 'package:pancake/features/keep_alive/android_keep_alive_service.dart';
import 'package:pancake/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class ConnectPane extends StatefulWidget {
  const ConnectPane({super.key});

  @override
  State<ConnectPane> createState() => _ConnectPaneState();
}

class _ConnectPaneState extends State<ConnectPane> {
  static const _settingsMenuPadding = EdgeInsets.only(
    left: 16,
    right: 8,
    top: 4,
    bottom: 4,
  );

  final _addressController = TextEditingController();
  final _languageMenuController = MenuController();

  bool _connectInProgress = false;
  bool _showSpinner = false;
  Timer? _spinnerTimer;

  void _updateSpinner(bool waitingForConnection) {
    if (waitingForConnection) {
      _spinnerTimer ??= Timer(const Duration(milliseconds: 250), () {
        setState(() => _showSpinner = true);
      });
    } else {
      _spinnerTimer?.cancel();
      _spinnerTimer = null;
      _showSpinner = false;
    }
  }

  Future<void> _connect() async {
    final provider = context.read<PancakeProvider>();
    if (_connectInProgress || provider.data.phase != RuntimePhase.offline) {
      return;
    }

    setState(() => _connectInProgress = true);

    try {
      await provider.changeServerAddr(_addressController.text);
      await provider.connect(autoReconnect: true);
    } catch (e) {
      provider.pushNotification(
        notice: ClientNotice.connectionFailed,
        detail: e.toString(),
        type: NotificationType.error,
      );
    } finally {
      if (mounted) setState(() => _connectInProgress = false);
    }
  }

  void _showIdentityBottomSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const _IdentityBottomSheet(),
    );
  }

  @override
  void initState() {
    super.initState();
    _addressController.text = context.read<PancakeProvider>().data.serverAddr;
  }

  @override
  void dispose() {
    _spinnerTimer?.cancel();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final texts = theme.textTheme;
    final colors = theme.colorScheme;
    final provider = context.watch<PancakeProvider>();
    final data = provider.data;
    final registered = data.registered;
    final isReconnecting = data.phase == RuntimePhase.reconnecting;
    final isConnecting =
        _connectInProgress || data.phase == RuntimePhase.connecting;
    final canDisconnect =
        isReconnecting || provider.status == ConnectionStatus.connected;
    final waitingForConnection = isConnecting && !canDisconnect;
    _updateSpinner(waitingForConnection);
    final settingsController = context.watch<SettingsController>();
    final settings = settingsController.settings;
    final runtimeName = data.runtimeName.isEmpty
        ? l10n.runtimeName
        : data.runtimeName;
    final version = data.runtimeVersion;
    final connectedLabel = version.isEmpty
        ? l10n.connectedTo(runtimeName)
        : l10n.connectedToWithVersion(runtimeName, version);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ClientIdentityHeader(onEditIdentity: _showIdentityBottomSheet),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              spacing: 16,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(24),
                  clipBehavior: Clip.antiAlias,
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    alignment: Alignment.topCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                          child: Row(
                            spacing: 12,
                            children: [
                              Icon(Icons.link, color: colors.onSurfaceVariant),
                              Expanded(
                                child: TextField(
                                  enabled: !canDisconnect && !isConnecting,
                                  controller: _addressController,
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    hintText: l10n.runtimeAddress,
                                  ),
                                  onSubmitted: (_) => _connect(),
                                ),
                              ),
                              FilledButton(
                                onPressed: waitingForConnection
                                    ? null
                                    : (canDisconnect
                                          ? provider.disconnect
                                          : _connect),
                                style: FilledButton.styleFrom(
                                  backgroundColor: canDisconnect
                                      ? colors.surfaceContainerHighest
                                      : colors.secondaryContainer,
                                  foregroundColor: canDisconnect
                                      ? colors.onSurfaceVariant
                                      : colors.onSecondaryContainer,
                                  elevation: 0,
                                  splashFactory: NoSplash.splashFactory,
                                  fixedSize: const Size(112, 40),
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: _showSpinner
                                      ? const SizedBox(
                                          key: ValueKey("loading"),
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Row(
                                          key: ValueKey(canDisconnect),
                                          mainAxisSize: MainAxisSize.min,
                                          spacing: 6,
                                          children: [
                                            Icon(
                                              canDisconnect
                                                  ? Icons.link_off
                                                  : Icons.north_east,
                                              size: 18,
                                            ),
                                            Text(
                                              canDisconnect
                                                  ? l10n.disconnect
                                                  : l10n.navConnect,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (registered || isReconnecting) ...[
                          Divider(
                            height: 1,
                            thickness: 0.5,
                            color: colors.outlineVariant.withValues(alpha: 0.5),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                            child: Row(
                              spacing: 12,
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: isReconnecting
                                      ? const ReconnectingIcon()
                                      : Icon(
                                          Icons.check,
                                          size: 18,
                                          color: colors.primary,
                                        ),
                                ),
                                Expanded(
                                  child: Text(
                                    isReconnecting
                                        ? l10n.reconnecting
                                        : connectedLabel,
                                    style: texts.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Divider(),
                Row(
                  spacing: 12,
                  children: [
                    Icon(Icons.settings, size: 24),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.settings, style: texts.titleMedium),
                        Text(l10n.settingsDescription, style: texts.bodyMedium),
                      ],
                    ),
                  ],
                ),
                Column(
                  spacing: 3,
                  children: [
                    Material(
                      color: colors.surfaceContainer,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                        bottom: Radius.circular(4),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        secondary: const Icon(Icons.refresh),
                        title: Text(l10n.autoReconnect),
                        subtitle: Text(l10n.autoReconnectDescription),
                        value: settings.enableReconnectOnStart,
                        onChanged: settingsController.setEnableReconnectOnStart,
                      ),
                    ),
                    if (AndroidKeepAliveService.isSupported)
                      Material(
                        color: colors.surfaceContainer,
                        borderRadius: BorderRadius.circular(4),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              secondary: const Icon(Icons.link),
                              title: Text(l10n.backgroundKeepAlive),
                              subtitle: Text(
                                l10n.backgroundKeepAliveDescription,
                              ),
                              value: settings.enableBackgroundKeepAlive,
                              onChanged: settingsController
                                  .setEnableBackgroundKeepAlive,
                            ),
                            if (settings.enableBackgroundKeepAlive)
                              ListTile(
                                contentPadding: const EdgeInsets.only(
                                  left: 16,
                                  right: 16,
                                  top: 8,
                                  bottom: 8,
                                ),
                                leading: const Icon(
                                  Icons.battery_saver_outlined,
                                ),
                                title: Text(l10n.batteryOptimizationSettings),
                                subtitle: Text(
                                  l10n.batteryOptimizationDescription,
                                ),
                                onTap:
                                    AndroidKeepAliveService.openBatterySettings,
                              ),
                          ],
                        ),
                      ),
                    Material(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(4),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: _settingsMenuPadding,
                        leading: const Icon(Icons.palette_outlined),
                        title: Text(l10n.theme),
                        trailing: _SettingsMenuButton(
                          labels: {
                            ThemeModeType.system: l10n.themeSystem,
                            ThemeModeType.light: l10n.themeLight,
                            ThemeModeType.dark: l10n.themeDark,
                          },
                          value: settings.themeMode,
                          onChanged: settingsController.setThemeMode,
                        ),
                      ),
                    ),
                    Material(
                      color: colors.surfaceContainer,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                        bottom: Radius.circular(24),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: _settingsMenuPadding,
                        onTap: () => _languageMenuController.isOpen
                            ? _languageMenuController.close()
                            : _languageMenuController.open(),
                        leading: const Icon(Icons.language),
                        title: Text(l10n.language),
                        trailing: _SettingsMenuButton(
                          controller: _languageMenuController,
                          labels: {
                            AppLanguage.system: l10n.followSystemLanguage,
                            AppLanguage.en: l10n.languageEnglish,
                            AppLanguage.zh: l10n.languageChinese,
                          },
                          value: settings.language,
                          onChanged: (language) async {
                            try {
                              await settingsController.setLanguage(language);
                            } catch (e) {
                              provider.pushNotification(
                                notice: ClientNotice.saveFailed,
                                detail: e.toString(),
                                type: NotificationType.error,
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityBottomSheet extends StatefulWidget {
  const _IdentityBottomSheet();

  @override
  State<_IdentityBottomSheet> createState() => _IdentityBottomSheetState();
}

class _IdentityBottomSheetState extends State<_IdentityBottomSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _idController;
  bool _invalidClientId = false;

  @override
  void initState() {
    super.initState();
    final identity = context.read<PancakeProvider>().identity;
    _nameController = TextEditingController(text: identity.clientName);
    _idController = TextEditingController(text: identity.clientID);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    super.dispose();
  }

  static final _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  Future<void> _saveIdentity() async {
    final clientId = _idController.text;
    if (!_uuidRegex.hasMatch(clientId)) {
      setState(() => _invalidClientId = true);
      return;
    }
    final provider = context.read<PancakeProvider>();
    try {
      await provider.changeClientName(_nameController.text);
      await provider.changeClientID(clientId);
      if (!mounted) return;
      provider.pushNotification(
        notice: ClientNotice.identityUpdated,
        type: NotificationType.success,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      provider.pushNotification(
        notice: ClientNotice.saveFailed,
        detail: e.toString(),
        type: NotificationType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;
    final registered = context.select(
      (PancakeProvider provider) => provider.data.registered,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              const Icon(Icons.fingerprint),
              Text(l10n.clientIdentity, style: texts.titleMedium),
            ],
          ),
          const SizedBox(height: 4),
          TextField(
            enabled: !registered,
            controller: _nameController,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              labelText: l10n.clientName,
            ),
          ),
          TextField(
            enabled: !registered,
            controller: _idController,
            decoration: InputDecoration(
              errorText: _invalidClientId
                  ? l10n.invalidClientIdDescription
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              labelText: l10n.clientId,
            ),
          ),
          Text(l10n.clientIdentityDescription, style: texts.bodySmall),
          if (registered) Text(l10n.disconnectToEdit, style: texts.labelSmall),
          Row(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: registered ? null : _saveIdentity,
                child: Text(l10n.save),
              ),
              TextButton(
                onPressed: registered
                    ? null
                    : () {
                        _idController.text = const Uuid().v4();
                        if (_invalidClientId) {
                          setState(() => _invalidClientId = false);
                        }
                      },
                child: Text(l10n.randomId),
              ),
              IconButton(
                onPressed: registered
                    ? null
                    : () async {
                        await Clipboard.setData(
                          ClipboardData(text: _idController.text),
                        );
                      },
                icon: const Icon(Icons.copy),
                iconSize: 16,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientIdentityHeader extends StatelessWidget {
  static const double _bannerHeight = 96;
  static const double _avatarRadius = 38;

  final VoidCallback onEditIdentity;

  const _ClientIdentityHeader({required this.onEditIdentity});

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.sizeOf(context).width > 800;
    final ringColor = isDesktop ? colors.surfaceContainerLow : colors.surface;
    final identity = context.watch<PancakeProvider>().identity;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: _bannerHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primaryContainer, colors.secondaryContainer],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, _avatarRadius + 10, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          identity.clientName,
                          style: texts.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          identity.clientID,
                          style: texts.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onEditIdentity,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: _bannerHeight - _avatarRadius,
          left: 20,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor, width: 4),
              color: colors.surfaceContainerHigh,
            ),
            child: ClipOval(
              child: Image.asset(
                "assets/pancake_icon.png",
                width: _avatarRadius * 2,
                height: _avatarRadius * 2,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsMenuButton<T> extends StatefulWidget {
  final MenuController? controller;
  final Map<T, String> labels;
  final T value;
  final ValueChanged<T> onChanged;

  const _SettingsMenuButton({
    this.controller,
    required this.labels,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_SettingsMenuButton<T>> createState() => _SettingsMenuButtonState<T>();
}

class _SettingsMenuButtonState<T> extends State<_SettingsMenuButton<T>> {
  static const _menuWidth = 180.0;

  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final texts = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          widget.labels[widget.value]!,
          style: texts.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        MenuAnchor(
          controller: widget.controller,
          alignmentOffset: const Offset(36 - _menuWidth, 6),
          onOpen: () => setState(() => _isOpen = true),
          onClose: () => setState(() => _isOpen = false),
          style: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(
              colors.surfaceContainerHigh,
            ),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: const WidgetStatePropertyAll(Size(_menuWidth, 0)),
            maximumSize: const WidgetStatePropertyAll(
              Size(_menuWidth, double.infinity),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: colors.outlineVariant),
              ),
            ),
          ),
          menuChildren: [
            for (final option in widget.labels.entries)
              MenuItemButton(
                onPressed: () => widget.onChanged(option.key),
                style: MenuItemButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 20,
                  ),
                ),
                trailingIcon: widget.value == option.key
                    ? const Icon(Icons.check, size: 20)
                    : const SizedBox(width: 20),
                child: Text(option.value, style: texts.bodyLarge),
              ),
          ],
          builder: (context, controller, child) {
            return IconButton(
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
              icon: AnimatedRotation(
                turns: _isOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(Icons.keyboard_arrow_down),
              ),
            );
          },
        ),
      ],
    );
  }
}
