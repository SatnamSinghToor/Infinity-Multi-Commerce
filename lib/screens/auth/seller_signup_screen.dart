// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller signup screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/tokens.dart';
import '../root_router.dart';
import 'auth_style.dart';

class SellerSignupScreen extends StatefulWidget {
  final String fullName;
  final String phone;
  final String email;
  final String password;
  final String referralCode;

  const SellerSignupScreen({
    super.key,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.password,
    required this.referralCode,
  });

  @override
  State<SellerSignupScreen> createState() => _SellerSignupScreenState();
}

class _SellerSignupScreenState extends State<SellerSignupScreen> {
  final _storeController = TextEditingController();
  final _addressController = TextEditingController();
  final _gstController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _storeController.addListener(() => setState(() {}));
    _addressController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _storeController.dispose();
    _addressController.dispose();
    _gstController.dispose();
    super.dispose();
  }

  bool get _complete =>
      _storeController.text.trim().isNotEmpty &&
      _addressController.text.trim().isNotEmpty;

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.signUp(
      email: widget.email,
      password: widget.password,
      fullName: widget.fullName,
      phone: widget.phone,
      referralCode: widget.referralCode,
    );
    if (!mounted) return;
    if (ok) {
      final sellerOk = await auth.becomeSeller(
        businessName: _storeController.text.trim(),
        ownerName: widget.fullName.trim(),
        businessAddress: _addressController.text.trim(),
        gstNumber: _gstController.text.trim(),
      );
      if (!mounted) return;
      if (!sellerOk) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Account created, but the store could not be set up. '
              'You can finish this from Profile.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        title: const Text(
          'Seller Setup',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Store & KYC Details',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Enter your shop details to register as a Seller.',
                style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _storeController,
                decoration: authFieldDecoration(
                  hint: 'Store Name *',
                  prefix: const Icon(Iconsax.shop_copy),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressController,
                decoration: authFieldDecoration(
                  hint: 'Store Address *',
                  prefix: const Icon(Iconsax.location_copy),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _gstController,
                decoration: authFieldDecoration(
                  hint: 'GST / PAN / FSSAI (optional)',
                  prefix: const Icon(Iconsax.document_text_copy),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: AppControl.lg,
                child: ElevatedButton(
                  onPressed: (_complete && !isLoading) ? _submit : null,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Complete Seller Sign Up',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
