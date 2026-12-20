// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: The rider app screen that takes the customer's code and photo before a run is closed.

import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/delivery_verification_service.dart';
import '../../utils/constants.dart';
import '../../utils/format.dart';
import '../../utils/launch_actions.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/pressable.dart';

class DeliveryOtpScreen extends StatefulWidget {
  final String orderId;
  final String address;
  final double cashToCollect;
  final double fee;
  final double tip;

  /// The customer's number, so a rider who cannot read the code can ring them.
  final String customerPhone;

  const DeliveryOtpScreen({
    super.key,
    required this.orderId,
    this.address = '',
    this.cashToCollect = 0,
    this.fee = 0,
    this.tip = 0,
    this.customerPhone = '',
  });

  @override
  State<DeliveryOtpScreen> createState() => _DeliveryOtpScreenState();
}

class _DeliveryOtpScreenState extends State<DeliveryOtpScreen> {
  static const int codeLength = 6;

  final TextEditingController _code = TextEditingController();
  final FocusNode _focus = FocusNode();

  Uint8List? _photo;
  bool _takingPhoto = false;
  bool _submitting = false;
  String? _error;
  int _attempts = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  String get _typed => _code.text.trim().toUpperCase();

  bool get _ready => _typed.length == codeLength && _photo != null;

