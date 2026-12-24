// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for category tile.

import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'app_network_image.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../providers/product_provider.dart';
import '../utils/constants.dart';
import 'pressable.dart';

const categoryTints = [
  Color(0xFFFFF1E0),
  Color(0xFFFFF6D6),
  Color(0xFFFFE9DC),
  Color(0xFFEFF6E8),
  Color(0xFFE8F1F8),
  Color(0xFFFCEBEF),
];

const Color _categoryTileBg = Color(0xFFF2F4F8);

String? categoryImageUrl(ProductProvider provider, String category) {
  for (final product in provider.allProducts) {
    final url = product.imageUrl;
    if (provider.inCategoryGroup(product, category) &&
        url != null &&
        url.isNotEmpty) {
      return url;
    }
  }
  return null;
}

IconData categoryIcon(ProductProvider provider, String category) {
  final index = provider.categories.indexOf(category);
  return index >= 0 && index < provider.categoryIcons.length
      ? provider.categoryIcons[index]
      : Iconsax.category_copy;
}

String breakableName(String name) => name.replaceAll('/', '/​');

class CategoryArt extends StatelessWidget {
  final String? imageUrl;
  final IconData icon;
  final Color tint;
  final bool circle;
  final double iconSize;

  final String? backgroundUrl;

  final bool hidePicture;
  final bool coverOnly;

  const CategoryArt({
    super.key,
    required this.imageUrl,
    required this.icon,
    required this.tint,
    this.circle = false,
    this.iconSize = 30,
    this.backgroundUrl,
    this.hidePicture = false,
    this.coverOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(icon, size: iconSize, color: AppConstants.primaryColor),
    );
    final url = imageUrl;

    final Widget content = hidePicture
        ? const SizedBox.shrink()
        : (url == null || url.isEmpty)
        ? fallback
        : Padding(
            padding: const EdgeInsets.all(8),
            child: AppNetworkImage(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => fallback,
            ),
          );

    final hasBackground = (backgroundUrl ?? '').isNotEmpty;
    final coverFirst = coverOnly && hasBackground;

    return Container(
      decoration: BoxDecoration(
        color: tint,
        // A cover drawn above the picture uses the Stack below instead.
        image: hasBackground && !coverFirst
            ? DecorationImage(
                image: CachedNetworkImageProvider(backgroundUrl!),
                fit: BoxFit.cover,
              )
            : null,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          if (coverFirst)
            AppNetworkImage(
              backgroundUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

class CategoryTile extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final IconData icon;
  final Color tint;

  final String? backgroundUrl;

  final bool hidePicture;
  final bool coverOnly;
  final VoidCallback onTap;

  const CategoryTile({
    super.key,
    required this.name,
    required this.imageUrl,
    required this.icon,
    required this.tint,
    this.backgroundUrl,
    this.hidePicture = false,
    this.coverOnly = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: CategoryArt(
                imageUrl: imageUrl,
                icon: icon,
                tint: _categoryTileBg,
                backgroundUrl: backgroundUrl,
                hidePicture: hidePicture,
                coverOnly: coverOnly,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              breakableName(name),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                height: 1.15,
                fontWeight: FontWeight.w500,
                color: AppConstants.textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
