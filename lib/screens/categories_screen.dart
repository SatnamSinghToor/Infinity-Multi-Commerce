// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for categories screen.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/product_provider.dart';
import '../utils/constants.dart';
import '../widgets/plain_app_bar.dart';
import '../widgets/category_tile.dart';
import 'category_listing_screen.dart';
import 'main_shell.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  void _open(BuildContext context, String name) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CategoryListingScreen(title: name)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    final all = provider.categories.skip(1).toList();

    final stocked = all
        .where(
          (name) =>
              provider.subCategoriesOf(name).isNotEmpty ||
              provider.allProducts.any(
                (p) => provider.inCategoryGroup(p, name),
              ),
        )
        .toList();
    final names = stocked.isEmpty ? all : stocked;

    // The tile art is the cover here, so this slot only takes a picture the
    // category actually uploaded — never a product photo from inside it.
    String? picture(String name) =>
        provider.pictureRemoved(name) ? null : provider.categoryPicture(name);

    CategoryTile tile(int i) {
      final name = names[i];
      return CategoryTile(
        name: name,
        imageUrl: picture(name),
        backgroundUrl: provider.categoryCardImage(name),
        coverOnly: true,
        icon: categoryIcon(provider, name),
        tint: categoryTints[i % categoryTints.length],
        onTap: () => _open(context, name),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: PlainAppBar(
        titleText: 'Categories',
        onBack: () => MainShell.tab.value = MainShell.home,
      ),
      body: RefreshIndicator(
        onRefresh: provider.reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            32 + MediaQuery.of(context).padding.bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Shop by category',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimaryColor,
                ),
              ),
            ),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 12,
              childAspectRatio: 0.68,
              children: [for (var i = 0; i < names.length; i++) tile(i)],
            ),
          ],
        ),
      ),
    );
  }
}
