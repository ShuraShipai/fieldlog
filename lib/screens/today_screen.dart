// lib/screens/today_screen.dart
//
// Screen 1: today's visits. The layout follows the iOS conventions for a
// list of records: a large title, one inset group with rows separated by
// hairlines that start at the text, and the sync state as the trailing
// value of each row. Rows do not navigate, so they carry no chevron.
//
// Plain StatefulWidget + setState on purpose: there is one list and one
// screen, so a state library would add words to explain without adding
// anything.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/visit_database.dart';
import '../main.dart' show AppColors;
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
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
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
        SnackBar(
          content: Text('$synced visit${synced == 1 ? '' : 's'} synced'),
          duration: const Duration(seconds: 2),
        ),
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

  String get _todayLabel {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final pending = _visits.where((v) => v.syncState != SyncState.synced).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              subtitle: _todayLabel,
              syncing: _syncing,
              pending: pending,
              onSync: _sync,
              onAdd: _openForm,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 40),
                        children: [
                          if (_visits.isEmpty)
                            const _EmptyState()
                          else ...[
                            const _SectionHeader('TODAY'),
                            _Group(
                              children: [
                                for (var i = 0; i < _visits.length; i++)
                                  _VisitRow(
                                    visit: _visits[i],
                                    showDivider: i != _visits.length - 1,
                                  ),
                              ],
                            ),
                            _Footer(
                              pending > 0
                                  ? 'Saved on this phone. $pending waiting to sync; it retries on its own.'
                                  : 'Saved on this phone. Everything here has reached the server.',
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.subtitle,
    required this.syncing,
    required this.pending,
    required this.onSync,
    required this.onAdd,
  });

  final String subtitle;
  final bool syncing;
  final int pending;
  final VoidCallback onSync;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Today',
                  style: TextStyle(
                    fontSize: 34,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: AppColors.label,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryLabel,
                  ),
                ),
              ],
            ),
          ),
          _IconAction(
            tooltip: 'Sync now',
            onPressed: syncing ? null : onSync,
            child: syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    pending > 0
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_done_outlined,
                    size: 22,
                    color: pending > 0
                        ? AppColors.tint
                        : AppColors.secondaryLabel,
                  ),
          ),
          _IconAction(
            tooltip: 'Log a visit',
            onPressed: onAdd,
            child: const Icon(
              Icons.add,
              size: 26,
              color: AppColors.tint,
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44x44 tap target, the iOS minimum, so the icon itself is not the target.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.child,
    required this.onPressed,
    required this.tooltip,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onPressed,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 12, 32, 7),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
          color: AppColors.secondaryLabel,
        ),
      ),
    );
  }
}

/// One inset group: white, 12pt radius, 16pt side margins.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.group,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          height: 1.35,
          color: AppColors.secondaryLabel,
        ),
      ),
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.visit, required this.showDivider});

  final Visit visit;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(visit.createdAt).format(context);
    final trimmed = visit.shopName.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();

    late final String statusLabel;
    late final Color statusColor;
    switch (visit.syncState) {
      case SyncState.synced:
        statusLabel = 'Synced';
        statusColor = AppColors.green;
      case SyncState.pending:
        statusLabel = 'Pending';
        statusColor = AppColors.orange;
      case SyncState.failed:
        statusLabel = 'Retry';
        statusColor = AppColors.red;
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 16, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.tint.withAlpha(26),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tint,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.shopName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: AppColors.label,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${visit.outcome} · $time',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.secondaryLabel,
                      ),
                    ),
                    if (visit.note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        visit.note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: AppColors.label,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 13,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          const Divider(
            height: 0.5,
            thickness: 0.5,
            indent: 66,
            color: AppColors.separator,
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 96, 40, 0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.tint.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.storefront_outlined,
              size: 32,
              color: AppColors.tint,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No visits yet today',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.label,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap + to log the first shop you visit. It saves on the phone straight away, with or without signal.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: AppColors.secondaryLabel,
            ),
          ),
        ],
      ),
    );
  }
}
