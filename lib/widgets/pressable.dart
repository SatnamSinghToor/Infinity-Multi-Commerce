// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for pressable.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class Pressable extends StatefulWidget {
  final Widget child;

  final bool? enabled;

  final double pressedScale;

  final VoidCallback? onPressed;

  const Pressable({
    super.key,
    required this.child,
    this.enabled,
    this.pressedScale = 0.95,
    this.onPressed,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  static const _slop = 18.0;

  bool _down = false;
  Offset? _start;

  bool get _enabled {
    final explicit = widget.enabled;
    if (explicit != null) return explicit;
    if (widget.onPressed != null) return true;
    final child = widget.child;
    if (child is ButtonStyleButton) return child.enabled;
    if (child is IconButton) return child.onPressed != null;
    return true;
  }

  void _press(PointerDownEvent event) {
    if (!_enabled) return;
    _start = event.position;
    setState(() => _down = true);
  }

  void _move(PointerMoveEvent event) {
    final start = _start;
    if (!_down || start == null) return;
    if ((event.position - start).distance > _slop) _release();
  }

  void _lift(PointerUpEvent event) {
    final wasTap = _down;
    _release();
    if (wasTap) HapticFeedback.selectionClick();
  }

  void _release() {
    _start = null;
    if (_down && mounted) setState(() => _down = false);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _press,
      onPointerMove: _move,
      onPointerUp: _lift,
      onPointerCancel: (_) => _release(),
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.onPressed == null
            ? widget.child
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onPressed,
                child: widget.child,
              ),
      ),
    );
  }
}
