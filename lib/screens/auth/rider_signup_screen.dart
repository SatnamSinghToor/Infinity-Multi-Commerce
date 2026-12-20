// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for rider signup screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/tokens.dart';
import '../root_router.dart';
import 'auth_style.dart';

class RiderSignupScreen extends StatefulWidget {
  final String fullName;
  final String phone;
  final String email;
  final String password;
  final String referralCode;

  const RiderSignupScreen({
    super.key,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.password,
    required this.referralCode,
  });

  @override
  State<RiderSignupScreen> createState() => _RiderSignupScreenState();
}

class _RiderSignupScreenState extends State<RiderSignupScreen> {
  String _vehicle = 'Bike';
  final _licenseController = TextEditingController();

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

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
      await auth.becomeDeliveryPartner(
        fullName: widget.fullName,
        vehicleType: _vehicle,
      );
      if (!mounted) return;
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
          'Rider Setup',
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
                'Delivery Partner Details',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Choose your vehicle and add your document details.',
                style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: _vehicle,
                decoration: authFieldDecoration(
                  hint: 'Vehicle Type',
                  prefix: const Icon(Iconsax.truck_fast_copy),
                ),
                items: const [
                  DropdownMenuItem(value: 'Bike', child: Text('Bike')),
                  DropdownMenuItem(value: 'Scooter', child: Text('Scooter')),
                  DropdownMenuItem(value: 'Cycle', child: Text('Cycle')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _vehicle = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _licenseController,
                decoration: authFieldDecoration(
                  hint: 'Driving License / Aadhaar (optional)',
                  prefix: const Icon(Iconsax.card_copy),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: AppControl.lg,
                child: ElevatedButton(
                  onPressed: isLoading ? null : _submit,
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
                          'Complete Rider Sign Up',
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
