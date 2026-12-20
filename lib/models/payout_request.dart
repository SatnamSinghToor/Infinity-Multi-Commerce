// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for payout request.

import 'package:intl/intl.dart';

class PayoutRequest {
  final String id;
  final String userId;

  final String role;
  final double amount;

  final String? method;
  final String? note;

  final String status;
  final String? decisionNote;
  final String? paymentReference;
  final DateTime createdAt;

  const PayoutRequest({
    required this.id,
    required this.userId,
    required this.role,
    required this.amount,
    this.method,
    this.note,
    this.status = 'pending',
    this.decisionNote,
    this.paymentReference,
    required this.createdAt,
  });

  String get formattedDate => DateFormat('d MMM yyyy').format(createdAt);

  bool get isPending => status == 'pending';

  String get roleLabel => role == 'delivery' ? 'Delivery partner' : 'Seller';

  factory PayoutRequest.fromSupabaseRow(Map<String, dynamic> row) {
    return PayoutRequest(
      id: row['id'] as String,
      userId: row['user_id'] as String? ?? '',
      role: row['role'] as String? ?? 'seller',
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      method: row['method'] as String?,
      note: row['note'] as String?,
      status: row['status'] as String? ?? 'pending',
      decisionNote: row['decision_note'] as String?,
      paymentReference: row['payment_reference'] as String?,
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
