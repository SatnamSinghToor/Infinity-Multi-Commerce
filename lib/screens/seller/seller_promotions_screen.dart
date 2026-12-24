// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller promotions screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/firebase_service.dart';
import '../../utils/constants.dart';
import '../../widgets/role_common.dart';

class SellerPromotionsScreen extends StatefulWidget {
  const SellerPromotionsScreen({super.key});
  @override
  State<SellerPromotionsScreen> createState() => _SellerPromotionsScreenState();
}

class _SellerPromotionsScreenState extends State<SellerPromotionsScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _promos = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = context.read<AuthProvider>().userId;
    try {
      final results = await Future.wait([
        FirebaseService.client
            .from('products')
            .select('id,name,price,discount_price')
            .eq('seller_id', uid)
            .eq('is_active', true),
        FirebaseService.client
            .from('seller_promotions')
            .select('id,product_id,discount_percent,is_active,products(name)')
            .eq('seller_id', uid)
            .order('created_at', ascending: false),
      ]);
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(results[0] as List);
        _promos = List<Map<String, dynamic>>.from(results[1] as List);
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _create() async {
    if (_products.isEmpty) return;
    String selected = _products.first['id'] as String;
    final percent = TextEditingController(text: '10');
    final data = await showDialog<(String, int)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, redraw) => AlertDialog(
          title: const Text('Create product offer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected,
                items: [
                  for (final p in _products)
                    DropdownMenuItem(
                      value: p['id'] as String,
                      child: Text(
                        p['name'] as String,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => redraw(() {
                  if (v != null) selected = v;
                }),
              ),
              TextField(
                controller: percent,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Discount percent (1–90)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Cancel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FilledButton(
              onPressed: () {
                final v = int.tryParse(percent.text);
                if (v != null && v >= 1 && v <= 90) {
                  Navigator.pop(ctx, (selected, v));
                }
              },
              child: const Text(
                'Publish offer',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
    percent.dispose();
    if (data == null) return;
    final uid = context.read<AuthProvider>().userId;
    try {
      final previous = _promos
          .where((p) => p['product_id'] == data.$1)
          .toList();
      final old = previous.isEmpty ? null : previous.first;
      if (old == null) {
        await FirebaseService.client.from('seller_promotions').insert({
          'seller_id': uid,
          'product_id': data.$1,
          'discount_percent': data.$2,
        });
      } else {
        await FirebaseService.client
            .from('seller_promotions')
            .update({'discount_percent': data.$2, 'is_active': true})
            .eq('id', old['id']);
      }
      await _load();
    } catch (e) {
      _say('Offer could not be published.');
    }
  }

  Future<void> _end(Map<String, dynamic> promo) async {
    try {
      await FirebaseService.client
          .from('seller_promotions')
          .update({'is_active': false})
          .eq('id', promo['id']);
      await _load();
    } catch (_) {
      _say('Offer could not be ended.');
    }
  }

  void _say(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppConstants.backgroundColor,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _create,
      icon: const Icon(Iconsax.tag_2_copy),
      label: const Text(
        'New offer',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: Column(
      children: [
        RolePageHeader(
          title: 'Promotions',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _create,
                icon: const Icon(Iconsax.add_copy),
                tooltip: 'Create offer',
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadFailed
              ? RoleError(
                  title: "Couldn't load your offers",
                  onRetry: () {
                    setState(() => _loading = true);
                    _load();
                  },
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Offers update the product price customers see. End an offer to restore its previous price.',
                        style: TextStyle(
                          color: AppConstants.textSecondaryColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_promos.isEmpty)
                        const Card(
                          child: ListTile(
                            title: Text('No offers yet'),
                            subtitle: Text(
                              'Create a product discount to feature it in the marketplace.',
                            ),
                          ),
                        ),
                      for (final promo in _promos)
                        Card(
                          child: ListTile(
                            title: Text(
                              (promo['products'] as Map?)?['name'] as String? ??
                                  'Product',
                            ),
                            subtitle: Text(
                              '${promo['discount_percent']}% off · ${promo['is_active'] == true ? 'Live' : 'Ended'}',
                            ),
                            trailing: promo['is_active'] == true
                                ? TextButton(
                                    onPressed: () => _end(promo),
                                    child: const Text(
                                      'End',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  )
                                : const Icon(Iconsax.tick_circle_copy),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}
