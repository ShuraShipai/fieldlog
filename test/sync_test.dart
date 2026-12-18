// test/sync_test.dart
//
// Tests the one piece of logic that is easy to get wrong and hard to see by
// tapping around: a failed send must be marked, and must be retried.

import 'package:fieldlog/data/visit_database.dart';
import 'package:fieldlog/models/visit.dart';
import 'package:fieldlog/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that keeps everything in memory, so the test needs no database.
class FakeStore implements VisitStore {
  FakeStore(this.visits);

  final List<Visit> visits;
  final List<String> syncedIds = [];
  final List<String> failedIds = [];

  @override
  Future<List<Visit>> unsynced() async =>
      visits.where((v) => !syncedIds.contains(v.id)).toList();

  @override
  Future<void> markSynced(String id, DateTime syncedAt) async =>
      syncedIds.add(id);

  @override
  Future<void> markFailed(String id) async => failedIds.add(id);
}

Visit _visit(String id) => Visit(
      id: id,
      shopName: 'Shop $id',
      outcome: 'Order placed',
      note: '',
      createdAt: DateTime(2026, 12, 18, 10),
    );

void main() {
  test('a failed send is marked failed, then retried on the next sync',
      () async {
    final store = FakeStore([_visit('a'), _visit('b')]);
    var attempts = 0;

    // The first send fails, every later one succeeds.
    final service = SyncService(
      store: store,
      sender: (visit) async {
        attempts++;
        if (attempts == 1) throw Exception('offline');
      },
    );

    expect(await service.syncAll(), 1); // b went through, a did not
    expect(store.failedIds, ['a']);
    expect(store.syncedIds, ['b']);

    expect(await service.syncAll(), 1); // the retry picks up a
    expect(store.syncedIds, containsAll(<String>['a', 'b']));
    expect(store.failedIds, ['a']);
  });
}
