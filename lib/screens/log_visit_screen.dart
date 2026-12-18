// lib/screens/log_visit_screen.dart
//
// Screen 2: the form. iOS conventions for a short form: Cancel on the left,
// the action on the right, grouped fields, and a single-choice list with a
// checkmark on the chosen row. It saves to the phone first and only then
// tries the network, so a dead zone can never lose a visit.

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/visit_database.dart';
import '../main.dart' show AppColors;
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
      // A failed write must not leave the form stuck on "Saving": the agent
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
      backgroundColor: AppColors.groupedBackground,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TopBar(
                saving: _saving,
                onCancel: () => Navigator.of(context).pop(false),
                onSave: _save,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    const _SectionHeader('SHOP'),
                    _Group(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: TextFormField(
                            controller: _shopController,
                            autofocus: true,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                              fontSize: 17,
                              color: AppColors.label,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Shop name',
                              hintStyle: TextStyle(
                                fontSize: 17,
                                color: AppColors.secondaryLabel,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              contentPadding:
                                  EdgeInsets.symmetric(vertical: 12),
                            ),
                            validator: (value) =>
                                (value == null || value.trim().isEmpty)
                                    ? 'Give the shop a name'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                    const _SectionHeader('OUTCOME'),
                    _Group(
                      children: [
                        for (var i = 0; i < _outcomes.length; i++)
                          _OutcomeRow(
                            label: _outcomes[i],
                            selected: _outcome == _outcomes[i],
                            showDivider: i != _outcomes.length - 1,
                            onTap: () =>
                                setState(() => _outcome = _outcomes[i]),
                          ),
                      ],
                    ),
                    const _SectionHeader('NOTE'),
                    _Group(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: TextFormField(
                            controller: _noteController,
                            minLines: 3,
                            maxLines: 6,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                              fontSize: 17,
                              color: AppColors.label,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Anything worth remembering',
                              hintStyle: TextStyle(
                                fontSize: 17,
                                color: AppColors.secondaryLabel,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding:
                                  EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const _Footer(
                      'Saved on this phone first. It syncs when there is signal, and retries on its own if it fails.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.saving,
    required this.onCancel,
    required this.onSave,
  });

  final bool saving;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: saving ? null : onCancel,
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontSize: 17, color: AppColors.tint),
                ),
              ),
            ),
          ),
          const Expanded(
            child: Center(
              child: Text(
                'Log a visit',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.label,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: saving ? null : onSave,
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Save',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: AppColors.tint,
                        ),
                      ),
              ),
            ),
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(32, 20, 32, 7),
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

class _OutcomeRow extends StatelessWidget {
  const _OutcomeRow({
    required this.label,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          SizedBox(
            height: 44, // the iOS minimum row height
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.label,
                      ),
                    ),
                  ),
                  if (selected)
                    const Icon(
                      Icons.check,
                      size: 20,
                      color: AppColors.tint,
                    ),
                ],
              ),
            ),
          ),
          if (showDivider)
            const Divider(
              height: 0.5,
              thickness: 0.5,
              indent: 16,
              color: AppColors.separator,
            ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 10, 32, 0),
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
