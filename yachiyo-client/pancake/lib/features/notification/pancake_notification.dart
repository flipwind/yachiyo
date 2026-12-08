import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:toastification/toastification.dart';

class PancakeNotification {
  const PancakeNotification._();

  static const Duration _defaultDuration = Duration(seconds: 5);

  static void show(
    BuildContext context, {
    required String title,
    required String description,
    NotificationType type = NotificationType.info,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.sizeOf(context).width > 800;

    toastification.show(
      context: context,
      type: _mapType(type),
      style: ToastificationStyle.flat,
      primaryColor: _resolvePrimaryColor(type, colors),
      backgroundColor: colors.surfaceContainerHigh,
      foregroundColor: colors.onSurface,
      borderSide: BorderSide(color: colors.outlineVariant, width: 1.0),
      title: Semantics(
        liveRegion: true,
        label: '$title. $description',
        child: ExcludeSemantics(child: Text(title)),
      ),
      description: Text(
        description,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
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
            builder: (_) => _NotificationDetailDialog(
              title: title,
              description: description,
              type: type,
            ),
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

enum _CopyState { idle, copied, failed }

class _NotificationDetailDialog extends StatefulWidget {
  final String title;
  final String description;
  final NotificationType type;

  const _NotificationDetailDialog({
    required this.title,
    required this.description,
    required this.type,
  });

  @override
  State<_NotificationDetailDialog> createState() =>
      _NotificationDetailDialogState();
}

class _NotificationDetailDialogState extends State<_NotificationDetailDialog> {
  _CopyState _copyState = _CopyState.idle;
  Timer? _resetTimer;

  Future<void> _copyAll() async {
    _CopyState nextState;
    try {
      await Clipboard.setData(
        ClipboardData(text: '${widget.title}\n${widget.description}'),
      );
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
    final colors = Theme.of(context).colorScheme;
    final toastType = PancakeNotification._mapType(widget.type);
    final accentColor =
        PancakeNotification._resolvePrimaryColor(widget.type, colors) ??
        toastType.color;
    final (copyIcon, copyLabel) = switch (_copyState) {
      _CopyState.idle => (Icons.copy_rounded, 'Copy'),
      _CopyState.copied => (Icons.check_rounded, 'Copied'),
      _CopyState.failed => (Icons.error_outline_rounded, 'Copy failed'),
    };

    return AlertDialog(
      icon: Icon(toastType.icon, color: accentColor, size: 28),
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: SelectableText(widget.description),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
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
