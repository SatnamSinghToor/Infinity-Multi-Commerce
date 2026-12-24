// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for notification provider.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_notification.dart';
import '../services/firebase_service.dart';

class _PendingDelete {
  final AppNotification item;
  final int index;
  final Timer timer;

  _PendingDelete(this.item, this.index, this.timer);
}

class NotificationProvider extends ChangeNotifier {
  static const undoWindow = Duration(seconds: 5);

  final List<AppNotification> _all = [];
  final Map<String, _PendingDelete> _pendingDeletes = {};
  bool _isLoading = false;
  StreamSubscription<List<Map<String, dynamic>>>? _watch;

  bool _loadFailed = false;

  List<AppNotification> get notifications =>
      List.unmodifiable(_all.where((n) => !n.isArchived));

  List<AppNotification> get archived =>
      List.unmodifiable(_all.where((n) => n.isArchived));

  bool get isLoading => _isLoading;

  bool get loadFailed => _loadFailed;

  int get unreadCount => _all.where((n) => !n.isArchived && !n.isRead).length;

  String? get _userId => FirebaseService.client.auth.currentUser?.id;

  void resetLocal() {
    _watch?.cancel();
    _watch = null;
    for (final p in _pendingDeletes.values) {
      p.timer.cancel();
    }
    _pendingDeletes.clear();
    _all.clear();
    notifyListeners();
  }

  Future<void> loadNotifications() async {
    final uid = _userId;
    if (uid == null) return;

    _isLoading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final rows =
          (await FirebaseService.client
                  .from('notifications')
                  .select()
                  .eq('user_id', uid)
                  .order('created_at', ascending: false))
              as List<Map<String, dynamic>>;

      _all
        ..clear()
        ..addAll(
          rows
              .map(AppNotification.fromSupabaseRow)
              .where((n) => !_pendingDeletes.containsKey(n.id)),
        );
    } catch (e) {
      debugPrint('Notifications load failed: $e');
      _loadFailed = true;
    }

