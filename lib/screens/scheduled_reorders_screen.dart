// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for scheduled reorders screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../services/supabase_service.dart';
import '../services/push_service.dart';

class ScheduledReordersScreen extends StatefulWidget {
  const ScheduledReordersScreen({super.key});
  @override
  State<ScheduledReordersScreen> createState() =>
      _ScheduledReordersScreenState();
}

class _ScheduledReordersScreenState extends State<ScheduledReordersScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _working = false;
  String? get _uid => SupabaseService.client.auth.currentUser?.id;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final result = await SupabaseService.client
          .from('reorder_schedules')
          .select('id, label, items, frequency, next_run_at, enabled')
          .eq('user_id', uid)
          .order('next_run_at');
      if (mounted) {
        setState(() {
          _rows = List<Map<String, dynamic>>.from(result);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      debugPrint('Scheduled reorder load failed: $e');
    }
  }

  Future<void> _create() async {
    final cart = context.read<CartProvider>();
    if (cart.items.isEmpty || _uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add items to your cart first.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Remind me to reorder',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final item in [
              ('Weekly', 'weekly'),
              ('Every 2 weeks', 'biweekly'),
              ('Monthly', 'monthly'),
            ])
              ListTile(
                title: Text(item.$1),
                onTap: () => Navigator.pop(context, item.$2),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    final now = DateTime.now();
    final next = switch (choice) {
      'weekly' => now.add(const Duration(days: 7)),
      'biweekly' => now.add(const Duration(days: 14)),
      _ => DateTime(now.year, now.month + 1, now.day, now.hour, now.minute),
    };
    setState(() => _working = true);
    try {
      final created = await SupabaseService.client
          .from('reorder_schedules')
          .insert({
            'user_id': _uid,
            'label': 'Cart reorder',
            'items': [
              for (final item in cart.items)
                {'product_id': item.product.id, 'quantity': item.quantity},
            ],
            'frequency': choice,
            'next_run_at': next.toUtc().toIso8601String(),
          })
          .select('id')
          .single();
      await PushService.scheduleReorderReminder(
        scheduleId: created['id'] as String,
        label: 'cart reorder',
        at: next,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save reminder: $e',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restore(Map<String, dynamic> row) async {
    final products = context.read<ProductProvider>();
    final cart = context.read<CartProvider>();
    final rawItems = row['items'];
    if (rawItems is! List) return;
    var added = 0;
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final product = products.getProductById(
        raw['product_id'] as String? ?? '',
      );
      if (product == null || !product.isAvailable) continue;
      final quantity = (raw['quantity'] as num?)?.toInt() ?? 1;
      for (var i = 0; i < quantity && cart.canAddMore(product); i++) {
        if (cart.addToCart(product)) added++;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? 'Saved items are unavailable right now.'
                : '$added item(s) added. Review your cart to continue.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    final frequency = row['frequency'] as String? ?? 'weekly';
    final current =
        DateTime.tryParse(row['next_run_at'] as String? ?? '')?.toLocal() ??
        DateTime.now();
    if (current.isAfter(DateTime.now())) return;
    var next = current;
    do {
      next = switch (frequency) {
        'weekly' => next.add(const Duration(days: 7)),
        'biweekly' => next.add(const Duration(days: 14)),
        _ => DateTime(
          next.year,
          next.month + 1,
          next.day,
          next.hour,
          next.minute,
        ),
      };
    } while (!next.isAfter(DateTime.now()));
    try {
      await SupabaseService.client
          .from('reorder_schedules')
          .update({'next_run_at': next.toUtc().toIso8601String()})
          .eq('id', row['id']);
      await PushService.scheduleReorderReminder(
        scheduleId: row['id'] as String,
        label: row['label'] as String? ?? 'cart reorder',
        at: next,
      );
      await _load();
    } catch (e) {
      debugPrint('Scheduled reorder advance failed: $e');
    }
  }

  Future<void> _toggle(Map<String, dynamic> row) async {
    final enabled = !(row['enabled'] as bool? ?? true);
    await SupabaseService.client
        .from('reorder_schedules')
        .update({'enabled': enabled})
        .eq('id', row['id']);
    if (enabled) {
      final at = DateTime.tryParse(row['next_run_at'] as String? ?? '');
      if (at != null) {
        await PushService.scheduleReorderReminder(
          scheduleId: row['id'] as String,
          label: row['label'] as String? ?? 'cart reorder',
          at: at,
        );
      }
    } else {
      await PushService.cancelReorderReminder(row['id'] as String);
    }
    await _load();
  }

  Future<void> _delete(String id) async {
    await PushService.cancelReorderReminder(id);
    await SupabaseService.client
        .from('reorder_schedules')
        .delete()
        .eq('id', id);
    await _load();
  }

  String _date(Object? value) {
    final at = DateTime.tryParse(value as String? ?? '')?.toLocal();
    if (at == null) return 'Date unavailable';
    return 'Next reminder: ${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}/${at.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Scheduled reorders',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _working ? null : _create,
      icon: const Icon(Iconsax.alarm_copy),
      label: const Text(
        'Schedule current cart',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _rows.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'Save a weekly or monthly reminder for your current cart. We will never place or charge an order automatically.',
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Reminders restore saved products to your cart. Check availability and confirm checkout yourself.',
                  ),
                ),
              ),
              for (final row in _rows)
                Card(
                  margin: const EdgeInsets.only(top: 10),
                  child: ListTile(
                    leading: Icon(
                      row['enabled'] == true
                          ? Iconsax.notification_bing_copy
                          : Iconsax.notification_copy,
                    ),
                    title: Text(row['label'] as String? ?? 'Scheduled reorder'),
                    subtitle: Text(
                      '${row['frequency']} · ${_date(row['next_run_at'])}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'restore') _restore(row);
                        if (v == 'toggle') _toggle(row);
                        if (v == 'delete') _delete(row['id'] as String);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'restore',
                          child: Text('Add items to cart'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            row['enabled'] == true
                                ? 'Pause reminder'
                                : 'Resume reminder',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}
