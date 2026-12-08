import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pancake/application/provider/provider.dart';
import 'package:pancake/application/settings/settings_controller.dart';
import 'package:pancake/features/chat/chat_pane.dart';
import 'package:pancake/features/connect/connect_pane.dart';
import 'package:pancake/features/notification/pancake_notification.dart';
import 'package:pancake/features/observe/observe_pane.dart';
import 'package:pancake/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

class PancakeScaffold extends StatefulWidget {
  const PancakeScaffold({super.key});

  @override
  State<PancakeScaffold> createState() => _PancakeLayout();
}

enum PancakePageIndex { space, chat, observe, connect }

const _mobilePage = [
  PancakePageIndex.chat,
  PancakePageIndex.observe,
  PancakePageIndex.connect,
];

const _desktopPage = [
  PancakePageIndex.space,
  PancakePageIndex.chat,
  PancakePageIndex.observe,
  PancakePageIndex.connect,
];

class _PancakeLayout extends State<PancakeScaffold> {
  final GlobalKey _chatPaneKey = GlobalKey();
  late final StreamSubscription<ProviderEvent> _providerSubscription;
  PancakePageIndex _page = PancakePageIndex.space;

  void _select(PancakePageIndex page) {
    setState(() {
      _page = page;
    });
  }

  @override
  void initState() {
    super.initState();
    final provider = context.read<PancakeProvider>();
    final settings = context.read<SettingsController>();  // This only read once.

    _providerSubscription = provider.events.listen((event) {
      if (!mounted) return;
      switch (event) {
        case EventNotification():
          PancakeNotification.show(context, event);
      }
    });

    if (settings.settings.enableReconnectOnStart == true) {
      provider.connect();
    }
  }

  @override
  void dispose() {
    _providerSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: ((context, constraints) {
        final width = constraints.maxWidth;
        final bool isDesktop = width > 800;

        final pageIndex = isDesktop ? _desktopPage : _mobilePage;
        final displayPage = !isDesktop && _page == PancakePageIndex.space
            ? PancakePageIndex.chat
            : _page;

        final index = pageIndex.indexOf(displayPage);

        void onPageChange(int index) {
          _select(pageIndex[index]);
        }

        final isChatVisible =
            displayPage == PancakePageIndex.chat ||
            displayPage == PancakePageIndex.space;
        final chatPane = ChatPane(
          key: _chatPaneKey,
          isVisible: isChatVisible,
          switchObservePage: () => _select(PancakePageIndex.observe),
        );

        final Widget content = isDesktop
            ? _CompactDesktop(
                ratio: width < 1000 ? 3 : 2,
                index: index,
                onPageChange: onPageChange,
                chatPane: chatPane,
              )
            : _Mobile(
                index: index,
                onPageChange: onPageChange,
                chatPane: chatPane,
              );

        return Stack(
          fit: StackFit.expand,
          children: [
            content,
            if (!isChatVisible)
              Offstage(offstage: true, child: Material(child: chatPane)),
          ],
        );
      }),
    );
  }
}

class _Mobile extends StatelessWidget {
  final int index;
  final ValueChanged<int> onPageChange;
  final Widget chatPane;

