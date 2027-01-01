import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_backend.dart';

/// A bill, payment or intake that must never be lost silently. It is kept on
/// this device until the server confirms it.
class UnsentRecord {
  /// Also stored on the main record, to recognise it on the server.
  final String opId;
  final String kind; // 'bill', 'payment', 'LR' or 'intake'
  final String title;
  final String collection;
  final String id;
  final List<RecordWrite> writes;

  /// Set when the server refused it and a person has to decide.
  final String? error;

  const UnsentRecord({
    required this.opId,
    required this.kind,
    required this.title,
    required this.collection,
    required this.id,
    required this.writes,
    this.error,
  });

  UnsentRecord withError(String? error) => UnsentRecord(
        opId: opId,
        kind: kind,
        title: title,
        collection: collection,
        id: id,
        writes: writes,
        error: error,
      );

  Map<String, dynamic> toJson() => {
        'opId': opId,
        'kind': kind,
        'title': title,
        'collection': collection,
        'id': id,
        'writes': writes.map((w) => w.toJson()).toList(),
        'error': error,
      };

  factory UnsentRecord.fromJson(Map<String, dynamic> json) => UnsentRecord(
        opId: json['opId'] as String,
        kind: json['kind'] as String,
        title: json['title'] as String,
        collection: json['collection'] as String,
        id: json['id'] as String,
        writes: (json['writes'] as List)
            .map((w) => RecordWrite.fromJson((w as Map).cast()))
            .toList(),
        error: json['error'] as String?,
      );
}

/// Sends writes in the background and reports what is waiting or refused.
class WriteQueue extends ChangeNotifier {
  RecordStore? _store;
  String _key = '';
  int _inFlight = 0;
  String? _lastError;
  Map<String, UnsentRecord> _unsent = {};

  List<UnsentRecord> get refused =>
      _unsent.values.where((r) => r.error != null).toList();
  int get pendingCount =>
      _inFlight + _unsent.values.where((r) => r.error == null).length;

  /// Ids of records in [collection] still kept on this device.
  Iterable<String> unsentIds(String collection) =>
      _unsent.values.where((r) => r.collection == collection).map((r) => r.id);

  /// Last refused change that was not a bill, payment or intake.
  String? get lastError => _lastError;

  Future<void> attach(RecordStore store, String uid) async {
    _store = store;
    _key = 'meenflow_unsent_v1_$uid';
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (!identical(_store, store)) return;
    _unsent = {
      if (raw != null)
        for (final e in jsonDecode(raw) as List)
          (e as Map)['opId'] as String: UnsentRecord.fromJson(e.cast()),
    };
    notifyListeners();
    unawaited(_resume(store));
  }

  void detach() {
    _store = null;
    _unsent = {};
    _inFlight = 0;
    _lastError = null;
    notifyListeners();
  }

  /// Records left from an earlier run: the database may still have been
  /// sending them, so wait for that before checking what really arrived.
  Future<void> _resume(RecordStore store) async {
    final waiting = _unsent.values.where((r) => r.error == null).toList();
    if (waiting.isEmpty) return;
    try {
      await store.waitForPendingWrites();
      for (final record in waiting) {
        if (!identical(_store, store)) return;
        if (await _arrived(store, record)) {
          await _forget(store, record.opId);
        } else {
          await _send(store, record);
        }
      }
    } catch (e) {
      debugPrint('Will check unsent records again next time: $e');
    }
  }

  Future<bool> _arrived(RecordStore store, UnsentRecord r) async =>
      (await store.fetchFromServer(r.collection, r.id))?['opId'] == r.opId;

  /// Saves [record] on the device first, then sends it in the background.
  Future<void> submit(UnsentRecord record) async {
    final store = _requireStore();
    _unsent[record.opId] = record.withError(null);
    await _persist();
    notifyListeners();
    unawaited(_send(store, record));
  }

  /// Sends a change that can simply be made again if it is refused.
  void submitSimple(List<RecordWrite> writes) {
    final store = _requireStore();
    _inFlight++;
    notifyListeners();
    store.commit(writes).then((_) {
      if (identical(_store, store)) _lastError = null;
    }, onError: (Object e) {
      debugPrint('Change refused: $e');
      if (identical(_store, store)) {
        _lastError = 'A change was not accepted and has been undone.';
      }
    }).whenComplete(() {
      if (!identical(_store, store)) return;
      _inFlight--;
      notifyListeners();
    });
  }

  Future<void> discard(UnsentRecord record) async {
    _unsent.remove(record.opId);
    await _persist();
    notifyListeners();
  }

  void clearLastError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> _send(RecordStore store, UnsentRecord record) async {
    try {
      await store.commit(record.writes);
      await _forget(store, record.opId);
    } catch (e) {
      debugPrint('${record.title} not accepted: $e');
      try {
        if (await _arrived(store, record)) {
          return await _forget(store, record.opId);
        }
      } catch (_) {
        // Cannot tell yet. It stays on the device and is checked next time.
        if (e is! WriteRejected) return;
      }
      if (!identical(_store, store)) return;
      _unsent[record.opId] = record.withError(switch (record.kind) {
        'bill' =>
          'Not enough boxes left for this bill, or its number was already used.',
        'intake' =>
          'The server did not accept this intake. Check if the LR was already received on another phone.',
        _ => 'The server did not accept this ${record.kind}.',
      });
      await _persist();
      notifyListeners();
    }
  }

  Future<void> _forget(RecordStore store, String opId) async {
    if (!identical(_store, store)) return;
    _unsent.remove(opId);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(_unsent.values.map((r) => r.toJson()).toList()));
  }

  RecordStore _requireStore() => _store ?? (throw StateError('Sign in first.'));
}
