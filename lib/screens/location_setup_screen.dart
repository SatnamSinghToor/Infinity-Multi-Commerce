// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19 | Description: SnapBuy-style delivery location onboarding.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/auth_provider.dart';
import '../services/device_location_service.dart';
import '../services/geocoding_service.dart';
import '../utils/constants.dart';
import '../utils/tokens.dart';
import '../widgets/pressable.dart';

class LocationSetupScreen extends StatefulWidget {
  final VoidCallback onDone;

  const LocationSetupScreen({super.key, required this.onDone});

  static const _prefsKey = 'location_setup_seen_v1';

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
      debugPrint('Saving location setup state failed: $e');
    }
  }

  @override
  State<LocationSetupScreen> createState() => _LocationSetupScreenState();
}

class _ZoneOption {
  final String label;
  final String address;
  final double lat;
  final double lng;

  const _ZoneOption(this.label, this.address, this.lat, this.lng);
}

const _zones = [
  _ZoneOption(
    'Mumbai — 10 minute zone',
    '90 Feet Road, Mohli Village, Asalpha, Mumbai, Maharashtra 400072',
    19.0728,
    72.8826,
  ),
  _ZoneOption(
    'Mumbai — 30 minute zone',
    'Bandra West, Mumbai, Maharashtra 400050',
    19.0596,
    72.8295,
  ),
  _ZoneOption(
    'Pune — 30 minute zone',
    'Koregaon Park, Pune, Maharashtra 411001',
    18.5362,
    73.8940,
  ),
];