  const _Mobile({
    required this.index,
    required this.onPageChange,
    required this.chatPane,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _Head(),
          Divider(thickness: 0.6, height: 1),
          if (index != 2) SizedBox(height: 8),
          Expanded(
            child: _MobileContentLayer(
              page: index,
              pageSelect: onPageChange,
              chatPane: chatPane,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _Nav(
        index: index,
        onSelect: onPageChange,
      ),
    );
  }
}

class _CompactDesktop extends StatelessWidget {
  final int ratio;
  final int index;
  final ValueChanged<int> onPageChange;
  final Widget chatPane;

  const _CompactDesktop({
    required this.ratio,
    required this.index,
    required this.onPageChange,
    required this.chatPane,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _Rail(
            index: index,
            onSelect: onPageChange,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                _Head(showIcon: false),
                Expanded(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: index == 0 ? 1200 : 800,
                    ),
                    child: _CompactContentLayer(
                      page: index,
                      pageSelect: onPageChange,
                      chatPane: chatPane,
                      ratio: ratio,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileContentLayer extends StatelessWidget {
  final int page;
  final ValueChanged<int> pageSelect;
  final Widget chatPane;
  const _MobileContentLayer({
    required this.page,
    required this.pageSelect,
    required this.chatPane,
  });

  @override
  Widget build(BuildContext context) {
    switch (page) {
      case 1:
        return ObservePane();
      case 2:
        return ConnectPane();

      // case 0:
      default:
        return chatPane;
    }
  }
}

class _CompactContentLayer extends StatelessWidget {
  final int page;
  final ValueChanged<int> pageSelect;
  final Widget chatPane;
  final int ratio;
  const _CompactContentLayer({
    required this.page,
    required this.pageSelect,
    required this.ratio,
    required this.chatPane,
  });

  @override
  Widget build(BuildContext context) {
    switch (page) {
      case 1:
        return chatPane;
      case 2:
        return ObservePane();
      case 3:
        return Card(
          margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: ConnectPane(),
        );

      // case 0
      default:
        return Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              flex: ratio,
              child: Card(
                margin: EdgeInsets.only(left: 12, right: 12, bottom: 12),
                child: Padding(
                  padding: EdgeInsetsGeometry.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  child: chatPane,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsetsGeometry.only(
                        right: 12,
                        top: 12,
                        bottom: 12,
                      ),
                      child: ObservePane(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

class _Head extends StatelessWidget {
  final bool showIcon;
  const _Head({this.showIcon = true});

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsetsGeometry.symmetric(
          horizontal: showIcon ? 12 : 24,
          vertical: showIcon ? 12 : 24,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 12.0,
              children: [
                if (showIcon)
                  Image.asset("assets/pancake.png", width: 32, height: 32),
                Text(
                  "Pancake!",
                  style: GoogleFonts.kiwiMaru(
                    fontSize: texts.titleLarge!.fontSize,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;

  const _Rail({
    required this.index,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 80,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: Colors.grey, width: 0.1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsetsGeometry.symmetric(vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.max,
            children: [
              SizedBox(
                child: Padding(
                  padding: EdgeInsetsGeometry.only(top: 16, bottom: 24),
                  child: Image.asset(
                    "assets/pancake.png",
                    width: 32,
                    height: 32,
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.start,
                mainAxisSize: MainAxisSize.max,
                spacing: 4,
                children: [
                  for (var item in [
                    (0, l10n.navSpace, Icons.motion_photos_on_outlined),
                    (1, l10n.navChat, Icons.chat_bubble_outline),
                    (2, l10n.navObserve, Icons.bubble_chart_outlined),
                  ])
                    SizedBox(
                      height: 64,
                      width: 64,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onSelect(item.$1),
                        child: Container(
                          decoration: BoxDecoration(
                            color: index == item.$1
                                ? colors.secondaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: 4,
                            children: [
                              Icon(item.$3, size: 20),
                              Text(item.$2, style: texts.labelSmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (var item in [(3, l10n.navConnect, Icons.tune)])
                      SizedBox(
                        height: 64,
                        width: 64,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onSelect(item.$1),
                          child: Container(
                            decoration: BoxDecoration(
                              color: index == item.$1
                                  ? colors.secondaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              spacing: 4,
                              children: [
                                Icon(item.$3, size: 20),
                                Text(item.$2, style: texts.labelSmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Nav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;

  const _Nav({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey, width: 0.1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsetsGeometry.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            children: [
              for (var item in [
                (0, l10n.navChat, Icons.chat_bubble_outline),
                (1, l10n.navObserve, Icons.bubble_chart_outlined),
                (2, l10n.navConnect, Icons.tune),
              ])
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onSelect(item.$1),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: index == item.$1
                            ? colors.secondaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        spacing: 8,
                        children: [
                          Icon(item.$3, size: 18),
                          Text(item.$2, style: texts.labelLarge),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
