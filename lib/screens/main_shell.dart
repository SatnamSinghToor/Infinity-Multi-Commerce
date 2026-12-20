// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for main shell.

import 'package:material_ui/material_ui.dart';

import '../utils/constants.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/listing_common.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static final ValueNotifier<int> tab = ValueNotifier<int>(0);

  static const home = 0;
  static const categories = 1;
  static const cart = 2;
  static const profile = 3;

  static void goTo(BuildContext context, int index) {
    tab.value = index;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  late final Set<int> _opened;

  late final AnimationController _arriving = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
    value: 1,
  );

  @override
  void initState() {
    super.initState();

    MainShell.tab.value = MainShell.home;
    _opened = {MainShell.home};
    MainShell.tab.addListener(_fadeInTab);
  }

  void _fadeInTab() {
    if (mounted) _arriving.forward(from: 0.55);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_fadeInTab);
    _arriving.dispose();
    super.dispose();
  }

  static const _builders = <WidgetBuilder>[_home, _categories, _cart, _profile];

  static Widget _home(BuildContext _) => const HomeScreen();
  static Widget _categories(BuildContext _) => const CategoriesScreen();
  static Widget _cart(BuildContext _) => const CartScreen();
  static Widget _profile(BuildContext _) => const ProfileScreen();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MainShell.tab,
      builder: (context, index, _) {
        _opened.add(index);
        return Scaffold(
          backgroundColor: AppConstants.backgroundColor,

          extendBody: true,
          body: FadeTransition(
            opacity: _arriving,
            child: IndexedStack(
              index: index,
              children: [
                for (var i = 0; i < _builders.length; i++)
                  _opened.contains(i)
                      ? _builders[i](context)
                      : const SizedBox.shrink(),
              ],
            ),
          ),

          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index == MainShell.home || index == MainShell.categories)
                const ViewCartPill(),
              if (index != MainShell.cart)
                BottomNavWidget(
                  currentIndex: index,
                  onTap: (i) => MainShell.tab.value = i,
                ),
            ],
          ),
        );
      },
    );
  }
}
