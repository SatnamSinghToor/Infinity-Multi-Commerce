// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product gallery.

import 'package:material_ui/material_ui.dart';

import 'app_network_image.dart';

import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../utils/constants.dart';

class ProductGallery extends StatefulWidget {
  final List<String> urls;
  final Widget? placeholder;

  final Object? heroTag;

  const ProductGallery({
    super.key,
    required this.urls,
    this.placeholder,
    this.heroTag,
  });

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  static const _height = 340.0;

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _photo(String url) {
    return AppNetworkImage(
      url,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Center(
        child: Icon(Iconsax.gallery_copy, size: 40, color: Colors.grey[400]),
      ),
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    final hasThumbs = urls.length > 1;

    return Container(
      width: double.infinity,
      color: AppConstants.backgroundColor,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: SizedBox(
        height: _height,
        child: Row(
          children: [
            if (hasThumbs) ...[
              SizedBox(
                width: 76,
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: urls.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _controller.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    ),
                    child: Container(
                      height: 76,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: i == _page
                              ? AppConstants.primaryColor
                              : const Color(0xFFE4E4E4),
                          width: i == _page ? 2 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      padding: const EdgeInsets.all(3),
                      child: AppNetworkImage(
                        urls[i],
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE4E4E4)),
                ),
                clipBehavior: Clip.antiAlias,
                child: _frame(urls),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _frame(List<String> urls) {
    if (urls.isEmpty) {
      final empty = widget.placeholder ?? const SizedBox.shrink();
      return _flight(empty);
    }
    return PageView.builder(
      controller: _controller,
      itemCount: urls.length,
      onPageChanged: (i) => setState(() => _page = i),
      itemBuilder: (_, i) {
        final page = Padding(
          padding: const EdgeInsets.all(8),
          child: _photo(urls[i]),
        );
        return i == _page ? _flight(page) : page;
      },
    );
  }

  Widget _flight(Widget child) {
    final tag = widget.heroTag;
    if (tag == null) return child;
    return Hero(tag: tag, child: child);
  }
}
