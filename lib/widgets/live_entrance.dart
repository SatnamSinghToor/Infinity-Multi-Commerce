// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for live entrance.

import 'package:material_ui/material_ui.dart';

class LiveEntrance extends StatefulWidget {
  final String id;
  final Set<String> seen;
  final Widget child;

  const LiveEntrance({
    super.key,
    required this.id,
    required this.seen,
    required this.child,
  });

  @override
  State<LiveEntrance> createState() => _LiveEntranceState();
}

class _LiveEntranceState extends State<LiveEntrance>
    with SingleTickerProviderStateMixin {
  late final bool _isNew = widget.seen.add(widget.id);
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: _isNew ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (_isNew) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizeTransition(
        sizeFactor: curved,
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.08),
              end: Offset.zero,
            ).animate(curved),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
