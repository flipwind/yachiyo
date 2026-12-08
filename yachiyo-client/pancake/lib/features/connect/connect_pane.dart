import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/application/settings/settings.dart';
import 'package:pancake/application/settings/settings_controller.dart';
import 'package:pancake/core/network/connection.dart';
import 'package:pancake/features/keep_alive/android_keep_alive_service.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class ConnectPane extends StatefulWidget {
  const ConnectPane({super.key});

  @override
  State<ConnectPane> createState() => _ConnectPaneState();
}

class _ConnectPaneState extends State<ConnectPane> {
  final _addressController = TextEditingController();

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
    if (_connectInProgress || provider.status == ConnectionStatus.connecting)
      return;

    setState(() => _connectInProgress = true);

    try {
      await provider.changeServerAddr(_addressController.text);
      await provider.connect();
    } catch (e) {
      provider.pushNotification(
        title: "Connection Failed",
        description: "$e",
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
    final texts = theme.textTheme;
    final colors = theme.colorScheme;
    final provider = context.watch<PancakeProvider>();
    final data = provider.data;
    final registered = data.registered;
    final isConnecting =
        _connectInProgress || data.phase == RuntimePhase.connecting;
    final canDisconnect =
        registered || provider.status == ConnectionStatus.connected;
    final waitingForConnection = isConnecting && !canDisconnect;
    _updateSpinner(waitingForConnection);
    final settingsController = context.watch<SettingsController>();
    final settings = settingsController.settings;
    final runtimeName = data.runtimeName.isEmpty ? "Runtime" : data.runtimeName;
    final version = data.runtimeVersion;
    final connectedLabel = version.isEmpty
        ? "Connected to $runtimeName"
        : "Connected to $runtimeName @$version";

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
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    hintText: "Runtime Address",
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
                                                  ? "Break"
                                                  : "Connect",
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (registered) ...[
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
                                  child: Icon(
                                    Icons.check,
                                    size: 18,
                                    color: colors.primary,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    connectedLabel,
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
                        Text("Settings", style: texts.titleMedium),
                        Text(
                          "About application performance",
                          style: texts.bodyMedium,
                        ),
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
                        title: const Text("Auto reconnect"),
                        subtitle: const Text("Reconnect once when App starts."),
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
                              title: const Text("Background keep-alive"),
                              subtitle: const Text(
                                "Keep the runtime connected in the background. Uses more battery.",
                              ),
                              value: settings.enableBackgroundKeepAlive,
                              onChanged: settingsController
                                  .setEnableBackgroundKeepAlive,
                            ),
                            if (settings.enableBackgroundKeepAlive)
                              const ListTile(
                                contentPadding: EdgeInsets.only(
                                  left: 16,
                                  right: 16,
                                  top: 8,
                                  bottom: 8,
                                ),
                                leading: Icon(Icons.battery_saver_outlined),
                                title: Text("Battery optimization settings"),
                                subtitle: Text(
                                  "Long screen-off connections require a battery optimization exemption.",
                                ),
                                onTap:
                                    AndroidKeepAliveService.openBatterySettings,
                              ),
                          ],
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
                        contentPadding: const EdgeInsets.only(
                          left: 16,
                          right: 8,
                          top: 4,
                          bottom: 4,
                        ),
                        leading: const Icon(Icons.palette_outlined),
                        title: const Text("Theme"),
                        trailing: _ThemeMenuButton(
                          value: settings.themeMode,
                          onChanged: settingsController.setThemeMode,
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
  String? _clientIdError;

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
      setState(() => _clientIdError = "Client ID should be a UUID.");
      return;
    }
    final provider = context.read<PancakeProvider>();
    try {
      await provider.changeClientName(_nameController.text);
      await provider.changeClientID(clientId);
      if (!mounted) return;
      provider.pushNotification(
        title: "Identity Updated",
        description: "Your client name and ID have been saved.",
        type: NotificationType.success,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      provider.pushNotification(
        title: "Save Failed",
        description: "$e",
        type: NotificationType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
              Text("Client Identity", style: texts.titleMedium),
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
              labelText: "Client Name",
            ),
          ),
          TextField(
            enabled: !registered,
            controller: _idController,
            decoration: InputDecoration(
              errorText: _clientIdError,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              labelText: "Client ID/UUID",
            ),
          ),
          Text(
            "The same Client ID refers to the same buddy for the runtime.",
            style: texts.bodySmall,
          ),
          if (registered)
            Text("*Disconnect to change.", style: texts.labelSmall),
          Row(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: registered ? null : _saveIdentity,
                child: const Text("Save"),
              ),
              TextButton(
                onPressed: registered
                    ? null
                    : () {
                        _idController.text = const Uuid().v4();
                        if (_clientIdError != null) {
                          setState(() => _clientIdError = null);
                        }
                      },
                child: const Text("Random ID"),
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

class _ThemeMenuButton extends StatefulWidget {
  final ThemeModeType value;
  final ValueChanged<ThemeModeType> onChanged;

  const _ThemeMenuButton({required this.value, required this.onChanged});

  @override
  State<_ThemeMenuButton> createState() => _ThemeMenuButtonState();
}

class _ThemeMenuButtonState extends State<_ThemeMenuButton> {
  static const _menuWidth = 180.0;
  static const _themeLabels = {
    ThemeModeType.system: "System",
    ThemeModeType.light: "Light",
    ThemeModeType.dark: "Dark",
  };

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
          _themeLabels[widget.value]!,
          style: texts.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        MenuAnchor(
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
            for (final theme in _themeLabels.entries)
              MenuItemButton(
                onPressed: () => widget.onChanged(theme.key),
                style: MenuItemButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 20,
                  ),
                ),
                trailingIcon: widget.value == theme.key
                    ? const Icon(Icons.check, size: 20)
                    : const SizedBox(width: 20),
                child: Text(theme.value, style: texts.bodyLarge),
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