    _isLoading = false;
    notifyListeners();
  }

  void rewatchLive() {
    _watch?.cancel();
    _watch = null;
    watchLive();
  }

  void watchLive() {
    final uid = _userId;
    if (uid == null || _watch != null) return;
    _watch = FirebaseService.client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .listen(
          _applyRows,

          onError: (Object e) => debugPrint('Notifications watch failed: $e'),
        );
  }

  void _applyRows(List<Map<String, dynamic>> rows) {
    _all
      ..clear()
      ..addAll(
        rows
            .map(AppNotification.fromSupabaseRow)
            .where((n) => !_pendingDeletes.containsKey(n.id)),
      );
    _loadFailed = false;
    notifyListeners();
  }

  int _indexOf(String id) => _all.indexWhere((n) => n.id == id);

  Future<bool> _apply(
    String id,
    AppNotification Function(AppNotification) change,
    Future<void> Function() sync,
  ) async {
    final index = _indexOf(id);
    if (index == -1) return false;
    final before = _all[index];
    _all[index] = change(before);
    notifyListeners();

    try {
      await sync();
      return true;
    } catch (e) {
      debugPrint('Notification update failed: $e');
      final now = _indexOf(id);
      if (now != -1) _all[now] = before;
      notifyListeners();
      return false;
    }
  }

  Future<bool> _applyMany(
    Iterable<AppNotification> targets,
    AppNotification Function(AppNotification) change,
    Future<void> Function() sync,
  ) async {
    final ids = targets.map((n) => n.id).toSet();
    if (ids.isEmpty) return true;
    final before = {
      for (final n in _all.where((n) => ids.contains(n.id))) n.id: n,
    };
    for (var i = 0; i < _all.length; i++) {
      if (ids.contains(_all[i].id)) _all[i] = change(_all[i]);
    }
    notifyListeners();

    try {
      await sync();
      return true;
    } catch (e) {
      debugPrint('Bulk notification update failed: $e');
      for (var i = 0; i < _all.length; i++) {
        final original = before[_all[i].id];
        if (original != null) _all[i] = original;
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> markAsRead(String id) => _setRead(id, true);

  Future<bool> markAsUnread(String id) => _setRead(id, false);

  Future<bool> _setRead(String id, bool read) {
    final index = _indexOf(id);
    if (index == -1) return Future.value(false);
    if (_all[index].isRead == read) return Future.value(true);
    return _apply(
      id,
      (n) => n.copyWith(isRead: read),
      () => FirebaseService.client
          .from('notifications')
          .update({'is_read': read})
          .eq('id', id),
    );
  }

  Future<bool> markAllAsRead() {
    final uid = _userId;
    if (uid == null) return Future.value(false);
    return _applyMany(
      _all.where((n) => !n.isArchived && !n.isRead),
      (n) => n.copyWith(isRead: true),
      () => FirebaseService.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false)
          .isFilter('archived_at', null),
    );
  }

  Future<bool> archive(String id) {
    final at = DateTime.now();
    return _apply(
      id,
      (n) => n.copyWith(archivedAt: at),
      () => FirebaseService.client
          .from('notifications')
          .update({'archived_at': at.toUtc().toIso8601String()})
          .eq('id', id),
    );
  }

  Future<bool> unarchive(String id) {
    return _apply(
      id,
      (n) => n.copyWith(clearArchived: true),
      () => FirebaseService.client
          .from('notifications')
          .update({'archived_at': null})
          .eq('id', id),
    );
  }

  Future<bool> archiveAll() {
    final uid = _userId;
    if (uid == null) return Future.value(false);
    final at = DateTime.now();
    return _applyMany(
      _all.where((n) => !n.isArchived),
      (n) => n.copyWith(archivedAt: at),
      () => FirebaseService.client
          .from('notifications')
          .update({'archived_at': at.toUtc().toIso8601String()})
          .eq('user_id', uid)
          .isFilter('archived_at', null),
    );
  }

  void deleteWithUndo(String id) {
    final index = _indexOf(id);
    if (index == -1) return;
    final item = _all.removeAt(index);
    _pendingDeletes[id] = _PendingDelete(
      item,
      index,
      Timer(undoWindow, () => _commitDelete(id)),
    );
    notifyListeners();
  }

  void undoDelete(String id) {
    final pending = _pendingDeletes.remove(id);
    if (pending == null) return;
    pending.timer.cancel();
    _all.insert(pending.index.clamp(0, _all.length), pending.item);
    notifyListeners();
  }

  Future<void> _commitDelete(String id) async {
    final pending = _pendingDeletes.remove(id);
    if (pending == null) return;
    try {
      await FirebaseService.client.from('notifications').delete().eq('id', id);
    } catch (e) {
      debugPrint('Notification delete failed: $e');

      _all.insert(pending.index.clamp(0, _all.length), pending.item);
      notifyListeners();
    }
  }

  Future<bool> clearAll({required bool archivedTab}) async {
    final uid = _userId;
    if (uid == null) return false;
    final targets = _all.where((n) => n.isArchived == archivedTab).toList();
    if (targets.isEmpty) return true;

    final ids = targets.map((n) => n.id).toSet();
    final snapshot = List<AppNotification>.of(_all);
    _all.removeWhere((n) => ids.contains(n.id));
    notifyListeners();

    try {
      final query = FirebaseService.client
          .from('notifications')
          .delete()
          .eq('user_id', uid);
      await (archivedTab
          ? query.not('archived_at', 'is', null)
          : query.isFilter('archived_at', null));
      return true;
    } catch (e) {
      debugPrint('Clear all failed: $e');
      _all
        ..clear()
        ..addAll(snapshot);
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _watch?.cancel();
    for (final p in _pendingDeletes.values) {
      p.timer.cancel();
    }
    super.dispose();
  }
}
