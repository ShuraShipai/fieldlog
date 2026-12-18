// lib/screens/log_visit_screen.dart
//
// Screen 2: the form. It saves to the phone first and only then tries the
// network, so a dead zone can never lose a visit.

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/visit_database.dart';
import '../models/visit.dart';

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key});

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopController = TextEditingController();
  final _noteController = TextEditingController();

  static const _outcomes = <String>[
    'Order placed',
    'No order',
    'Shop closed',
    'Follow-up needed',
  ];
  String _outcome = _outcomes.first;
  bool _saving = false;

  @override
  void dispose() {
    _shopController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final visit = Visit(
      id: const Uuid().v4(),
      shopName: _shopController.text.trim(),
      outcome: _outcome,
      note: _noteController.text.trim(),
      createdAt: DateTime.now(),
    );
    try {
      await VisitDatabase.instance.insert(visit);
    } catch (error) {
      // A failed write must not leave the form stuck on "Saving…": the agent
      // has to be told the visit is not on the phone.
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save on this phone: $error')),
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop(true); // true = something was saved
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log a visit')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _shopController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Shop name',
                border: OutlineInputBorder(),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Shop name is required'
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _outcome,
              decoration: const InputDecoration(
                labelText: 'Outcome',
                border: OutlineInputBorder(),
              ),
              items: _outcomes
                  .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                  .toList(),
              onChanged: (value) => setState(() => _outcome = value ?? _outcome),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteController,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save visit'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Saved on this phone first. It syncs when there is signal.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
