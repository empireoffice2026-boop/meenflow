import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Monitors network connectivity.
class ConnectivityService extends ChangeNotifier {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _hasNetwork = true;

  bool get isOnline => _hasNetwork;

  ConnectivityService() {
    _init();
  }

  Future<void> _init() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
      _subscription =
          _connectivity.onConnectivityChanged.listen(_updateFromResults);
    } catch (_) {
      // Fallback to online if platform plugin is unavailable in test environments
      _hasNetwork = true;
    }
  }

  void _updateFromResults(List<ConnectivityResult> results) {
    final connected = results.any((r) => r != ConnectivityResult.none);
    if (_hasNetwork != connected) {
      _hasNetwork = connected;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
