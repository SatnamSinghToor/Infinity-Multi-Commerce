// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: SnapBuy-style welcome / onboarding flow.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';
import '../utils/tokens.dart';
import '../widgets/pressable.dart';

class OnboardingScreen extends StatefulWidget {
  final void Function(bool createAccount) onFinished;

  final VoidCallback onSkip;

  const OnboardingScreen({
    super.key,
    required this.onFinished,
    required this.onSkip,
  });

  static const _prefsKey = 'onboarding_seen_v1';

  static Future<bool> hasSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefsKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, true);
    } catch (e) {
      debugPrint('Saving onboarding state failed: $e');
    }
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingPage {
  final String asset;
  final String title;
  final String body;

  const _OnboardingPage(this.asset, this.title, this.body);
}

const _pages = [
  _OnboardingPage(
    'assets/onboarding/page_2.png',
    'Discover Everything You Need',
    'Browse thousands of products from trusted stores and shop effortlessly, all in one place.',
  ),
  _OnboardingPage(
    'assets/onboarding/page_1.png',
    'Groceries in Just 10 Minutes',
    'Fresh essentials, snacks and daily needs delivered to your doorstep by your nearby store.',
  ),
  _OnboardingPage(
    'assets/onboarding/page_3.png',
    'Pay Your Way, Fast & Secure',
    'Choose UPI, cards, wallets or cash on delivery and track every order from cart to door.',
  ),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    OnboardingScreen.markSeen();
    widget.onFinished(false);
  }

  void _skip() {
    OnboardingScreen.markSeen();
    widget.onSkip();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, index) => _pageBody(index),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                    child: _actionButton(),
                  ),
                ],
              ),
              Positioned(top: 8, right: 18, child: _skipPill()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageBody(int index) {
    final page = _pages[index];
    final small = MediaQuery.sizeOf(context).height < 700;
    return Column(
      children: [
        SizedBox(height: small ? 30 : 54),
        Expanded(
          flex: 6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  const Color(0xFFF5F7FB),
                  BlendMode.multiply,
                ),
                child: Image.asset(
                  page.asset,
                  height: small ? 236 : 270,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: small ? 8 : 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            page.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: small ? 19 : 21.5,
              fontWeight: FontWeight.w600,
              height: 1.2,
              color: AppConstants.textPrimaryColor,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            page.body,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: small ? 12.5 : 13.5,
              height: 1.55,
              fontWeight: FontWeight.w400,
              color: AppConstants.textSecondaryColor,
            ),
          ),
        ),
        SizedBox(height: small ? 14 : 22),
        _dots(),
        SizedBox(height: small ? 8 : 18),
      ],
    );
  }

  Widget _dots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_pages.length, (i) {
        final active = i == _page;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 26 : 8,
          height: 6,
          decoration: BoxDecoration(
            color: active ? AppConstants.primaryColor : const Color(0xFFD9DEE6),
            borderRadius: BorderRadius.circular(10),
          ),
        );
      }),
    );
  }

  Widget _actionButton() {
    return Pressable(
      child: GestureDetector(
        onTap: _isLast ? _finish : _next,
        child: Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: AppConstants.primaryColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: AppConstants.primaryColor.withValues(alpha: 0.26),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            'Next',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _skipPill() {
    return Pressable(
      child: GestureDetector(
        onTap: _skip,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: const Color(0xFFE4E8E4)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Text(
            'Skip',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimaryColor,
            ),
          ),
        ),
      ),
    );
  }
}
