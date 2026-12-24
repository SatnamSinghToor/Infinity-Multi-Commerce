// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for wallet provider.

import 'package:material_ui/material_ui.dart';

import '../models/wallet_transaction.dart';
import '../services/firebase_service.dart';

class WalletProvider extends ChangeNotifier {
  final List<WalletTransaction> _transactions = [];
  bool _isLoading = false;

  bool _loadFailed = false;

  List<WalletTransaction> get transactions => List.unmodifiable(_transactions);
  bool get isLoading => _isLoading;
  bool get loadFailed => _loadFailed;

  int get balance => _transactions.fold(
    0,
    (sum, t) => sum + (t.isCredit ? t.amount : -t.amount),
  );

  String? get _userId => FirebaseService.client.auth.currentUser?.id;

  void resetLocal() {
    _transactions.clear();
    notifyListeners();
  }

  Future<void> loadTransactions() async {
    final uid = _userId;
    if (uid == null) return;

    _isLoading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final rows =
          (await FirebaseService.client
                  .from('wallet_transactions')
                  .select()
                  .eq('user_id', uid)
                  .order('created_at', ascending: false))
              as List<Map<String, dynamic>>;

      _transactions
        ..clear()
        ..addAll(rows.map(WalletTransaction.fromSupabaseRow));
    } catch (e) {
      debugPrint('Wallet load failed: $e');
      _loadFailed = true;
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> debit(int amount, {String title = 'Order payment'}) async {
    final uid = _userId;
    if (uid == null || amount <= 0) return false;
    try {
      await FirebaseService.client.rpc(
        'wallet_debit',
        params: {'p_user_id': uid, 'p_amount': amount, 'p_title': title},
      );
      await loadTransactions();
      return true;
    } catch (e) {
      debugPrint('Wallet debit failed: $e');
      return false;
    }
  }
}
