import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/core/model/client_notice.dart';
import 'package:pancake/l10n/app_localizations.dart';
import 'package:toastification/toastification.dart';

class PancakeNotification {
  const PancakeNotification._();

  static const Duration _defaultDuration = Duration(seconds: 5);

  static void show(BuildContext context, EventNotification event) {
    final colors = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.sizeOf(context).width > 800;
    final type = event.type;

    toastification.show(
      context: context,
      type: _mapType(type),
      style: ToastificationStyle.flat,
      primaryColor: _resolvePrimaryColor(type, colors),
      backgroundColor: colors.surfaceContainerHigh,
      foregroundColor: colors.onSurface,
      borderSide: BorderSide(color: colors.outlineVariant, width: 1.0),
      title: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          final (title, description) = _localizeNotice(l10n, event);
          return Semantics(
            liveRegion: true,
            label: l10n.notificationAnnouncement(title, description),
            child: ExcludeSemantics(child: Text(title)),
          );
        },
      ),
      description: Builder(
        builder: (context) {
          final (_, description) = _localizeNotice(
            AppLocalizations.of(context),
            event,
          );
          return Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          );
        },
      ),
      alignment: isDesktop ? Alignment.bottomCenter : Alignment.topCenter,
      autoCloseDuration: _defaultDuration,
      borderRadius: BorderRadius.circular(100.0),
      closeOnClick: false,
      callbacks: ToastificationCallbacks(
        onTap: (item) {
          toastification.dismiss(item);
          if (!context.mounted) return;
          showDialog<void>(
            context: context,
            builder: (_) => _NotificationDetailDialog(event: event),
          );
        },
      ),
    );
  }

  static Color? _resolvePrimaryColor(
    NotificationType type,
    ColorScheme colors,
  ) {
    return switch (type) {
      NotificationType.info => colors.primary,
      NotificationType.error => colors.error,
      NotificationType.success || NotificationType.warning => null,
    };
  }

  static ToastificationType _mapType(NotificationType type) {
    return switch (type) {
      NotificationType.info => ToastificationType.info,
      NotificationType.success => ToastificationType.success,
      NotificationType.warning => ToastificationType.warning,
      NotificationType.error => ToastificationType.error,
    };
  }
}

(String title, String description) _localizeNotice(
  AppLocalizations l10n,
  EventNotification event,
) {
  return switch (event.notice) {
    ClientNotice.connectionFailed => (l10n.connectionFailed, event.detail),
    ClientNotice.connectionInterrupted => (
      l10n.connectionInterrupted,
      event.detail,
    ),
    ClientNotice.invalidClientId => (
      l10n.invalidClientId,
      l10n.invalidClientIdDescription,
    ),
    ClientNotice.registrationFailed => (
      l10n.registrationFailed,
      l10n.registrationFailedDescription(event.detail),
    ),
    ClientNotice.runtimeError => (l10n.runtimeError, event.detail),
    ClientNotice.notConnected => (
      l10n.notConnected,
      l10n.notConnectedDescription,
    ),
    ClientNotice.identityUpdated => (
      l10n.identityUpdated,
      l10n.identityUpdatedDescription,
    ),
    ClientNotice.saveFailed => (l10n.saveFailed, event.detail),
  };
}

enum _CopyState { idle, copied, failed }

class _NotificationDetailDialog extends StatefulWidget {
  final EventNotification event;

  const _NotificationDetailDialog({required this.event});

  @override
  State<_NotificationDetailDialog> createState() =>
      _NotificationDetailDialogState();
}

class _NotificationDetailDialogState extends State<_NotificationDetailDialog> {
  _CopyState _copyState = _CopyState.idle;
  Timer? _resetTimer;

  Future<void> _copyAll() async {
    final (title, description) = _localizeNotice(
      AppLocalizations.of(context),
      widget.event,
    );
    _CopyState nextState;
    try {
      await Clipboard.setData(ClipboardData(text: '$title\n$description'));
      nextState = _CopyState.copied;
    } catch (_) {
      nextState = _CopyState.failed;
    }
    if (!mounted) return;
    setState(() => _copyState = nextState);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copyState = _CopyState.idle);
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, description) = _localizeNotice(l10n, widget.event);
    final colors = Theme.of(context).colorScheme;
    final toastType = PancakeNotification._mapType(widget.event.type);
    final accentColor =
        PancakeNotification._resolvePrimaryColor(widget.event.type, colors) ??
        toastType.color;
    final (copyIcon, copyLabel) = switch (_copyState) {
      _CopyState.idle => (Icons.copy_rounded, l10n.copy),
      _CopyState.copied => (Icons.check_rounded, l10n.copied),
      _CopyState.failed => (Icons.error_outline_rounded, l10n.copyFailed),
    };

    return AlertDialog(
      icon: Icon(toastType.icon, color: accentColor, size: 28),
      title: Text(title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(child: SelectableText(description)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
        FilledButton.tonal(
          onPressed: _copyAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 6,
            children: [
              Icon(copyIcon, size: 16),
              Text(
                copyLabel,
                style: const TextStyle(height: 1.0),
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
