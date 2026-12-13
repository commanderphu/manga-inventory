import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/server_status.dart';
import '../services/sync_service.dart';

bool _isConnected(List<ConnectivityResult> results) {
  return results.any((r) => r != ConnectivityResult.none);
}

final connectivityProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();

  // Initial state
  final initial = await connectivity.checkConnectivity();
  final initialOnline = _isConnected(initial);
  SyncService.instance.setOnlineStatus(initialOnline);
  yield initialOnline;

  // Listen for changes
  await for (final results in connectivity.onConnectivityChanged) {
    final isOnline = _isConnected(results);
    SyncService.instance.setOnlineStatus(isOnline);
    yield isOnline;
  }
});

/// Macht einen Listenable (ChangeNotifier, ValueNotifier) für Riverpod beobachtbar.
Stream<T> _watchListenable<T>(Ref ref, Listenable source, T Function() read) {
  final controller = StreamController<T>();
  void emit() => controller.add(read());
  source.addListener(emit);
  ref.onDispose(() {
    source.removeListener(emit);
    controller.close();
  });
  emit();
  return controller.stream;
}

/// Antwortet der eigene Server? Unabhängig davon, ob das Gerät Netz hat (#35).
final serverReachableProvider = StreamProvider<bool>((ref) {
  final status = ServerStatus.instance;
  return _watchListenable(ref, status, () => status.isReachable);
});

/// Zeitpunkt der letzten vollständigen Synchronisation (null = noch nie).
final lastSyncProvider = StreamProvider<DateTime?>((ref) {
  final lastSync = SyncService.instance.lastSync;
  return _watchListenable(ref, lastSync, () => lastSync.value);
});

final isOnlineProvider = Provider<bool>((ref) {
  return ref.watch(connectivityProvider).maybeWhen(
    data: (online) => online,
    orElse: () => true,
  );
});
