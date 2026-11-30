import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/core/model/message.dart';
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
  late final ProviderData _data;
  late final TextEditingController textEditingController;
  final ScrollController listViewController = ScrollController();
  final FocusNode focusNode = FocusNode();

  int previousMessageCount = 0;
  bool registered = false;
  bool _isPositioning = false;

  bool get canSend => textEditingController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();

    _data = context.read<PancakeProvider>().data;
    textEditingController = TextEditingController(text: _data.draftText);

    textEditingController.addListener(syncText);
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
        if (_isPositioning) {
          setState(() => _isPositioning = false);
        }
        return;
      }
      listViewController.jumpTo(target);
      _jumpToBottom(remainingAttempts: remainingAttempts - 1);
    });
  }

  void _handleMessageCountChange(int messageCount) {
    if (messageCount == 0) {
      previousMessageCount = 0;
    }

    if (!widget.isVisible) return;

    if (messageCount > previousMessageCount) {
      if (previousMessageCount == 0) {
        _isPositioning = true;
        _jumpToBottom();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !widget.isVisible || !listViewController.hasClients) {
            return;
          }
          listViewController.animateTo(
            listViewController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
          );
        });
      }
    }

    previousMessageCount = messageCount;
  }

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;

    final provider = context.watch<PancakeProvider>();
    registered = provider.data.registered;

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
                child: Consumer<PancakeProvider>(
                  builder: (context, provider, child) {
                    final messages = provider.data.messages;
                    _handleMessageCountChange(messages.length);

                    if (messages.isEmpty) {
                      if (provider.data.phase == RuntimePhase.connecting ||
                          (provider.data.registered &&
                              !provider.data.messagesLoaded)) {
                        return const SizedBox.shrink();
                      }
                      return _EmptyMessagePlaceholder();
                    }
                    return AnimatedOpacity(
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
                    );
                  },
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
                              hintText: "How about your day...",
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

class _EmptyMessagePlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
          Text("Chat", style: texts.titleMedium),
          Text("Some experience, or just say Hello.", style: texts.bodyMedium),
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
        nickname = "You";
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
                            Text("Initiatively came.", style: texts.bodySmall),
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
