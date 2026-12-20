// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin modules hub screen.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../utils/constants.dart';
import '../../widgets/gradient_app_bar.dart';
import 'admin_banners_screen.dart';
import 'admin_bg_removal_screen.dart';
import 'admin_categories_screen.dart';
import 'admin_moderation_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_payouts_screen.dart';
import 'admin_reliability_screen.dart';
import 'admin_return_requests_screen.dart';
import 'admin_risk_alerts_screen.dart';
import 'admin_sponsored_slots_screen.dart';
import 'admin_support_screen.dart';
import 'admin_users_screen.dart';

class _AdminModuleSpec {
  final int number;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<String> standardFeatures;
  final List<String> differentiators;
  final Widget Function()? screenBuilder;

  const _AdminModuleSpec({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.standardFeatures,
    required this.differentiators,
    this.screenBuilder,
  });
}

class AdminModulesHubScreen extends StatefulWidget {
  const AdminModulesHubScreen({super.key});

  @override
  State<AdminModulesHubScreen> createState() => _AdminModulesHubScreenState();
}

class _AdminModulesHubScreenState extends State<AdminModulesHubScreen> {
  String _query = '';

  static final List<_AdminModuleSpec> _modules = [
    _AdminModuleSpec(
      number: 1,
      title: 'Dashboard Overview',
      subtitle: 'Live orders, revenue, profit ticker & AI briefing',
      icon: Iconsax.chart_21_copy,
      color: const Color(0xFF2563EB),
      standardFeatures: const [
        'Today\'s total orders, revenue, active users, riders & vendors',
        'Live order counts (pending, accepted, preparing, out, delivered, cancelled)',
        'Sales graph (daily / weekly / monthly)',
        'Top-selling products, top vendors, top riders',
        'Quick alerts for pending approvals',
        'Recent orders and recent complaints',
      ],
      differentiators: const [
        'AI daily briefing: yesterday summary & today priorities',
        'Ask-anything box answered with a live chart',
        'Live city heatmap (demand vs rider supply) with time-slider replay',
        'Real-time profit/loss ticker',
      ],
    ),
    _AdminModuleSpec(
      number: 2,
      title: 'User (Buyer) Management',
      subtitle: 'Customer 360°, trust score & churn win-back',
      icon: Iconsax.people_copy,
      color: const Color(0xFF7C3AED),
      screenBuilder: () => const AdminUsersScreen(),
      standardFeatures: const [
        'User list, search & filters',
        'Profile, addresses & order history',
        'Block / unblock / delete account',
        'Wallet balance and transactions',
        'Referral and loyalty points',
      ],
      differentiators: const [
        'Customer 360° view with segment tags (loyal, at-risk, new, high spender)',
        'Churn prediction & auto win-back coupons',
        'Trust score (0-100) with COD auto-disabled for risky users',
        'Multiple-account and coupon-abuse detection',
      ],
    ),
    _AdminModuleSpec(
      number: 3,
      title: 'Vendor Management',
      subtitle: 'KYC, commissions, health score & Support Local',
      icon: Iconsax.shop_copy,
      color: const Color(0xFF059669),
      screenBuilder: () => const AdminReliabilityScreen(),
      standardFeatures: const [
        'Registration requests: approve / reject',
        'KYC verification (GST, FSSAI, PAN, bank details)',
        'Profile, shop timings & service area',
        'Commission rate (global or per vendor)',
        'Suspend / block vendor & payout history',
        'Performance (rating, cancellation rate, order count)',
      ],
      differentiators: const [
        'Vendor Health Score driving search ranking',
        'Auto-warning, auto-pause & auto-suspend rules',
        'Actionable improvement tips in vendor dashboard',
        '"Support Local" badge & visibility boost',
      ],
    ),
    _AdminModuleSpec(
      number: 4,
      title: 'Rider / Delivery Partner',
      subtitle: 'Auto-dispatch, batching, gamification & COD',
      icon: Iconsax.truck_fast_copy,
      color: const Color(0xFFD97706),
      standardFeatures: const [
        'Registration approve / reject & document verification',
        'Live rider location map & online/offline status',
        'Order assignment (manual + auto)',
        'Earnings, incentives, bonus & COD cash settlement',
        'Performance (delivery time, rating)',
      ],
      differentiators: const [
        'Smart auto-dispatch (distance, rating, load, vehicle, order value)',
        'Batch delivery (2-3 orders on same route)',
        'Gamification: levels, streaks, leaderboard & live targets',
        'Instant same-day payout',
        'GPS-spoofing & fatigue alerts',
      ],
    ),
    _AdminModuleSpec(
      number: 5,
      title: 'Order Management',
      subtitle: 'Order Replay, root-cause tagging & per-order P&L',
      icon: Iconsax.receipt_item_copy,
      color: const Color(0xFFDC2626),
      screenBuilder: () => const AdminOrdersScreen(),
      standardFeatures: const [
        'Order list with status, date, vendor, rider & payment filters',
        'Order details, timeline & live tracking',
        'Cancel, reassign rider, manual status change & refunds',
        'Generate / download invoice',
        'Failed & disputed orders queue',
      ],
      differentiators: const [
        'Order Replay: full timeline of placement, route & stops',
        'Automatic root-cause tagging for late orders',
        'One-click evidence pack for disputes',
        'Per-order profit/loss & vendor packing photo proof',
      ],
    ),
    _AdminModuleSpec(
      number: 6,
      title: 'Product & Catalog',
      subtitle: 'Categories, brands, ML Kit BG removal & stock sync',
      icon: Iconsax.box_copy,
      color: const Color(0xFF0891B2),
      screenBuilder: () => const AdminCategoriesScreen(),
      standardFeatures: const [
        'Category, sub-category & brand management',
        'Product approval for vendor-added items',
        'Edit, enable/disable, stock monitor, units & variants',
        'Bulk upload (CSV/Excel) & review moderation',
      ],
      differentiators: const [
        'Live stock sync with auto-hide on low stock',
        'Substitute suggestions when out of stock',
        'Expiry & dead-stock alerts with auto flash sale',
        'Surplus stock sharing & duplicate/price-error detection',
      ],
    ),
    _AdminModuleSpec(
      number: 7,
      title: 'Payment & Finance',
      subtitle: 'Gateways, payouts, GST reports & coupon ROI',
      icon: Iconsax.wallet_3_copy,
      color: const Color(0xFF4F46E5),
      screenBuilder: () => const AdminPayoutsScreen(),
      standardFeatures: const [
        'Gateway settings (Razorpay, UPI, COD)',
        'Transaction list & vendor/rider payouts',
        'Commission report, platform earnings & GST reports',
        'Refund, wallet & withdrawal request approval',
      ],
      differentiators: const [
        'Coupon ROI: spend vs extra sales generated',
        'Break-even tracker per zone',
        'COD cash-gap alerts per rider',
        'Payment gateway uptime monitor with auto-fallback',
      ],
    ),
    _AdminModuleSpec(
      number: 8,
      title: 'Delivery & Zone Settings',
      subtitle: 'Society/mohalla zones & dynamic pricing rules',
      icon: Iconsax.location_copy,
      color: const Color(0xFF16A34A),
      standardFeatures: const [
        'Service areas/zones (pincode or map-based)',
        'Delivery charges, minimum order & surge/peak charges',
        'Delivery time slots',
      ],
      differentiators: const [
        'Society / mohalla-level zones, not just pincodes',
        'Dynamic delivery fee (rain, rush hour, rider shortage)',
        'Visual no-code pricing rule builder per zone',
        'Society group-buy slots & special delivery windows',
      ],
    ),
    _AdminModuleSpec(
      number: 9,
      title: 'Marketing & Promotions',
      subtitle: 'Banners, coupons & win-back campaigns',
      icon: Iconsax.discount_shape_copy,
      color: const Color(0xFFDB2777),
      screenBuilder: () => const AdminBannersScreen(),
      standardFeatures: const [
        'Coupons, promo codes & cashback offers',
        'Home slider & category banners',
        'Flash sales / deals of the day',
        'Push, SMS, email campaigns & referral settings',
      ],
      differentiators: const [
        'Auto win-back campaigns triggered by churn prediction',
        'Personalised home screen controls per segment',
        'Slow-hour auto discounts',
      ],
    ),
    _AdminModuleSpec(
      number: 10,
      title: 'Support & Complaints',
      subtitle: 'Tickets, AI resolution & Punjabi/Hindi/English',
      icon: Iconsax.message_question_copy,
      color: const Color(0xFF9333EA),
      screenBuilder: () => const AdminSupportScreen(),
      standardFeatures: const [
        'Customer, vendor & rider tickets',
        'Live chat / chatbot & dispute resolution',
        'Rating and review management',
      ],
      differentiators: const [
        'AI-suggested resolution using Order Replay data',
        'Auto-compensation rules (late order -> wallet credit)',
        'Punjabi / Hindi / English voice and chat support',
      ],
    ),
    _AdminModuleSpec(
      number: 11,
      title: 'Notifications',
      subtitle: 'Templates, broadcasts & WhatsApp admin alerts',
      icon: Iconsax.notification_bing_copy,
      color: const Color(0xFFEA580C),
      screenBuilder: () => const AdminRiskAlertsScreen(),
      standardFeatures: const [
        'Push, SMS, WhatsApp & email templates',
        'Order status notification settings',
        'Broadcast to buyers, vendors & riders',
      ],
      differentiators: const [
        'Admin alerts & commands over WhatsApp',
        'Anomaly alerts (cancellation spike, payment failures)',
        'Heat-zone push to riders with incentive',
      ],
    ),
    _AdminModuleSpec(
      number: 12,
      title: 'Reports & Analytics',
      subtitle: 'Demand forecasting, zone P&L & PDF/CSV export',
      icon: Iconsax.graph_copy,
      color: const Color(0xFF0284C7),
      standardFeatures: const [
        'Sales, order & revenue reports',
        'Vendor, rider & product-wise reports',
        'Customer growth, retention, churn & refund reports',
        'Export to PDF / Excel / CSV',
      ],
      differentiators: const [
        'Demand forecasting by area and time slot',
        'Profit report by zone, vendor & coupon',
        'Social impact, wastage & carbon-footprint reports',
      ],
    ),
    _AdminModuleSpec(
      number: 13,
      title: 'Content / CMS',
      subtitle: 'Policies, force update, splash & i18n',
      icon: Iconsax.document_text_copy,
      color: const Color(0xFF65A30D),
      standardFeatures: const [
        'Terms, Privacy Policy, About, FAQ & Refund policy',
        'App version control (force update)',
        'Splash / onboarding screens',
      ],
      differentiators: const [
        'Multi-language content editor (Punjabi, Hindi, English)',
      ],
    ),
    _AdminModuleSpec(
      number: 14,
      title: 'Roles & Permissions',
      subtitle: 'Sub-admins, 2FA & tamper-proof audit logs',
      icon: Iconsax.shield_tick_copy,
      color: const Color(0xFF475569),
      screenBuilder: () => const AdminModerationScreen(),
      standardFeatures: const [
        'Sub-admin / staff accounts',
        'Role-based access (finance, support, operations)',
        'Activity logs, login history & 2FA',
      ],
      differentiators: const [
        'Tamper-proof audit log of every admin action',
        'Suspicious admin-activity alerts',
        'Per-zone admin access',
      ],
    ),
    _AdminModuleSpec(
      number: 15,
      title: 'App & System Settings',
      subtitle: 'Health monitor, rollback & automation builder',
      icon: Iconsax.setting_2_copy,
      color: const Color(0xFF334155),
      screenBuilder: () => const AdminSponsoredSlotsScreen(),
      standardFeatures: const [
        'App name, logo, theme, currency & maintenance mode',
        'API keys (maps, payment, SMS, FCM)',
        'Backup & restore, multi-language & tax defaults',
      ],
      differentiators: const [
        'Platform health monitor (crash rate, API speed, load)',
        'Version-wise user distribution & one-click rollback',
        'No-code Automation Builder',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _query.trim().isEmpty
        ? _modules
        : _modules.where((m) {
            final q = _query.toLowerCase();
            return m.title.toLowerCase().contains(q) ||
                m.subtitle.toLowerCase().contains(q) ||
                m.standardFeatures.any((f) => f.toLowerCase().contains(q)) ||
                m.differentiators.any((f) => f.toLowerCase().contains(q));
          }).toList();

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        title: const Text(
          '15-Module Command Center',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Returns',
            icon: const Icon(Iconsax.rotate_left_copy),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AdminReturnRequestsScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'BG Remove All',
            icon: const Icon(Iconsax.magicpen_copy),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminBgRemovalScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search 15 modules or features...',
                prefixIcon: const Icon(Iconsax.search_normal_1_copy, size: 20),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final mod = filtered[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openModule(context, mod),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: mod.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(mod.icon, color: mod.color, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${mod.number}. ${mod.title}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  mod.subtitle,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppConstants.textSecondaryColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${mod.standardFeatures.length} standard  •  ${mod.differentiators.length} ⭐ differentiators',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: mod.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openModule(BuildContext context, _AdminModuleSpec mod) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: mod.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(mod.icon, color: mod.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${mod.number}. ${mod.title}',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        mod.subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppConstants.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (mod.screenBuilder != null)
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => mod.screenBuilder!()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: mod.color,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text(
                      'Open',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Standard Features',
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            ...mod.standardFeatures.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f,
                        style: GoogleFonts.poppins(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '⭐ Differentiators',
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: mod.color,
              ),
            ),
            const SizedBox(height: 8),
            ...mod.differentiators.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.star_outline_rounded,
                      size: 18,
                      color: mod.color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
