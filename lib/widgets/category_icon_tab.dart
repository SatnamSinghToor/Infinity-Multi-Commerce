// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for category icon tab.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/constants.dart';
import 'pressable.dart';

class CategoryIconTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? imageAsset;
  final bool isSelected;
  final VoidCallback onTap;

  final Color accent;

  const CategoryIconTab({
    super.key,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    this.imageAsset,
    this.accent = const Color(0xFF6B7280),
  });

  @override
  Widget build(BuildContext context) {
    final image = imageAsset;
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: SizedBox(
            width: 72,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: isSelected
                          ? AppConstants.primaryColor
                          : Colors.white,
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? AppConstants.primaryColor.withValues(alpha: 0.25)
                            : Colors.black.withValues(alpha: 0.06),
                        blurRadius: isSelected ? 12 : 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: image == null
                        ? Icon(icon, size: 26, color: accent)
                        : Padding(
                            padding: const EdgeInsets.all(3),
                            child: Image.asset(
                              image,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  Icon(icon, size: 26, color: accent),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? AppConstants.textPrimaryColor
                        : AppConstants.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 3,
                  width: isSelected ? 22 : 0,
                  decoration: BoxDecoration(
                    color: AppConstants.primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
