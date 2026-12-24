// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: SnapBuy-style sign in screen.

import 'package:flutter/gestures.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../utils/tokens.dart';
import '../help_screens.dart';
import '../root_router.dart';
import 'auth_skip_button.dart';
import 'auth_style.dart';
import 'google_auth_button.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import '../../widgets/pressable.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  bool _obscure = true;
  bool _busy = false;
  bool _useEmail = false;

  bool _notFound = false;
  bool _codeSent = false;

  bool get _isEmail => _useEmail;

  String get _phone {
    var d = _idController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d;
  }

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TermsScreen()),
      );
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PoliciesScreen()),
      );
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _idController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _setMode(bool email) {
    if (_useEmail == email) return;
    setState(() {
      _useEmail = email;
      _notFound = false;
      _codeSent = false;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final id = _idController.text.trim();
    if (id.isEmpty) return;
    if (_isEmail && _passwordController.text.isEmpty) return;
    if (!_isEmail && _codeSent && _codeController.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _notFound = false;
    });
    final auth = context.read<AuthProvider>();
    bool ok;
    if (_isEmail) {
      ok = await auth.signIn(email: id, password: _passwordController.text);
    } else if (!_codeSent) {
      ok = await auth.sendPhoneCode(phone: _phone);
      if (ok && mounted) setState(() => _codeSent = true);
    } else {
      ok = await auth.verifyPhoneCode(smsCode: _codeController.text.trim());
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const RootRouter()),
        (route) => false,
      );
    } else {
      final err = auth.error ?? '';
      if (err.contains('Invalid')) setState(() => _notFound = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }
  }

  void _goRegister() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegisterScreen(
          initialEmail: _isEmail ? _idController.text.trim() : null,
          initialPhone: _isEmail ? null : _phone,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLoading = context.watch<AuthProvider>().isLoading || _busy;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: whiteStatusBar,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, room) {
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: room.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: AppSpacing.sm),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: AuthSkipButton(pill: true),
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Welcome Back!',
                          style: GoogleFonts.poppins(
                            fontSize: 23,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: AppConstants.textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sign in to continue shopping',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppConstants.textSecondaryColor,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        _modeToggle(),
                        const SizedBox(height: AppSpacing.lg),
                        _fieldLabel(_isEmail ? 'Email Address' : 'Phone Number'),
                        const SizedBox(height: 7),
                        _idField(),
                        const SizedBox(height: AppSpacing.md),
                        _fieldLabel(_isEmail || !_codeSent ? 'Password' : 'SMS Code'),
                        const SizedBox(height: 7),
                        _secondField(),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Pressable(
                            child: TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordScreen(),
                                ),
                              ),
                              child: Text(
                                'Forgot password?',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_notFound) _registerHint(),
                        const SizedBox(height: AppSpacing.xs),
                        _continueButton(isLoading),
                        const GoogleAuthButton(),
                        const SizedBox(height: AppSpacing.md),
                        _appleButton(),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            0,
                            AppSpacing.lg,
                            0,
                            AppSpacing.md,
                          ),
                          child: Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: AppConstants.textSecondaryColor,
                              ),
                              children: [
                                TextSpan(
                                  text: l10n.authAgree(AppConstants.appName),
                                ),
                                TextSpan(
                                  text: l10n.authTerms,
                                  recognizer: _termsTap,
                                  style: const TextStyle(
                                    color: AppConstants.primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextSpan(text: l10n.authAnd),
                                TextSpan(
                                  text: l10n.authPrivacy,
                                  recognizer: _privacyTap,
                                  style: const TextStyle(
                                    color: AppConstants.primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Row(
      children: [
        Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppConstants.textPrimaryColor,
          ),
        ),
        const SizedBox(width: 3),
        const Text(
          '*',
          style: TextStyle(color: AppConstants.dangerColor, fontSize: 14),
        ),
      ],
    );
  }

  Widget _modeToggle() {
    final email = _useEmail;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E8E4)),
      ),
      child: Row(
        children: [
          Expanded(child: _modeTab('Mobile', !email, () => _setMode(false))),
          Expanded(child: _modeTab('Email', email, () => _setMode(true))),
        ],
      ),
    );
  }

  Widget _modeTab(String label, bool active, VoidCallback onTap) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: active ? AppConstants.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : AppConstants.textSecondaryColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _idField() {
    return SizedBox(
      height: 52,
      child: TextField(
        controller: _idController,
        onChanged: (_) => setState(() {
          _notFound = false;
          _codeSent = false;
        }),
        keyboardType: _isEmail
            ? TextInputType.emailAddress
            : TextInputType.phone,
        textInputAction: TextInputAction.next,
        style: const TextStyle(fontSize: 14),
        decoration: authFieldDecoration(
          hint: _isEmail ? 'Enter your email' : 'Enter your phone number',
          prefix: _isEmail
              ? const Icon(
                  Iconsax.sms_copy,
                  color: AppConstants.textSecondaryColor,
                  size: 20,
                )
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 12),
                    IndiaFlag(),
                    SizedBox(width: 5),
                    Text(
                      '+91',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimaryColor,
                        fontSize: 13.5,
                      ),
                    ),
                    SizedBox(width: 4),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _secondField() {
    if (!_isEmail && _codeSent) {
      return SizedBox(
        height: 52,
        child: TextField(
          controller: _codeController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontSize: 14),
          decoration: authFieldDecoration(
            hint: 'Enter SMS code',
            prefix: const Icon(
              Iconsax.sms_copy,
              color: AppConstants.textSecondaryColor,
              size: 20,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: TextField(
        controller: _passwordController,
        obscureText: _obscure,
        onChanged: (_) => setState(() => _notFound = false),
        style: const TextStyle(fontSize: 14),
        decoration: authFieldDecoration(
          hint: _isEmail ? 'Enter your password' : 'Password (optional for OTP)',
          prefix: const Icon(
            Iconsax.lock_1_copy,
            color: AppConstants.textSecondaryColor,
            size: 20,
          ),
          suffix: Pressable(
            child: IconButton(
              icon: Icon(
                _obscure ? Iconsax.eye_slash_copy : Iconsax.eye_copy,
                size: 20,
                color: AppConstants.textSecondaryColor,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
      ),
    );
  }

  Widget _registerHint() {
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppConstants.primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppConstants.primaryColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _isEmail ? l10n.authNoLoginEmail : l10n.authNoLoginPhone,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppConstants.textPrimaryColor,
              ),
            ),
          ),
          Pressable(
            child: TextButton(
              onPressed: _goRegister,
              child: Text(
                l10n.authSignUp,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _appleButton() {
    return SizedBox(
      height: 50,
      child: Pressable(
        child: OutlinedButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Continue with Apple is coming soon.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE4E8E4)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.apple, size: 22, color: AppConstants.textPrimaryColor),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Continue with Apple',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppConstants.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _continueButton(bool loading) {
    return SizedBox(
      height: 52,
      child: Pressable(
        child: ElevatedButton(
          onPressed: loading ? null : _submit,
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Sign In',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
        ),
      ),
    );
  }
}
