import 'package:material_ui/material_ui.dart';

class ReconnectingIcon extends StatefulWidget {
  const ReconnectingIcon({super.key});

  @override
  State<ReconnectingIcon> createState() => _ReconnectingIconState();
}

class _ReconnectingIconState extends State<ReconnectingIcon>
    with SingleTickerProviderStateMixin {
  late final _rotationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rotationController.reset();
    } else if (!_rotationController.isAnimating) {
      _rotationController.repeat();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.sync,
      size: 18,
      color: Theme.of(context).colorScheme.primary,
    );
    return _rotationController.isAnimating
        ? RotationTransition(turns: _rotationController, child: icon)
        : icon;
  }
}
