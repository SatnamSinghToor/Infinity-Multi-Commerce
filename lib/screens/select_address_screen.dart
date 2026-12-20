// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Full-screen address chooser used before checkout, with a confirmation step.

import 'package:geolocator/geolocator.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/address.dart';
import '../providers/auth_provider.dart';
import '../services/device_location_service.dart';
import '../services/geocoding_service.dart';
import '../utils/constants.dart';
import '../utils/tokens.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/pressable.dart';
import '../widgets/role_common.dart';
import 'address_form_screen.dart';
import 'seller/store_location_picker_screen.dart';

class SelectAddressScreen extends StatefulWidget {
  final String? current;

  const SelectAddressScreen({super.key, this.current});

  @override
  State<SelectAddressScreen> createState() => _SelectAddressScreenState();
}

class _SelectAddressScreenState extends State<SelectAddressScreen> {
  Address? _applied;
  String? _busy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.addresses.isEmpty) auth.loadAddresses();
    });
  }

  void _choose(Address address) {
    if (_busy != null) return;
    setState(() => _applied = address);
  }

  Future<void> _confirm() async {
    final applied = _applied;
    if (applied == null) return;
    final auth = context.read<AuthProvider>();
    final l10n = AppLocalizations.of(context);
    if (applied.id.isNotEmpty) {
      setState(() => _busy = applied.id);
      final ok = await auth.setDefaultAddress(applied.id);
      if (!mounted) return;
      setState(() => _busy = null);
      if (!ok) {
        roleSay(context, l10n.addressChangeFailed);
        return;
      }
    }
    if (mounted) Navigator.pop(context, applied);
  }

  Future<void> _applyAddress({
    required String text,
    required double lat,
    required double lng,
    required String label,
  }) async {
    final auth = context.read<AuthProvider>();
    final l10n = AppLocalizations.of(context);
    final saved = await auth.setDeliveryLocation(
      text,
      lat: lat,
      lng: lng,
      label: label,
    );
    if (!mounted) return;
    if (!saved) {
      setState(() => _busy = null);
      roleSay(context, l10n.addressSaveFailed);
      return;
    }
    final matches = auth.addresses.where((a) => a.label == label).toList();
    setState(() {
      _busy = null;
      _applied = matches.isNotEmpty
          ? matches.first
          : Address(
              id: '',
              label: label,
              fullAddress: text,
              lat: lat,
              lng: lng,
              isDefault: true,
            );
    });
  }

  Future<void> _useCurrent() async {
    if (_busy != null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = 'gps');
    try {
      final position = await DeviceLocationService.current();
      final place = await GeocodingService.reverse(
        position.latitude,
        position.longitude,
      );
      final text = (place != null && place.address.isNotEmpty)
          ? place.address
          : l10n.addressCurrentFallback(
              '${position.latitude.toStringAsFixed(4)}, '
              '${position.longitude.toStringAsFixed(4)}',
            );
      await _applyAddress(
        text: text,
        lat: position.latitude,
        lng: position.longitude,
        label: 'Current location',
      );
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() => _busy = null);
      roleSay(context, e.message);
      if (e.canOpenSettings) {
        await Geolocator.openAppSettings();
      }
    } catch (e) {
      debugPrint('Current location failed: $e');
      if (!mounted) return;
      setState(() => _busy = null);
      roleSay(context, l10n.addressSaveFailed);
    }
  }

  Future<void> _pickOnMap() async {
    if (_busy != null) return;
    final l10n = AppLocalizations.of(context);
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
    setState(() => _busy = 'map');
    final text = result.address.isNotEmpty
        ? result.address
        : l10n.addressPinnedFallback(
            '${result.lat.toStringAsFixed(4)}, '
            '${result.lng.toStringAsFixed(4)}',
          );
    await _applyAddress(
      text: text,
      lat: result.lat,
      lng: result.lng,
      label: 'Other',
    );
  }

  Future<void> _addNew() async {
    if (_busy != null) return;
    setState(() => _busy = 'new');
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddressFormScreen()),
    );
    if (!mounted) return;
    if (added != true) {
      setState(() => _busy = null);
      return;
    }
    final auth = context.read<AuthProvider>();
    await auth.loadAddresses();
    if (!mounted) return;
    final applied =
        auth.getDefaultAddress() ??
        (auth.addresses.isNotEmpty ? auth.addresses.first : null);
    setState(() {
      _busy = null;
      _applied = applied;
    });
  }

  String _labelText(AppLocalizations l10n, String code) {
    switch (code) {
      case 'Home':
        return l10n.addressLabelHome;
      case 'Work':
        return l10n.addressLabelWork;
      case 'Current location':
        return l10n.addressLabelCurrent;
      default:
        return l10n.addressLabelOther;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final auth = context.watch<AuthProvider>();
    final applied = _applied;
    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        centerTitle: true,
        title: Text(
          applied == null ? 'Select address' : 'Address applied',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: applied == null
          ? _chooser(tokens, l10n, auth)
          : _confirmation(tokens, l10n, applied),
    );
  }

  Widget _chooser(
    AppTokens tokens,
    AppLocalizations l10n,
    AuthProvider auth,
  ) {
    final saved = auth.addresses;
    final current = widget.current?.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (current != null && current.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.primary.withValues(alpha: 0.06),
              borderRadius: AppRadius.card,
              border: Border.all(color: tokens.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Iconsax.location_copy, size: 18, color: tokens.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delivering to',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: tokens.primary,
                        ),
                      ),
                      Text(
                        current,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        _tile(
          tokens,
          icon: Iconsax.gps_copy,
          title: l10n.addressUseCurrent,
          subtitle: l10n.addressFindWhere,
          busy: _busy == 'gps',
          onTap: _useCurrent,
        ),
        _tile(
          tokens,
          icon: Iconsax.location_copy,
          title: l10n.addressChooseMap,
          subtitle: l10n.addressDragPin,
          busy: _busy == 'map',
          onTap: _pickOnMap,
        ),
        _tile(
          tokens,
          icon: Iconsax.add_copy,
          title: l10n.addressAddManually,
          subtitle: l10n.addressTypeFull,
          busy: _busy == 'new',
          onTap: _addNew,
        ),
        if (saved.isEmpty) ...[
          const SizedBox(height: 22),
          Center(
            child: Text(
              'No saved addresses yet — add one so checkout is one tap.',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: tokens.textSecondary,
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 18),
          Text(
            l10n.addressSavedHeading,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final address in saved)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _choose(address),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: tokens.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color:
                          address.fullAddress.trim() == current
                          ? tokens.primary
                          : tokens.border,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: tokens.surfaceAlt,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          address.label == 'Work'
                              ? Iconsax.briefcase_copy
                              : Iconsax.home_2_copy,
                          size: 17,
                          color: tokens.primary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _labelText(l10n, address.label),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ),
                                if (address.isDefault)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tokens.primary.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    child: Text(
                                      'Default',
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              address.fullAddress,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.3,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _busy == address.id
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              address.fullAddress.trim() == current
                                  ? Iconsax.tick_circle_copy
                                  : Iconsax.arrow_right_3_copy,
                              size: 18,
                              color: address.fullAddress.trim() == current
                                  ? tokens.success
                                  : tokens.textSecondary,
                            ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _tile(
    AppTokens tokens, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool busy,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        child: OutlinedButton(
          onPressed: _busy != null ? null : onTap,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            alignment: Alignment.centerLeft,
            backgroundColor: tokens.card,
            foregroundColor: tokens.textPrimary,
            side: BorderSide(color: tokens.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: busy
                    ? const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Icon(icon, size: 17, color: tokens.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Iconsax.arrow_right_3_copy,
                size: 16,
                color: tokens.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _confirmation(
    AppTokens tokens,
    AppLocalizations l10n,
    Address address,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: tokens.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Iconsax.tick_circle_copy,
              size: 38,
              color: tokens.success,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Address applied',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Every store on the next screens can reach this pin.',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.35,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: AppRadius.card,
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    address.label == 'Work'
                        ? Iconsax.briefcase_copy
                        : Iconsax.home_2_copy,
                    size: 18,
                    color: tokens.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _labelText(l10n, address.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                address.fullAddress,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: tokens.textPrimary,
                ),
              ),
              if (address.fullName.trim().isNotEmpty ||
                  address.phone.trim().isNotEmpty) ...[
                Divider(color: tokens.border, height: 22),
                Text(
                  [
                    address.fullName.trim(),
                    address.phone.trim(),
                  ].where((part) => part.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: AppControl.lg,
          child: Pressable(
            child: ElevatedButton(
              onPressed: _busy == null ? _confirm : null,
              child: const Text(
                'Confirm address',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => setState(() => _applied = null),
          child: const Text(
            'Change address',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
