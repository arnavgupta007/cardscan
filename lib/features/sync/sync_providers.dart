import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../history/history_providers.dart';
import '../../services/sheets_service.dart';

final sheetsServiceProvider = Provider<SheetsService>((ref) => SheetsService());

/// Starts once from the app entry point, syncs on launch/sign-in and retries
/// pending rows whenever Android reports a network connection change.
final pendingSyncCoordinatorProvider =
    NotifierProvider<PendingSyncCoordinator, int>(PendingSyncCoordinator.new);

class PendingSyncCoordinator extends Notifier<int> {
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _syncing = false;

  @override
  int build() {
    ref.listen(authProvider, (previous, next) {
      final user = next.asData?.value;
      if (user != null) unawaited(_sync(user.email));
    });
    _startConnectivityWatch();
    ref.onDispose(() => _subscription?.cancel());
    return 0;
  }

  Future<void> _startConnectivityWatch() async {
    final connectivity = Connectivity();
    try {
      final current = await connectivity.checkConnectivity();
      if (!current.contains(ConnectivityResult.none)) {
        final user = ref.read(authProvider).asData?.value;
        if (user != null) unawaited(_sync(user.email));
      }
    } catch (_) {
      // Actual API requests still handle offline errors if this check fails.
    }
    _subscription = connectivity.onConnectivityChanged.listen((results) {
      if (results.contains(ConnectivityResult.none)) return;
      final user = ref.read(authProvider).asData?.value;
      if (user != null) unawaited(_sync(user.email));
    });
  }

  Future<void> _sync(String email) async {
    if (_syncing) return;
    _syncing = true;
    try {
      final synced = await ref.read(sheetsServiceProvider).syncPending(email);
      if (synced > 0) {
        state += synced;
        ref.invalidate(savedCardsProvider);
      }
    } catch (_) {
      // A later connectivity event or app launch retries persisted rows.
    } finally {
      _syncing = false;
    }
  }
}
