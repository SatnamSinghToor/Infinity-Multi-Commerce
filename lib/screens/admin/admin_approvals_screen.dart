// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin approvals screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';

import '../../services/supabase_service.dart';
import '../../utils/safe_state.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/pressable.dart';
import '../../widgets/role_common.dart';

class AdminApprovalsScreen extends StatefulWidget {
  final int initialTab;

  const AdminApprovalsScreen({super.key, this.initialTab = 0});

  @override
  State<AdminApprovalsScreen> createState() => _AdminApprovalsScreenState();
}

class _Applicant {
  final String id;
  final bool isSeller;
  final String name;
  final String? secondaryName;
  final String phone;
  final String email;
  final String place;
  final String status;
  final String? rejectionReason;
  final DateTime? createdAt;
  final Map<String, String> details;
  final List<_Doc> docs;

  const _Applicant({
    required this.id,
    required this.isSeller,
    required this.name,
    required this.secondaryName,
    required this.phone,
    required this.email,
    required this.place,
    required this.status,
    required this.rejectionReason,
    required this.createdAt,
    required this.details,
    required this.docs,
  });

  bool get isPending =>
      status == 'PENDING_VERIFICATION' || status == 'UNDER_REVIEW';
  int get verifiedDocs => docs.where((d) => d.status == 'VERIFIED').length;
}

class _Doc {
  final String id;
  final String type;
  final String path;
  final String status;
  final String? rejectionReason;

  const _Doc({
    required this.id,
    required this.type,
    required this.path,
    required this.status,
    required this.rejectionReason,
  });
}

enum _Filter { pending, approved, rejected, all }

