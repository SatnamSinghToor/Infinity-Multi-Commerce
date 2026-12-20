// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: A slide-to-confirm control for hand-off steps that must not be tapped by accident.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../utils/tokens.dart';

class SlideToConfirm extends StatefulWidget {
  final String label;

  final String busyLabel;

  final IconData icon;

  final Color? color;

  final bool enabled;

  final Future<void> Function()? onConfirm;

  const SlideToConfirm({
    super.key,
    required this.label,
    this.busyLabel = 'Working…',
    this.icon = Iconsax.arrow_right_3_copy,
    this.color,
    this.enabled = true,
    this.onConfirm,
  });

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  static const double _height = 56;
  static const double _thumb = 46;
  static const double _pad = 5;

  double _progress = 0;
  bool _busy = false;

  bool get _live => widget.enabled && !_busy && widget.onConfirm != null;

  void _drag(double dx, double travel) {
    if (!_live || travel <= 0) return;
    setState(
      () => _progress = (_progress + dx / travel).clamp(0.0, 1.0).toDouble(),
    );
  }

  Future<void> _release() async {
    if (!_live) {
      if (_progress != 0 && mounted) setState(() => _progress = 0);
      return;
    }
    if (_progress < 0.82) {
      setState(() => _progress = 0);
      return;
    }
    final run = widget.onConfirm!;
    setState(() {
      _progress = 1;
      _busy = true;
    });
    try {
      await run();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0;
        });
      }
    }
  }

  void _slideByHand() {
    if (!_live) return;
    setState(() => _progress = 1);
    unawaited(_release());
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.tokens.primary;
    final live = _live || _busy;
    return LayoutBuilder(
      builder: (context, constraints) {
        final travel = (constraints.maxWidth - _thumb - _pad * 2)
            .clamp(0.0, double.infinity)
            .toDouble();
        return Semantics(
          button: true,
          enabled: _live,
          label: widget.label,
          onTap: _live ? _slideByHand : null,
          child: GestureDetector(
            onHorizontalDragUpdate: (details) =>
                _drag(details.delta.dx, travel),
            onHorizontalDragEnd: (_) => unawaited(_release()),
            onHorizontalDragCancel: () {
              if (mounted) setState(() => _progress = 0);
            },
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: live
                    ? color.withValues(alpha: 0.12)
                    : const Color(0xFFEDEDED),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: live
                      ? color.withValues(alpha: 0.35)
                      : const Color(0xFFDDDDDD),
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _progress,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 58),
                      child: Text(
                        _busy ? widget.busyLabel : widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: live ? color : const Color(0xFF9E9E9E),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: _pad + travel * _progress,
                    top: _pad,
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: BoxDecoration(
                        color: live ? color : const Color(0xFFBDBDBD),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(widget.icon, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
