import 'dart:async';

import 'package:flutter/foundation.dart';

import 'cloud_backend.dart';
import 'write_queue.dart';

/// Base for services that mirror shared company data.
abstract class CloudService extends ChangeNotifier {
  final WriteQueue queue;
  final Map<String, StreamSubscription<Object?>> _subs = {};
  final Map<String, Timer> _retries = {};
  RecordStore? _store;

  CloudService(this.queue);

  RecordStore get store => _store ?? (throw StateError('Sign in first.'));
  bool get isAttached => _store != null;

  void attach(RecordStore store) {
    detach();
    _store = store;
    startWatching();
  }

  void detach() {
    for (final s in _subs.values) {
      s.cancel();
    }
    _subs.clear();
    for (final t in _retries.values) {
      t.cancel();
    }
    _retries.clear();
    _store = null;
    clear();
    notifyListeners();
  }

  @protected
  void startWatching();

  @protected
  void clear();

  @protected
  void watchList(
      String collection, void Function(List<Map<String, dynamic>>) apply) {
    if (_subs.containsKey(collection)) return;
    _subs[collection] = store.watch(collection).listen((records) {
      apply(records);
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('Cannot read $collection: $e');
      _subs.remove(collection);
      // Access may just have changed; without this the list stays frozen.
      _retries[collection]?.cancel();
      _retries[collection] = Timer(const Duration(seconds: 15), () {
        _retries.remove(collection);
        if (isAttached) watchList(collection, apply);
      });
    });
  }

  /// Reads each record on its own, so one damaged record cannot hide the rest.
  @protected
  List<T> parseAll<T>(List<Map<String, dynamic>> records,
      T Function(Map<String, dynamic>) parse) {
    final result = <T>[];
    for (final r in records) {
      try {
        result.add(parse(r));
      } catch (e) {
        debugPrint('Skipped damaged record ${r['id']}: $e');
      }
    }
    return result;
  }

  @protected
  void stopWatching(String collection) {
    _retries.remove(collection)?.cancel();
    _subs.remove(collection)?.cancel();
  }
}
