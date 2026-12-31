import 'dart:async';

import 'package:flutter/foundation.dart';

import 'cloud_backend.dart';
import 'write_queue.dart';

/// Base for services that mirror shared company data.
abstract class CloudService extends ChangeNotifier {
  final WriteQueue queue;
  final Map<String, StreamSubscription<Object?>> _subs = {};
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
    });
  }

  @protected
  void stopWatching(String collection) => _subs.remove(collection)?.cancel();
}