class _LocationSetupScreenState extends State<LocationSetupScreen> {
  bool _locating = false;
  bool _saving = false;
  String _country = 'India';
  _ZoneOption? _zone;

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
  }

  Future<void> _finishWith(String address, {double? lat, double? lng}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    await auth.setDeliveryLocation(address, lat: lat, lng: lng, label: 'Home');
    await LocationSetupScreen.markSeen();
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onDone();
  }

  Future<void> _useGps() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final position = await DeviceLocationService.current();
      final place = await GeocodingService.reverse(
        position.latitude,
        position.longitude,
      );
      final address = (place?.address.isNotEmpty ?? false)
          ? place!.address
          : 'Current location (${position.latitude.toStringAsFixed(4)}, '
                '${position.longitude.toStringAsFixed(4)})';
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      await auth.setDeliveryLocation(
        address,
        lat: position.latitude,
        lng: position.longitude,
      );
      await LocationSetupScreen.markSeen();
      if (!mounted) return;
      setState(() => _locating = false);
      widget.onDone();
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      _toast(e.message);
      await _searchManually();
    } catch (_) {
      if (!mounted) return;
      setState(() => _locating = false);
      await _searchManually();
    }
  }

  Future<void> _searchManually() async {
    final controller = TextEditingController();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            20 + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE2E8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Search delivery location',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: 'Area, street, landmark or pincode',
                  prefixIcon: const Icon(Iconsax.search_normal_1_copy, size: 20),
                  fillColor: const Color(0xFFF5F7FB),
                ),
                onSubmitted: (value) {
                  if (value.trim().isNotEmpty) {
                    Navigator.pop(sheetContext, value.trim());
                  }
                },
              ),
              const SizedBox(height: 14),
              Text(
                'Popular locations',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final z in _zones)
                    ActionChip(
                      label: Text(
                        z.label.split(' — ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => Navigator.pop(sheetContext, z.address),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    final text = controller.text.trim();
                    if (text.isNotEmpty) Navigator.pop(sheetContext, text);
                  },
                  child: const Text(
                    'Use this address',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (picked == null || picked.isEmpty) return;
    await _finishWith(picked);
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
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: _MapIllustration()),
                    const SizedBox(height: 22),
                    Text(
                      'Where should we deliver?',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Share your location so we can show products and offers near you.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        height: 1.45,
                        color: AppConstants.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _primaryButton(),
                    const SizedBox(height: 10),
                    _outlineButton(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'or',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppConstants.textSecondaryColor,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _locationNote(),
                    const SizedBox(height: 16),
                    _fieldLabel('Country'),
                    const SizedBox(height: 6),
                    _dropdown<String>(
                      value: _country,
                      items: const ['India'],
                      labelOf: (v) => v,
                      onChanged: (v) => setState(() => _country = v ?? 'India'),
                    ),
                    const SizedBox(height: 14),
                    _fieldLabel('Delivery Zone'),
                    const SizedBox(height: 6),
                    _dropdown<_ZoneOption>(
                      value: _zone,
                      items: _zones,
                      hint: 'Select your zone to continue',
                      labelOf: (v) => v.label,
                      onChanged: (v) => setState(() => _zone = v),
                    ),
                    if (_zone != null) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _saving
                              ? null
                              : () => _finishWith(
                                  _zone!.address,
                                  lat: _zone!.lat,
                                  lng: _zone!.lng,
                                ),
                          child: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Continue in ${_zone!.label.split(' — ').first}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                top: 6,
                right: 18,
                child: Pressable(
                  child: GestureDetector(
                    onTap: () async {
                      await LocationSetupScreen.markSeen();
                      if (mounted) widget.onDone();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: const Color(0xFFE4E8E4)),
                      ),
                      child: Text(
                        'Skip',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppConstants.textPrimaryColor,
      ),
    );
  }

  Widget _primaryButton() {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _locating ? null : _useGps,
        icon: _locating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Iconsax.gps_copy, size: 19, color: Colors.white),
        label: const Text(
          'Set Delivery Location',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _outlineButton() {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _searchManually,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppConstants.primaryColor,
          side: const BorderSide(color: AppConstants.primaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Iconsax.search_normal_1_copy, size: 19),
        label: const Text(
          'Search location manually',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _locationNote() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: const BoxDecoration(
            color: Color(0xFFE7F5E7),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Iconsax.location_copy,
            size: 18,
            color: AppConstants.primaryColor,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'We currently deliver to select locations',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimaryColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Choose your country and zone below to check availability.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  height: 1.4,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dropdown<T>({
    required T? value,
    required List<T> items,
    required String Function(T) labelOf,
    required ValueChanged<T?> onChanged,
    String? hint,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4E8E4)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: hint == null
              ? null
              : Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    color: const Color(0xFF9AA3AE),
                  ),
                ),
          icon: const Icon(
            Iconsax.arrow_down_1_copy,
            size: 18,
            color: AppConstants.textSecondaryColor,
          ),
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppConstants.textPrimaryColor,
          ),
          items: [
            for (final item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(
                  labelOf(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _MapIllustration extends StatelessWidget {
  const _MapIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      height: 166,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 148,
            height: 148,
            decoration: const BoxDecoration(
              color: Color(0xFFE7F3E4),
              shape: BoxShape.circle,
            ),
          ),
          const CustomPaint(
            size: Size(196, 166),
            painter: _MapSketchPainter(),
          ),
          Positioned(
            top: 22,
            left: 58,
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Iconsax.location_copy,
                color: AppConstants.primaryColor,
                size: 28,
              ),
            ),
          ),
          Positioned(
            right: 36,
            bottom: 56,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Iconsax.home_2_copy,
                size: 20,
                color: AppConstants.textPrimaryColor,
              ),
            ),
          ),
          Positioned(
            left: 28,
            bottom: 48,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Iconsax.shopping_bag_copy,
                size: 20,
                color: AppConstants.primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapSketchPainter extends CustomPainter {
  const _MapSketchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = const Color(0xFF8C9AA3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final thin = Paint()
      ..color = const Color(0xFFB8C3CA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final p1 = Path()
      ..moveTo(42, 146)
      ..cubicTo(70, 124, 92, 138, 104, 108)
      ..cubicTo(116, 80, 142, 82, 154, 56);
    canvas.drawPath(p1, road);

    final p2 = Path()
      ..moveTo(58, 34)
      ..quadraticBezierTo(88, 48, 82, 76)
      ..quadraticBezierTo(76, 104, 102, 120);
    canvas.drawPath(p2, thin);

    final p3 = Path()
      ..moveTo(168, 72)
      ..quadraticBezierTo(146, 94, 162, 122)
      ..lineTo(172, 146);
    canvas.drawPath(p3, thin);

    final dot = Paint()..color = const Color(0xFF0E9F18);
    for (final o in const [Offset(52, 118), Offset(148, 38), Offset(170, 100)]) {
      canvas.drawCircle(o, 3.2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
