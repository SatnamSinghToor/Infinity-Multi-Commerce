// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: The first-run screen that asks a customer where their orders should go.

import 'package:geolocator/geolocator.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/device_location_service.dart';
import '../services/geocoding_service.dart';
import '../utils/constants.dart';
import '../utils/tokens.dart';
import '../widgets/pressable.dart';
import 'seller/store_location_picker_screen.dart';

class SetDeliveryLocationScreen extends StatefulWidget {
  final VoidCallback onDone;

  const SetDeliveryLocationScreen({super.key, required this.onDone});

  @override
  State<SetDeliveryLocationScreen> createState() =>
      _SetDeliveryLocationScreenState();
}

class _SetDeliveryLocationScreenState extends State<SetDeliveryLocationScreen> {
  bool _busy = false;
  String? _error;
  bool _canOpenSettings = false;

  Future<void> _detect() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthProvider>();
    setState(() {
      _busy = true;
      _error = null;
      _canOpenSettings = false;
    });
    try {
      final position = await DeviceLocationService.current();
      final place = await GeocodingService.reverse(
        position.latitude,
        position.longitude,
      );
      final address = (place != null && place.address.isNotEmpty)
          ? place.address
          : l10n.addressCurrentFallback(
              '${position.latitude.toStringAsFixed(4)}, '
              '${position.longitude.toStringAsFixed(4)}',
            );
      final saved = await auth.setDeliveryLocation(
        address,
        lat: position.latitude,
        lng: position.longitude,
      );
      if (!mounted) return;
      if (saved) {
        widget.onDone();
      } else {
        setState(() => _error = l10n.addressSaveFailed);
      }
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _canOpenSettings = e.canOpenSettings;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickOnMap() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthProvider>();
    final result = await Navigator.push<StoreLocationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => StoreLocationPickerScreen(
          initial: null,
          title: l10n.addressPickTitle,
          searchHint: l10n.addressPickHint,
          confirmLabel: l10n.addressDeliverHere,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final address = result.address.isNotEmpty
        ? result.address
        : l10n.addressPinnedFallback(
            '${result.lat.toStringAsFixed(4)}, '
            '${result.lng.toStringAsFixed(4)}',
          );
    final saved = await auth.setDeliveryLocation(
      address,
      lat: result.lat,
      lng: result.lng,
      label: 'Other',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      widget.onDone();
    } else {
      setState(() => _error = l10n.addressSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          children: [
            Center(
              child: Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.routing_2_copy,
                  size: 56,
                  color: tokens.primary,
                ),
              ),
            ),
            const SizedBox(height: 26),
            Text(
              'Set your delivery location',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.25,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'We show the stores, prices and delivery windows that actually '
              'reach your door today. You can change this any time from the '
              'home header.',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: AppControl.lg,
              child: Pressable(
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _detect,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Iconsax.gps_copy, size: 20),
                  label: Text(
                    _busy ? 'Finding you…' : 'Detect my location',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: AppControl.lg,
              child: Pressable(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickOnMap,
                  icon: const Icon(Iconsax.location_copy, size: 20),
                  label: Text(
                    l10n.addressChooseMap,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: tokens.danger.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Iconsax.warning_2_copy,
                      size: 18,
                      color: tokens.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _error ?? '',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: tokens.danger,
                            ),
                          ),
                          if (_canOpenSettings)
                            TextButton(
                              onPressed: Geolocator.openAppSettings,
                              child: Text(
                                l10n.addressSettings,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            _promise(
              tokens,
              icon: Iconsax.truck_fast_copy,
              title: 'Same-day delivery',
              body: 'Only stores that can reach you today are shown.',
            ),
            const SizedBox(height: 12),
            _promise(
              tokens,
              icon: Iconsax.location_tick_copy,
              title: 'Keeps ETA honest',
              body: 'Your pin decides the delivery fee and the time window.',
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: _busy ? null : widget.onDone,
              child: const Text(
                'Skip for now',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _promise(
    AppTokens tokens, {
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: tokens.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              Text(
                body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
