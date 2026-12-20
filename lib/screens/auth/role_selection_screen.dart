// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for role selection screen.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/tokens.dart';
import '../../widgets/pressable.dart';
import '../root_router.dart';
import 'auth_style.dart';
import 'rider_signup_screen.dart';
import 'seller_signup_screen.dart';

class RoleSelectionScreen extends StatelessWidget {
  final String fullName;
  final String phone;
  final String email;
  final String password;
  final String referralCode;

  const RoleSelectionScreen({
    super.key,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.password,
    required this.referralCode,
  });

  Future<void> _completeCustomerSignup(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.signUp(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
      referralCode: referralCode,
    );
    if (!context.mounted) return;
    if (ok) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const RootRouter()),
        (route) => false,
      );
    } else if (auth.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.error!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: whiteStatusBar,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.black,
          title: const Text(
            'Step 2 • Account Type',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'How would you like to use Infinity?',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick your role to continue with the right setup.',
                  style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 24),
                _RoleCard(
                  icon: Iconsax.shopping_bag_copy,
                  title: 'Customer',
                  subtitle: 'Shop groceries, essentials & daily needs',
                  color: const Color(0xFF2563EB),
                  onTap: isLoading
                      ? null
                      : () => _completeCustomerSignup(context),
                ),
                const SizedBox(height: 14),
                _RoleCard(
                  icon: Iconsax.shop_copy,
                  title: 'Seller / Store Owner',
                  subtitle: 'Set up your store, KYC & start selling',
                  color: const Color(0xFF059669),
                  onTap: isLoading
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SellerSignupScreen(
                              fullName: fullName,
                              phone: phone,
                              email: email,
                              password: password,
                              referralCode: referralCode,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 14),
                _RoleCard(
                  icon: Iconsax.truck_fast_copy,
                  title: 'Delivery Partner (Rider)',
                  subtitle: 'Deliver orders & earn per trip with incentives',
                  color: const Color(0xFFD97706),
                  onTap: isLoading
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RiderSignupScreen(
                              fullName: fullName,
                              phone: phone,
                              email: email,
                              password: password,
                              referralCode: referralCode,
                            ),
                          ),
                        ),
                ),
                if (isLoading) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Iconsax.arrow_right_3_copy,
                size: 20,
                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