class _AdminApprovalsScreenState extends State<AdminApprovalsScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  late int _tab = widget.initialTab.clamp(0, 1).toInt();
  _Filter _filter = _Filter.pending;
  List<_Applicant> _sellers = const [];
  List<_Applicant> _riders = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    safeSetState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final client = SupabaseService.client;
      final results = await Future.wait([
        client
            .from('sellers')
            .select(
              'id, business_name, owner_name, email, phone, business_address, '
              'pan_number, gst_number, fssai_number, upi_id, bank_ifsc, '
              'commission_percent, status, rejection_reason, created_at',
            ),
        client
            .from('seller_documents')
            .select(
              'id, seller_id, doc_type, file_url, status, rejection_reason',
            ),
        client
            .from('delivery_partners')
            .select(
              'id, full_name, email, phone, city, address, vehicle_type, '
              'vehicle_number, licence_number, upi_id, emergency_contact_name, '
              'emergency_contact_phone, status, rejection_reason, created_at',
            ),
        client
            .from('delivery_partner_documents')
            .select(
              'id, partner_id, doc_type, file_url, status, rejection_reason',
            ),
      ]);

      List<_Doc> docsFor(List<dynamic> rows, String ownerColumn, String id) => [
        for (final r in rows)
          if (r[ownerColumn] == id)
            _Doc(
              id: r['id'] as String,
              type: (r['doc_type'] ?? '').toString(),
              path: (r['file_url'] ?? '').toString(),
              status: (r['status'] ?? 'PENDING').toString(),
              rejectionReason: r['rejection_reason'] as String?,
            ),
      ];
      String text(dynamic v) => (v ?? '').toString().trim();

      final sellers = <_Applicant>[
        for (final r in results[0])
          _Applicant(
            id: r['id'] as String,
            isSeller: true,
            name: text(r['business_name']),
            secondaryName: text(r['owner_name']),
            phone: text(r['phone']),
            email: text(r['email']),
            place: text(r['business_address']),
            status: text(r['status']),
            rejectionReason: r['rejection_reason'] as String?,
            createdAt: DateTime.tryParse(text(r['created_at']))?.toLocal(),
            details: {
              'PAN': text(r['pan_number']),
              'GSTIN': text(r['gst_number']),
              'FSSAI': text(r['fssai_number']),
              'UPI': text(r['upi_id']),
              'IFSC': text(r['bank_ifsc']),
              'Commission': r['commission_percent'] == null
                  ? ''
                  : '${r['commission_percent']}%',
            },
            docs: docsFor(results[1], 'seller_id', r['id'] as String),
          ),
      ];
      final riders = <_Applicant>[
        for (final r in results[2])
          _Applicant(
            id: r['id'] as String,
            isSeller: false,
            name: text(r['full_name']),
            secondaryName: null,
            phone: text(r['phone']),
            email: text(r['email']),
            place: [
              text(r['city']),
              text(r['address']),
            ].where((s) => s.isNotEmpty).join(', '),
            status: text(r['status']),
            rejectionReason: r['rejection_reason'] as String?,
            createdAt: DateTime.tryParse(text(r['created_at']))?.toLocal(),
            details: {
              'Vehicle': [
                text(r['vehicle_type']),
                text(r['vehicle_number']),
              ].where((s) => s.isNotEmpty).join(' · '),
              'Licence': text(r['licence_number']),
              'UPI': text(r['upi_id']),
              'Emergency': [
                text(r['emergency_contact_name']),
                text(r['emergency_contact_phone']),
              ].where((s) => s.isNotEmpty).join(' · '),
            },
            docs: docsFor(results[3], 'partner_id', r['id'] as String),
          ),
      ];
      int newestFirst(_Applicant a, _Applicant b) {
        final at = a.createdAt, bt = b.createdAt;
        if (at == null || bt == null) return 0;
        return bt.compareTo(at);
      }

      sellers.sort(newestFirst);
      riders.sort(newestFirst);
      safeSetState(() {
        _sellers = sellers;
        _riders = riders;
      });
    } catch (e) {
      debugPrint('approvals load failed: $e');
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  List<_Applicant> get _current => _tab == 0 ? _sellers : _riders;

  List<_Applicant> get _visible {
    switch (_filter) {
      case _Filter.pending:
        return _current.where((a) => a.isPending).toList();
      case _Filter.approved:
        return _current.where((a) => a.status == 'APPROVED').toList();
      case _Filter.rejected:
        return _current
            .where((a) => a.status == 'REJECTED' || a.status == 'SUSPENDED')
            .toList();
      case _Filter.all:
        return _current;
    }
  }

  Future<void> _openDetail(_Applicant a) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _ApplicantDetailScreen(applicant: a)),
    );

    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final pendingSellers = _sellers.where((a) => a.isPending).length;
    final pendingRiders = _riders.where((a) => a.isPending).length;

    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        title: Text(
          l10n.adminApprovalsTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.appBarTitle.copyWith(color: tokens.textPrimary),
        ),
        centerTitle: true,
      ),
      body: RoleBody(
        loading: _isLoading,
        loadingMessage: l10n.adminApprovalsLoading,
        failed: _loadFailed,
        errorTitle: l10n.adminApprovalsLoadFailed,
        onRetry: _load,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  _TabButton(
                    label: l10n.adminApprovalsTabSellers,
                    count: pendingSellers,
                    selected: _tab == 0,
                    onTap: () => safeSetState(() => _tab = 0),
                  ),
                  const SizedBox(width: 10),
                  _TabButton(
                    label: l10n.adminApprovalsTabRiders,
                    count: pendingRiders,
                    selected: _tab == 1,
                    onTap: () => safeSetState(() => _tab = 1),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                children: [
                  for (final f in _Filter.values) ...[
                    _FilterChip(
                      label: switch (f) {
                        _Filter.pending => l10n.adminApprovalsFilterPending,
                        _Filter.approved => l10n.adminApprovalsFilterApproved,
                        _Filter.rejected => l10n.adminApprovalsFilterRejected,
                        _Filter.all => l10n.adminApprovalsFilterAll,
                      },
                      selected: _filter == f,
                      onTap: () => safeSetState(() => _filter = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _visible.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 60),
                          RoleEmpty(
                            icon: Iconsax.verify_copy,
                            title: l10n.adminApprovalsEmptyTitle,
                            message: l10n.adminApprovalsEmptyBody,
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        itemCount: _visible.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _ApplicantCard(
                          applicant: _visible[i],
                          onTap: () => _openDetail(_visible[i]),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(BuildContext context, String status) {
  final tokens = context.tokens;
  switch (status) {
    case 'APPROVED':
    case 'VERIFIED':
      return tokens.success;
    case 'REJECTED':
    case 'SUSPENDED':
      return tokens.danger;
    case 'UNDER_REVIEW':
      return const Color(0xFF2563EB);
    default:
      return const Color(0xFFD97706);
  }
}

String _statusLabel(AppLocalizations l10n, String status) {
  switch (status) {
    case 'APPROVED':
      return l10n.adminApprovalsStatusApproved;
    case 'VERIFIED':
      return l10n.adminApprovalsDocVerified;
    case 'REJECTED':
      return l10n.adminApprovalsStatusRejected;
    case 'SUSPENDED':
      return l10n.adminApprovalsStatusSuspended;
    case 'UNDER_REVIEW':
      return l10n.adminApprovalsStatusUnderReview;
    default:
      return l10n.adminApprovalsStatusPending;
  }
}

String _docLabel(String type) =>
    RoleStatusChip.titled(type.toLowerCase().replaceAll('_', ' '));

String _date(DateTime? d) => d == null ? '' : '${d.day}/${d.month}/${d.year}';

class _TabButton extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Expanded(
      child: Pressable(
        onPressed: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? tokens.primary : tokens.card,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? tokens.primary : tokens.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyBold.copyWith(
                    color: selected ? Colors.white : tokens.textPrimary,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : tokens.danger,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '$count',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Pressable(
      onPressed: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? tokens.primary.withValues(alpha: 0.12)
              : tokens.card,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: selected ? tokens.primary : tokens.border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(
            color: selected ? tokens.primary : tokens.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ApplicantCard extends StatelessWidget {
  final _Applicant applicant;
  final VoidCallback onTap;

  const _ApplicantCard({required this.applicant, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final a = applicant;
    final color = _statusColor(context, a.status);
    final name = a.name.isEmpty ? l10n.adminApprovalsUnnamed : a.name;
    return Pressable(
      onPressed: onTap,
      child: RoleCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                a.isSeller ? Iconsax.shop_copy : Iconsax.truck_fast_copy,
                color: color,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if ((a.secondaryName ?? '').isNotEmpty) a.secondaryName!,
                      if (a.phone.isNotEmpty) a.phone,
                      if (a.place.isNotEmpty) a.place,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      RoleStatusChip(
                        label: _statusLabel(l10n, a.status),
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.adminApprovalsDocsVerified(
                            a.verifiedDocs,
                            a.docs.length,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        _date(a.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Iconsax.arrow_right_3_copy, size: 16, color: tokens.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _ApplicantDetailScreen extends StatefulWidget {
  final _Applicant applicant;

  const _ApplicantDetailScreen({required this.applicant});

  @override
  State<_ApplicantDetailScreen> createState() => _ApplicantDetailScreenState();
}

class _ApplicantDetailScreenState extends State<_ApplicantDetailScreen> {
  late _Applicant _a = widget.applicant;
  bool _busy = false;

  String get _table => _a.isSeller ? 'sellers' : 'delivery_partners';
  String get _docTable =>
      _a.isSeller ? 'seller_documents' : 'delivery_partner_documents';
  String get _bucket => _a.isSeller ? 'seller-documents' : 'delivery-documents';

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Future<String?> _askReason(String title, String action) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final tokens = context.tokens;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: l10n.adminApprovalsReasonLabel,
            hintText: l10n.adminApprovalsReasonHint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          Pressable(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                l10n.commonCancel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Pressable(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  Future<void> _setStatus(String status, {String? reason}) async {
    final l10n = AppLocalizations.of(context);
    safeSetState(() => _busy = true);
    try {
      final client = SupabaseService.client;
      await client
          .from(_table)
          .update({
            'status': status,
            'rejection_reason': reason,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', _a.id);
      if (_a.isSeller && (status == 'APPROVED' || status == 'SUSPENDED')) {
        await client
            .from('stores')
            .update({'is_approved': status == 'APPROVED'})
            .eq('owner_id', _a.id);
      }
      safeSetState(() => _a = _copyWith(status: status, reason: reason));
      _toast(
        status == 'APPROVED'
            ? l10n.adminApprovalsApprovedToast
            : l10n.adminApprovalsUpdatedToast,
      );
    } catch (e) {
      debugPrint('approval update failed: $e');
      _toast(l10n.adminApprovalsUpdateFailed);
    } finally {
      if (mounted) safeSetState(() => _busy = false);
    }
  }

  Future<void> _setDocStatus(_Doc doc, String status) async {
    final l10n = AppLocalizations.of(context);
    String? reason;
    if (status == 'REJECTED') {
      reason = await _askReason(
        l10n.adminApprovalsRejectDocTitle(_docLabel(doc.type)),
        l10n.adminApprovalsReject,
      );
      if (reason == null) return;
      if (reason.isEmpty) reason = l10n.adminApprovalsDefaultReason;
    }
    safeSetState(() => _busy = true);
    try {
      await SupabaseService.client
          .from(_docTable)
          .update({'status': status, 'rejection_reason': reason})
          .eq('id', doc.id);
      final docs = [
        for (final d in _a.docs)
          d.id == doc.id
              ? _Doc(
                  id: d.id,
                  type: d.type,
                  path: d.path,
                  status: status,
                  rejectionReason: reason,
                )
              : d,
      ];
      safeSetState(() => _a = _copyWith(docs: docs));
    } catch (e) {
      debugPrint('document update failed: $e');
      _toast(l10n.adminApprovalsUpdateFailed);
    } finally {
      if (mounted) safeSetState(() => _busy = false);
    }
  }

  _Applicant _copyWith({String? status, String? reason, List<_Doc>? docs}) =>
      _Applicant(
        id: _a.id,
        isSeller: _a.isSeller,
        name: _a.name,
        secondaryName: _a.secondaryName,
        phone: _a.phone,
        email: _a.email,
        place: _a.place,
        status: status ?? _a.status,
        rejectionReason: status == null ? _a.rejectionReason : reason,
        createdAt: _a.createdAt,
        details: _a.details,
        docs: docs ?? _a.docs,
      );

  Future<void> _approve() => _setStatus('APPROVED');

  Future<void> _reject() async {
    final l10n = AppLocalizations.of(context);
    final reason = await _askReason(
      l10n.adminApprovalsRejectTitle,
      l10n.adminApprovalsReject,
    );
    if (reason == null) return;
    await _setStatus(
      'REJECTED',
      reason: reason.isEmpty ? l10n.adminApprovalsDefaultReason : reason,
    );
  }

  Future<void> _suspend() async {
    final l10n = AppLocalizations.of(context);
    final reason = await _askReason(
      l10n.adminApprovalsSuspendTitle,
      l10n.adminApprovalsSuspend,
    );
    if (reason == null) return;
    await _setStatus(
      'SUSPENDED',
      reason: reason.isEmpty ? l10n.adminApprovalsDefaultReason : reason,
    );
  }

  Future<void> _reopen() => _setStatus('UNDER_REVIEW');

  Future<void> _viewDoc(_Doc doc) async {
    final l10n = AppLocalizations.of(context);
    if (doc.path.isEmpty) {
      _toast(l10n.adminApprovalsDocMissing);
      return;
    }
    try {
      final url = await SupabaseService.client.storage
          .from(_bucket)
          .createSignedUrl(doc.path, 600);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => _DocViewer(title: _docLabel(doc.type), url: url),
      );
    } catch (e) {
      debugPrint('signed url failed: $e');
      _toast(l10n.adminApprovalsDocOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final a = _a;
    final color = _statusColor(context, a.status);
    final name = a.name.isEmpty ? l10n.adminApprovalsUnnamed : a.name;

    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        title: Text(
          a.isSeller
              ? l10n.adminApprovalsSellerDetail
              : l10n.adminApprovalsRiderDetail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.appBarTitle.copyWith(color: tokens.textPrimary),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          RoleCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.title.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RoleStatusChip(
                      label: _statusLabel(l10n, a.status),
                      color: color,
                    ),
                  ],
                ),
                if ((a.secondaryName ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    a.secondaryName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body.copyWith(color: tokens.textSecondary),
                  ),
                ],
                const SizedBox(height: 12),
                _InfoRow(icon: Iconsax.call_copy, text: a.phone),
                _InfoRow(icon: Iconsax.sms_copy, text: a.email),
                _InfoRow(icon: Iconsax.location_copy, text: a.place),
                _InfoRow(
                  icon: Iconsax.calendar_1_copy,
                  text: a.createdAt == null
                      ? ''
                      : l10n.adminApprovalsAppliedOn(_date(a.createdAt)),
                ),
                if ((a.rejectionReason ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tokens.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(
                      l10n.adminApprovalsReasonShown(a.rejectionReason!),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(color: tokens.danger),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.adminApprovalsDetailsHeading,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.heading.copyWith(color: tokens.textPrimary),
          ),
          const SizedBox(height: 8),
          RoleCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                for (final e in a.details.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 100,
                          child: Text(
                            e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.value.isEmpty ? '—' : e.value,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body.copyWith(
                              color: e.value.isEmpty
                                  ? tokens.textSecondary
                                  : tokens.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.adminApprovalsDocsHeading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.heading.copyWith(color: tokens.textPrimary),
                ),
              ),
              Text(
                l10n.adminApprovalsDocsVerified(a.verifiedDocs, a.docs.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.caption.copyWith(color: tokens.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (a.docs.isEmpty)
            RoleEmptyNote(
              icon: Iconsax.document_copy,
              message: l10n.adminApprovalsNoDocs,
            )
          else
            RoleCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < a.docs.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: tokens.border),
                    _DocRow(
                      doc: a.docs[i],
                      busy: _busy,
                      onView: () => _viewDoc(a.docs[i]),
                      onVerify: () => _setDocStatus(a.docs[i], 'VERIFIED'),
                      onReject: () => _setDocStatus(a.docs[i], 'REJECTED'),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),
          _DecisionBar(
            status: a.status,
            busy: _busy,
            onApprove: _approve,
            onReject: _reject,
            onSuspend: _suspend,
            onReopen: _reopen,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.body.copyWith(color: tokens.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  final _Doc doc;
  final bool busy;
  final VoidCallback onView;
  final VoidCallback onVerify;
  final VoidCallback onReject;

  const _DocRow({
    required this.doc,
    required this.busy,
    required this.onView,
    required this.onVerify,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final color = _statusColor(context, doc.status);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: [
          Pressable(
            onPressed: onView,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tokens.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(Iconsax.gallery_copy, color: tokens.primary, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Pressable(
              onPressed: onView,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _docLabel(doc.type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      RoleStatusChip(
                        label: _statusLabel(l10n, doc.status),
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          (doc.rejectionReason ?? '').isNotEmpty
                              ? doc.rejectionReason!
                              : l10n.adminApprovalsTapToView,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.caption.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (doc.status != 'VERIFIED')
            Pressable(
              child: IconButton(
                tooltip: l10n.adminApprovalsVerifyDoc,
                icon: Icon(Iconsax.tick_circle_copy, color: tokens.success),
                onPressed: busy ? null : onVerify,
              ),
            ),
          if (doc.status != 'REJECTED')
            Pressable(
              child: IconButton(
                tooltip: l10n.adminApprovalsRejectDoc,
                icon: Icon(Iconsax.close_circle_copy, color: tokens.danger),
                onPressed: busy ? null : onReject,
              ),
            ),
        ],
      ),
    );
  }
}

class _DecisionBar extends StatelessWidget {
  final String status;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onSuspend;
  final VoidCallback onReopen;

  const _DecisionBar({
    required this.status,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onSuspend,
    required this.onReopen,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final approved = status == 'APPROVED';
    final closed = status == 'REJECTED' || status == 'SUSPENDED';

    Widget filled(String label, Color color, VoidCallback onTap) => Expanded(
      child: Pressable(
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          onPressed: busy ? null : onTap,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    Widget outlined(String label, Color color, VoidCallback onTap) => Expanded(
      child: Pressable(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color),
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          onPressed: busy ? null : onTap,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (approved)
          Row(
            children: [
              outlined(l10n.adminApprovalsSuspend, tokens.danger, onSuspend),
            ],
          )
        else if (closed)
          Row(
            children: [
              outlined(l10n.adminApprovalsReopen, tokens.primary, onReopen),
              const SizedBox(width: 10),
              filled(l10n.adminApprovalsApprove, tokens.success, onApprove),
            ],
          )
        else
          Row(
            children: [
              outlined(l10n.adminApprovalsReject, tokens.danger, onReject),
              const SizedBox(width: 10),
              filled(l10n.adminApprovalsApprove, tokens.success, onApprove),
            ],
          ),
        const SizedBox(height: 8),
        Text(
          approved
              ? l10n.adminApprovalsApprovedHint
              : l10n.adminApprovalsDecisionHint,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.caption.copyWith(color: tokens.textSecondary),
        ),
      ],
    );
  }
}

class _DocViewer extends StatelessWidget {
  final String title;
  final String url;

  const _DocViewer({required this.title, required this.url});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyBold.copyWith(color: Colors.white),
                ),
              ),
              Pressable(
                child: IconButton(
                  icon: const Icon(Iconsax.close_circle_copy, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Padding(
                        padding: EdgeInsets.all(48),
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                errorBuilder: (context, error, stack) => Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    l10n.adminApprovalsDocOpenFailed,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
