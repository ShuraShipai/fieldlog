// lib/screens/today_screen.dart
//
// Screen 1: today's visits, with the sync state of each one. Plain
// StatefulWidget + setState on purpose: there is one list and one screen,
// so a state library would add words to explain without adding anything.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/visit_database.dart';
import '../models/visit.dart';
import '../sync/sync_service.dart';
import 'log_visit_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final _db = VisitDatabase.instance;

  List<Visit> _visits = const [];
  bool _loading = true;
  bool _syncing = false;

  Timer? _retryTimer;
  int _failedSyncs = 0;

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final visits = await _db.visitsToday();
      if (!mounted) return;
      setState(() {
        _visits = visits;
        _loading = false;
      });
    } catch (error) {
      // Never leave the list spinning forever if the read fails.
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not read saved visits: $error')),
      );
    }
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final synced = await SyncService.instance.syncAll();
    await _load();
    if (!mounted) return;
    setState(() => _syncing = false);
    if (synced > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$synced visit${synced == 1 ? '' : 's'} synced')),
      );
    }

    // Retry on its own while anything is still unsynced, backing off so a long
    // dead zone does not hammer the radio: 5s, 10s, 15s … up to a minute.
    _retryTimer?.cancel();
    final stillPending = _visits.any((v) => v.syncState != SyncState.synced);
    if (stillPending) {
      _failedSyncs++;
      final seconds = (5 * _failedSyncs).clamp(5, 60);
      _retryTimer = Timer(Duration(seconds: seconds), () {
        if (mounted) _sync();
      });
    } else {
      _failedSyncs = 0;
    }
  }

  Future<void> _openForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const LogVisitScreen()),
    );
    if (saved != true || !mounted) return;
    await _load();
    if (!mounted) return;
    await _sync(); // try to push it straight away; it retries on its own if this fails
  }

  @override
  Widget build(BuildContext context) {
    final pending = _visits.where((v) => v.syncState != SyncState.synced).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's visits"),
        actions: [
          if (_syncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Sync now',
              onPressed: _sync,
              icon: Badge(
                isLabelVisible: pending > 0,
                label: Text('$pending'),
                child: const Icon(Icons.cloud_upload_outlined),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _visits.isEmpty
                ? ListView(
                    // ListView so pull to refresh still works when empty
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('No visits yet today')),
                      SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Tap + to log your first shop',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    itemCount: _visits.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => _VisitTile(visit: _visits[i]),
                  ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Log visit'),
      ),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(visit.createdAt).format(context);
    return ListTile(
      title: Text(visit.shopName),
      subtitle: Text(
        visit.note.isEmpty
            ? '${visit.outcome} · $time'
            : '${visit.outcome} · $time\n${visit.note}',
      ),
      isThreeLine: visit.note.isNotEmpty,
      trailing: _SyncBadge(state: visit.syncState),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.state});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final Color color;
    late final String label;

    switch (state) {
      case SyncState.synced:
        icon = Icons.cloud_done_outlined;
        color = Colors.green;
        label = 'Synced';
      case SyncState.pending:
        icon = Icons.schedule;
        color = Colors.orange;
        label = 'Pending';
      case SyncState.failed:
        icon = Icons.cloud_off_outlined;
        color = Colors.red;
        label = 'Retry';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        Text(label, style: TextStyle(fontSize: 11, color: color)),
      ],
    );
  }
}
