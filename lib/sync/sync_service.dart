// lib/sync/sync_service.dart
//
// The only file that knows about the network. It sends what is not synced
// yet, one visit at a time, and never throws: a failed send is a state on
// the visit, not an error the agent has to deal with.

import 'dart:math';

import '../data/visit_database.dart';
import '../models/visit.dart';

/// Sends one visit to the server. Injectable so the test can make it fail.
typedef VisitSender = Future<void> Function(Visit visit);

class SyncService {
  SyncService({VisitSender? sender, VisitStore? store})
      : _sender = sender ?? _stubSend,
        _store = store ?? VisitDatabase.instance;

  static final SyncService instance = SyncService();

  final VisitSender _sender;
  final VisitStore _store;

  /// Sends every visit that is not synced yet, oldest first.
  /// One failure never stops the rest: each failed visit is marked and the
  /// next call picks it up again. Returns how many made it this time.
  Future<int> syncAll() async {
    final pending = await _store.unsynced();
    var synced = 0;
    for (final visit in pending) {
      try {
        await _sender(visit);
        await _store.markSynced(visit.id, DateTime.now());
        synced++;
      } catch (_) {
        await _store.markFailed(visit.id);
      }
    }
    return synced;
  }

  /// The fake endpoint. In a real app this is one http POST; here it waits a
  /// moment and fails about one time in four, so you can see the retry path
  /// without turning the wifi off.
  static Future<void> _stubSend(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (Random().nextDouble() < 0.25) {
      throw Exception('no signal (stub)');
    }
  }
}
