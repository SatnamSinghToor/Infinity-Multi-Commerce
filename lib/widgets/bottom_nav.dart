// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for bottom nav.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/tokens.dart';
import 'pressable.dart';

/// The four symbols of the customer bar, drawn as the reference draws them.
enum _NavIcon { home, categories, orders, profile }

class BottomNavWidget extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;

  const BottomNavWidget({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static List<String> _labels(AppLocalizations l10n) => [
    l10n.navHome,
    l10n.navCategories,
    l10n.navOrders,
    l10n.navProfile,
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final labels = _labels(AppLocalizations.of(context));
    final onDarkBar = tokens.card.computeLuminance() < 0.5;
    final idle = onDarkBar ? tokens.textSecondary : const Color(0xFF3A3A3A);
    final idleLabel = onDarkBar
        ? tokens.textSecondary
        : const Color(0xFF858585);
    return Container(
      decoration: BoxDecoration(color: tokens.card),
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: tokens.card,
                    borderRadius: AppRadius.card,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Row(
                children: List.generate(_NavIcon.values.length, (index) {
                  final selected = currentIndex == index;
                  return Expanded(
                    child: Pressable(
                      child: GestureDetector(
                        onTap: () => onTap(index),
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 25,
                              height: 23,
                              child: CustomPaint(
                                painter: _NavIconPainter(
                                  icon: _NavIcon.values[index],
                                  filled: selected,
                                  color: selected ? tokens.primary : idle,
                                  face: tokens.card,
                                ),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              labels[index],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                color: selected
                                    ? tokens.textPrimary
                                    : idleLabel,
                                fontSize: 10.6,
                                height: 1.3,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every symbol is drawn in a 24 x 24 box: an outline when idle and the
/// same shape filled, with the inner lines in the bar colour, when chosen.
class _NavIconPainter extends CustomPainter {
  final _NavIcon icon;
  final bool filled;
  final Color color;
  final Color face;

  const _NavIconPainter({
    required this.icon,
    required this.filled,
    required this.color,
    required this.face,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()..color = color;
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = filled ? face : color;
    switch (icon) {
      case _NavIcon.home:
        _home(canvas, stroke, fill, inner);
      case _NavIcon.categories:
        _grid(canvas, stroke, fill);
      case _NavIcon.orders:
        _parcel(canvas, stroke, fill, inner);
      case _NavIcon.profile:
        _person(canvas, stroke, fill);
    }
    canvas.restore();
  }

  void _home(Canvas canvas, Paint stroke, Paint fill, Paint smile) {
    const left = 3.2, right = 20.8, top = 3.6, eave = 10.6, bottom = 20.6;
    const corner = 3.6, round = 1.7;
    const middle = (left + right) / 2;
    final house = Path()
      ..moveTo(left + corner, bottom)
      ..lineTo(right - corner, bottom)
      ..quadraticBezierTo(right, bottom, right, bottom - corner)
      ..lineTo(right, eave + round)
      ..quadraticBezierTo(right, eave, right - round, eave - round * 0.6)
      ..lineTo(middle + round, top + round)
      ..quadraticBezierTo(middle, top, middle - round, top + round)
      ..lineTo(left + round, eave - round * 0.6)
      ..quadraticBezierTo(left, eave, left, eave + round)
      ..lineTo(left, bottom - corner)
      ..quadraticBezierTo(left, bottom, left + corner, bottom)
      ..close();
    if (filled) {
      canvas.drawPath(house, fill);
    } else {
      canvas.drawPath(house, stroke);
    }
    smile.strokeWidth = 1.8;
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(12, 14.6), radius: 3.4),
      0.14 * math.pi,
      0.72 * math.pi,
      false,
      smile,
    );
  }

  void _grid(Canvas canvas, Paint stroke, Paint fill) {
    const side = 7.1, gap = 2.2, radius = 2.3;
    final pale = Paint()..color = color.withValues(alpha: 0.22);
    final topRight = RRect.fromRectAndRadius(
      const Rect.fromLTWH(12 + gap / 2, 4.2, side, side),
      const Radius.circular(radius),
    );
    final bottomLeft = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.7, 12.7, side, side),
      const Radius.circular(radius),
    );
    if (filled) {
      canvas.drawCircle(const Offset(8.25, 7.75), 3.5, fill);
      canvas.drawRRect(topRight, fill);
      canvas.drawRRect(bottomLeft, fill);
      canvas.drawCircle(const Offset(15.75, 16.25), 3.5, fill);
      return;
    }
    canvas.drawCircle(const Offset(8.25, 7.75), 3.5, stroke);
    canvas.drawRRect(topRight, pale);
    canvas.drawRRect(topRight, stroke);
    canvas.drawRRect(bottomLeft, pale);
    canvas.drawRRect(bottomLeft, stroke);
    canvas.drawCircle(const Offset(15.75, 16.25), 3.5, stroke);
  }

  void _parcel(Canvas canvas, Paint stroke, Paint fill, Paint inner) {
    const middle = 12.0, top = 3.4, eave = 7.8, low = 16.2, bottom = 20.6;
    const side = 4.0, far = 20.0, meet = 12.2;
    final box = Path()
      ..moveTo(middle, top)
      ..lineTo(far, eave)
      ..lineTo(far, low)
      ..lineTo(middle, bottom)
      ..lineTo(side, low)
      ..lineTo(side, eave)
      ..close();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.miter
      ..color = filled ? face : color;
    if (filled) {
      canvas.drawPath(box, fill);
      canvas.drawPath(box, edge);
    } else {
      canvas.drawPath(box, edge);
    }
    inner.color = filled ? face : color;
    final folds = Path()
      ..moveTo(side, eave)
      ..lineTo(middle, meet)
      ..lineTo(far, eave)
      ..moveTo(middle, meet)
      ..lineTo(middle, bottom);
    canvas.drawPath(folds, inner);

    // A strip of packing tape across the lid's top-left edge.
    final tape = Path()
      ..moveTo(6.5, 6.45)
      ..lineTo(7.95, 5.65)
      ..lineTo(9.1, 7.75)
      ..lineTo(7.65, 8.55)
      ..close();
    canvas.drawPath(
      tape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeJoin = StrokeJoin.miter
        ..color = filled ? face : color,
    );
  }

  void _person(Canvas canvas, Paint stroke, Paint fill) {
    const head = Offset(12, 7.4);
    const body = Rect.fromLTWH(5.7, 13.3, 12.6, 7.2);
    if (filled) {
      canvas.drawCircle(head, 3.5, fill);
      canvas.drawOval(body, fill);
      return;
    }
    canvas.drawCircle(head, 3.5, stroke);
    canvas.drawOval(body, stroke);
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) =>
      oldDelegate.icon != icon ||
      oldDelegate.filled != filled ||
      oldDelegate.color != color ||
      oldDelegate.face != face;
}
