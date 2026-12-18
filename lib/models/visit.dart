// lib/models/visit.dart
//
// One visit to a shop. This is the only shape the rest of the app passes
// around: the form creates one, the database stores it, the list shows it,
// and sync flips its state when the server accepts it.

/// Where a visit is in the sync lifecycle.
/// - pending: saved on the phone, not sent yet (or waiting for a retry)
/// - synced:  the stub endpoint accepted it
/// - failed:  a sync attempt failed; it stays pending and gets retried
enum SyncState { pending, synced, failed }

class Visit {
  final String id; // uuid v4, made when the agent taps Save
  final String shopName;
  final String outcome; // a short label, e.g. "Order placed"
  final String note; // free text, can be empty
  final DateTime createdAt; // when the visit was logged, phone clock
  final SyncState syncState;
  final DateTime? syncedAt; // set only once synced

  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.syncState = SyncState.pending,
    this.syncedAt,
  });

  /// Returns a copy with some fields replaced. Used when sync changes state
  /// without touching anything the agent typed.
  Visit copyWith({SyncState? syncState, DateTime? syncedAt}) {
    return Visit(
      id: id,
      shopName: shopName,
      outcome: outcome,
      note: note,
      createdAt: createdAt,
      syncState: syncState ?? this.syncState,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  /// Row shape for sqflite. Dates go in as milliseconds since epoch so the
  /// column is an INTEGER and sorting is cheap.
  Map<String, Object?> toMap() {
    return {
      'id': id,
      'shop_name': shopName,
      'outcome': outcome,
      'note': note,
      'created_at': createdAt.millisecondsSinceEpoch,
      'sync_state': syncState.name,
      'synced_at': syncedAt?.millisecondsSinceEpoch,
    };
  }

  factory Visit.fromMap(Map<String, Object?> map) {
    return Visit(
      id: map['id'] as String,
      shopName: map['shop_name'] as String,
      outcome: map['outcome'] as String,
      note: (map['note'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      syncState: SyncState.values.firstWhere(
        (s) => s.name == map['sync_state'],
        orElse: () => SyncState.pending,
      ),
      syncedAt: map['synced_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['synced_at'] as int),
    );
  }
}