  Future<void> _takePhoto({ImageSource source = ImageSource.camera}) async {
    if (_takingPhoto) return;
    setState(() => _takingPhoto = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1400,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _error = null;
      });
    } catch (e) {
      debugPrint('Delivery photo failed: $e');
      if (mounted) {
        setState(() => _error = 'Could not open the camera. Try again.');
      }
    } finally {
      if (mounted) setState(() => _takingPhoto = false);
    }
  }

  Future<void> _callCustomer() async {
    if (widget.customerPhone.trim().isEmpty) return;
    final ok = await LaunchActions.call(widget.customerPhone);
    if (!ok && mounted) {
      setState(() => _error = 'Could not open the dialler.');
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_typed.length != codeLength) {
      setState(() => _error = 'Enter all $codeLength characters of the code.');
      _focus.requestFocus();
      return;
    }
    final photo = _photo;
    if (photo == null) {
      setState(() => _error = 'Take the handover photo first.');
      return;
    }

    final auth = context.read<AuthProvider>();
    if (auth.userId.isEmpty) {
      setState(() => _error = 'Sign in again to close this delivery.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await DeliveryVerificationService.submit(
      orderId: widget.orderId,
      code: _typed,
      photo: photo,
    );
    if (!mounted) return;

    switch (result) {
      case DeliveryVerificationResult.completed:
        Navigator.pop(context, true);
        return;
      case DeliveryVerificationResult.wrongCode:
        _attempts++;
        _code.clear();
        setState(() {
          _submitting = false;
          _error = _attempts > 2
              ? 'That code still does not match. Call support before closing '
                    'this delivery.'
              : 'That code does not match. Ask the customer again.';
        });
        _focus.requestFocus();
        return;
      case DeliveryVerificationResult.missingPhoto:
        setState(() {
          _submitting = false;
          _error = 'The photo did not reach the server. Take it again.';
        });
        return;
      case DeliveryVerificationResult.notActive:
        setState(() {
          _submitting = false;
          _error = 'This order is no longer out for delivery.';
        });
        return;
      case DeliveryVerificationResult.failed:
        setState(() {
          _submitting = false;
          _error =
              'Could not complete the delivery. Check your connection and '
              'try again.';
        });
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        centerTitle: true,
        title: const Text(
          'Verify delivery',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _handoffCard(tokens),
          const SizedBox(height: 14),
          _codeCard(tokens),
          const SizedBox(height: 14),
          _photoCard(tokens),
          if (_error != null) ...[
            const SizedBox(height: 14),
            _errorBanner(tokens),
          ],
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: SizedBox(
              height: AppControl.lg,
              child: Pressable(
                child: ElevatedButton.icon(
                  onPressed: _ready && !_submitting ? _submit : null,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Iconsax.shield_tick_copy, size: 20),
                  label: Text(
                    _submitting
                        ? 'Checking the code…'
                        : 'Verify & complete delivery',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shell(AppTokens tokens, {required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: tokens.card,
      borderRadius: AppRadius.card,
      border: Border.all(color: tokens.border),
    ),
    child: child,
  );

  Widget _handoffCard(AppTokens tokens) {
    final earn = widget.fee + widget.tip;
    return _shell(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.lock_1_copy,
                  size: 20,
                  color: tokens.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Customer handover',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      'The customer reads out the $codeLength-character code '
                      'shown on their tracking screen.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.address.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Iconsax.location_copy,
                  size: 16,
                  color: tokens.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.3,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.cashToCollect > 0) ...[
                _pill(
                  tokens,
                  icon: Iconsax.money_3_copy,
                  label: 'Collect ${formatRupees(widget.cashToCollect)}',
                  color: tokens.primary,
                ),
                const SizedBox(width: 8),
              ],
              if (earn > 0)
                _pill(
                  tokens,
                  icon: Iconsax.wallet_3_copy,
                  label: 'You earn ${formatRupees(earn)}',
                  color: tokens.success,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(
    AppTokens tokens, {
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeCard(AppTokens tokens) {
    return _shell(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Delivery code',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Text(
                '${_typed.length}/$codeLength',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _focus.requestFocus(),
            child: Stack(
              children: [
                Row(
                  children: [
                    for (var i = 0; i < codeLength; i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: i == codeLength - 1 ? 0 : 7,
                          ),
                          child: AspectRatio(
                            aspectRatio: 0.84,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: i < _typed.length
                                    ? tokens.primary.withValues(alpha: 0.06)
                                    : tokens.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: i == _typed.length && _focus.hasFocus
                                      ? tokens.primary
                                      : i < _typed.length
                                      ? tokens.primary.withValues(alpha: 0.4)
                                      : tokens.border,
                                  width: i == _typed.length && _focus.hasFocus
                                      ? 1.6
                                      : 1,
                                ),
                              ),
                              child: Text(
                                i < _typed.length ? _typed[i] : '',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.01,
                    child: TextField(
                      controller: _code,
                      focusNode: _focus,
                      autofocus: true,
                      keyboardType: TextInputType.visiblePassword,
                      textCapitalization: TextCapitalization.characters,
                      enableInteractiveSelection: false,
                      showCursor: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[A-Za-z0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(codeLength),
                      ],
                      style: const TextStyle(fontSize: 1),
                      cursorColor: Colors.transparent,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isCollapsed: true,
                        counterText: '',
                      ),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                        setState(() {});
                      },
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Never close a run on a guess — the code is the customer’s proof '
            'that the order reached their hands.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: tokens.textSecondary,
            ),
          ),
          if (widget.customerPhone.trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                child: TextButton.icon(
                  onPressed: _callCustomer,
                  icon: const Icon(Iconsax.call_copy, size: 16),
                  label: const Text(
                    'Call the customer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photoCard(AppTokens tokens) {
    final photo = _photo;
    return _shell(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Handover photo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: tokens.danger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Required',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (photo == null)
            SizedBox(
              height: 46,
              width: double.infinity,
              child: Pressable(
                child: OutlinedButton.icon(
                  onPressed: _takingPhoto
                      ? null
                      : () => _takePhoto(source: ImageSource.camera),
                  icon: _takingPhoto
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Iconsax.camera_copy, size: 18),
                  label: Text(
                    _takingPhoto ? 'Opening camera…' : 'Take the handover photo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                photo,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Pressable(
                    child: OutlinedButton.icon(
                      onPressed: _takingPhoto
                          ? null
                          : () => _takePhoto(source: ImageSource.camera),
                      icon: const Icon(Iconsax.camera_copy, size: 16),
                      label: const Text(
                        'Retake',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Pressable(
                    child: OutlinedButton.icon(
                      onPressed: _takingPhoto
                          ? null
                          : () => _takePhoto(source: ImageSource.gallery),
                      icon: const Icon(Iconsax.gallery_copy, size: 16),
                      label: const Text(
                        'Gallery',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorBanner(AppTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Iconsax.warning_2_copy, size: 18, color: tokens.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error ?? '',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: tokens.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
