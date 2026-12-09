import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/core/model/message.dart';
import 'package:pancake/features/connect/reconnecting_icon.dart';
import 'package:pancake/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

class ChatPane extends StatefulWidget {
  const ChatPane({
    super.key,
    required this.switchObservePage,
    this.isVisible = true,
  });
  final VoidCallback switchObservePage;
  final bool isVisible;

  @override
  State<StatefulWidget> createState() => _ChatPaneState();
}

class _ChatPaneState extends State<ChatPane> {
  static const double _bottomThreshold = 250.0;

  late final ProviderData _data;
  late final TextEditingController textEditingController;
  final ScrollController listViewController = ScrollController();
  final FocusNode focusNode = FocusNode();

  int previousMessageCount = 0;
  bool registered = false;
  bool _isPositioning = false;
  bool _isNearBottom = true;
  bool _isAutoScrolling = false;
  int _scrollRequestId = 0;
  int _unreadCount = 0;

  bool get canSend => textEditingController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();

    _data = context.read<PancakeProvider>().data;
    textEditingController = TextEditingController(text: _data.draftText);

    textEditingController.addListener(syncText);
    listViewController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ChatPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible && !widget.isVisible) {
      focusNode.unfocus();
    }
  }

  @override
  void dispose() {
    textEditingController.removeListener(syncText);
    listViewController.removeListener(_onScroll);
    textEditingController.dispose();
    listViewController.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void syncText() {
    final text = textEditingController.text;
    if (text == _data.draftText) return;

    _data.changeDraftText(text);
    setState(() {});
  }

  void onTextChanged(String value) {
    final provider = context.read<PancakeProvider>();
    setState(() {
      provider.data.changeDraftText(value);
    });
  }

  void sendMessage() {
    if (!canSend) return;
    final provider = context.read<PancakeProvider>();
    final message = textEditingController.text;

    bool sended = provider.sendMessage(message);

    if (sended) {
      textEditingController.clear();
    }
  }

  void refreshMessageFromRuntime() {
    final provider = context.read<PancakeProvider>();
    provider.reloadMessagesFromRuntime();
  }

  void _onScroll() {
    if (!listViewController.hasClients || _isPositioning || _isAutoScrolling) {
      return;
    }
    final position = listViewController.position;
    final nearBottom =
        (position.maxScrollExtent - position.pixels) <= _bottomThreshold;
    if (nearBottom != _isNearBottom || (nearBottom && _unreadCount > 0)) {
      setState(() {
        _isNearBottom = nearBottom;
        if (nearBottom) _unreadCount = 0;
      });
    }
  }

  void _scrollToBottom() {
    final requestId = ++_scrollRequestId;
    _isAutoScrolling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || requestId != _scrollRequestId) return;
      if (!widget.isVisible || !listViewController.hasClients) {
        _isAutoScrolling = false;
        return;
      }
      if (!_isNearBottom || _unreadCount > 0) {
        setState(() {
          _isNearBottom = true;
          _unreadCount = 0;
        });
      }
      final target = listViewController.position.maxScrollExtent;
      listViewController
          .animateTo(
            target,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          )
          .whenComplete(() {
            if (!mounted || requestId != _scrollRequestId) return;
            _isAutoScrolling = false;
            if (!widget.isVisible || !listViewController.hasClients) return;
            final position = listViewController.position;
            if ((position.pixels - target).abs() < 1.0 &&
                position.maxScrollExtent - position.pixels >= 1.0) {
              _jumpToBottom(remainingAttempts: 3);
              return;
            }
            _onScroll();
          });
    });
  }

  void _jumpToBottom({int remainingAttempts = 5}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!widget.isVisible || !listViewController.hasClients) {
        if (_isPositioning) {
          setState(() => _isPositioning = false);
        }
        return;
      }
      final position = listViewController.position;
      final target = position.maxScrollExtent;
      if (remainingAttempts <= 0 || (target - position.pixels).abs() < 1.0) {
        if (_isPositioning || !_isNearBottom || _unreadCount > 0) {
          setState(() {
            _isPositioning = false;
            _isNearBottom = true;
            _unreadCount = 0;
          });
        }
        return;
      }
      listViewController.jumpTo(target);
      _jumpToBottom(remainingAttempts: remainingAttempts - 1);
    });
  }

  void _handleMessageCountChange(List<Message> messages) {
    final messageCount = messages.length;
    if (messageCount == 0) {
      previousMessageCount = 0;
      _isNearBottom = true;
      _unreadCount = 0;
      return;
    }

    if (!widget.isVisible) return;

    if (messageCount > previousMessageCount) {
      if (previousMessageCount == 0) {
        _isPositioning = true;
        _isNearBottom = true;
        _unreadCount = 0;
        _jumpToBottom();
      } else if (_isNearBottom || messages.last is UserMessage) {
        _unreadCount = 0;
        _scrollToBottom();
      } else {
        _unreadCount += messageCount - previousMessageCount;
      }
    }

    previousMessageCount = messageCount;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;

    final data = context.watch<PancakeProvider>().data;
    final messages = data.messages;
    registered = data.registered;
    _handleMessageCountChange(messages);

    final Widget? placeholder;
    if (messages.isNotEmpty || (registered && !data.messagesLoaded)) {
      placeholder = null;
    } else if (data.phase == RuntimePhase.connecting ||
        data.phase == RuntimePhase.reconnecting) {
      placeholder = const _ConnectingPlaceholder(
        key: ValueKey('connecting-placeholder'),
      );
    } else {
      placeholder = const _EmptyMessagePlaceholder(
        key: ValueKey('empty-chat-placeholder'),
      );
    }
    final showScrollToBottom = !_isPositioning && !_isNearBottom;

    return Column(
      children: [
        Padding(
          padding: EdgeInsetsGeometry.fromLTRB(24, 8, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Row(
                spacing: 16.0,
                children: [
                  Image.asset(
                    "assets/yachiyo_circle_icon.png",
                    height: 40,
                    width: 40,
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Yachiyo",
                        style: texts.titleLarge!.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "iriririrooooooooha",
                        style: texts.titleSmall!.copyWith(
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: registered ? widget.switchObservePage : null,
                    icon: Icon(Icons.multiline_chart),
                  ),
                  IconButton(
                    onPressed: registered
                        ? () => refreshMessageFromRuntime()
                        : null,
                    icon: Icon(Icons.history),
                  ),
                ],
              ),
            ],
          ),
        ),
        Divider(thickness: 0.3),
        Expanded(
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    if (messages.isNotEmpty) ...[
                      AnimatedOpacity(
                        opacity: _isPositioning ? 0 : 1,
                        duration: _isPositioning
                            ? Duration.zero
                            : const Duration(milliseconds: 120),
                        curve: Curves.easeOut,
                        child: ListView.builder(
                          controller: listViewController,
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          itemBuilder: (context, index) {
                            final message = messages[index];
                            return _MessageContainerWidget(message: message);
                          },
                          itemCount: messages.length,
                        ),
                      ),
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: IgnorePointer(
                          ignoring: !showScrollToBottom,
                          child: AnimatedScale(
                            scale: showScrollToBottom ? 1 : 0.8,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            child: AnimatedOpacity(
                              opacity: showScrollToBottom ? 1 : 0,
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeOut,
                              child: Badge.count(
                                count: _unreadCount,
                                maxCount: 99,
                                isLabelVisible: _unreadCount > 0,
                                child: FloatingActionButton.small(
                                  heroTag: null,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  onPressed: _scrollToBottom,
                                  child: const Icon(Icons.arrow_downward),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    Positioned.fill(
                      child: IgnorePointer(
                        child: TickerMode(
                          enabled: widget.isVisible,
                          child: MediaQuery.disableAnimationsOf(context)
                              ? placeholder ?? const SizedBox.shrink()
                              : AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: placeholder,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Card.outlined(
                margin: EdgeInsetsGeometry.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Padding(
                  padding: EdgeInsetsGeometry.fromLTRB(16, 4, 8, 4),
                  child: Row(
                    spacing: 8,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Focus(
                          focusNode: focusNode,
                          onKeyEvent: (node, event) {
                            if (event is KeyDownEvent &&
                                event.logicalKey == LogicalKeyboardKey.enter) {
                              final isNewLine =
                                  HardwareKeyboard.instance.isControlPressed ||
                                  HardwareKeyboard.instance.isShiftPressed;

                              if (isNewLine) {
                                // ctrl + enter
                                // shift + enter
                                final value = textEditingController.value;
                                textEditingController.value = value.copyWith(
                                  text: value.text.replaceRange(
                                    value.selection.start,
                                    value.selection.end,
                                    "\n",
                                  ),
                                  selection: TextSelection.collapsed(
                                    offset: value.selection.start + 1,
                                  ),
                                );
                              } else {
                                // enter
                                sendMessage();
                              }

                              return KeyEventResult.handled;
                            }

                            return KeyEventResult.ignored;
                          },
                          child: TextField(
                            controller: textEditingController,
                            minLines: 1,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText: l10n.chatInputHint,
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsetsGeometry.only(bottom: 4),
                        child: IconButton.filled(
                          onPressed: canSend && registered
                              ? () => sendMessage()
                              : null,
                          style: IconButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(Icons.arrow_outward),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConnectingPlaceholder extends StatelessWidget {
  const _ConnectingPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const ReconnectingIcon(),
            Flexible(
              child: Text(
                AppLocalizations.of(context).reconnecting,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyMessagePlaceholder extends StatelessWidget {
  const _EmptyMessagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: EdgeInsetsGeometry.all(16),
              child: Icon(Icons.forum_outlined),
            ),
          ),
          Text(l10n.navChat, style: texts.titleMedium),
          Text(l10n.chatEmptyDescription, style: texts.bodyMedium),
        ],
      ),
    );
  }
}

class _MessageContainerWidget extends StatelessWidget {
  final Message message;
  const _MessageContainerWidget({required this.message});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final texts = Theme.of(context).textTheme;

    late Widget? profile;
    late String nickname; // TODO: runtime name
    late DateTime time;
    late String content;
    late bool initiative;
    late bool isUser;

    switch (message) {
      case final AssistantMessage aMessage:
        profile = Image.asset(
          "assets/yachiyo_circle_icon.png",
          width: 32,
          height: 32,
        );
        nickname = "Yachiyo";
        time = aMessage.time;
        content = aMessage.content;
        initiative = aMessage.initiative;
        isUser = false;
      case final UserMessage uMessage:
        profile = null;
        nickname = l10n.chatYou;
        time = uMessage.time;
        content = uMessage.content;
        initiative = false;
        isUser = true;
    }

    return Padding(
      padding: EdgeInsetsGeometry.only(bottom: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (profile != null) profile,
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.7,
                ),
                child: Column(
                  crossAxisAlignment: isUser
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    if (initiative)
                      InkWell(
                        onTap: () {},
                        borderRadius: BorderRadius.circular(12),
                        child: Row(
                          spacing: 4,
                          children: [
                            Icon(Icons.auto_awesome, size: 10),
                            Text(
                              l10n.initiativeMessage,
                              style: texts.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(isUser ? 12 : 4),
                          topRight: Radius.circular(isUser ? 4 : 12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(12),
                        ),
                      ),
                      child: Text(content),
                    ),
                    Text(
                      "$nickname · ${DateFormat('HH:mm').format(time)}",
                      style: texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
