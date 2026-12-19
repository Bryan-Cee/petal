import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'journal.dart';

enum ExportFormat {
  csv(
    'CSV',
    'text/csv',
    'For spreadsheets. One row per period or check-in, plus your cycle setting.',
  ),
  json(
    'JSON',
    'application/json',
    'For other tools. Preserves the complete journal in a versioned format.',
  );

  const ExportFormat(this.label, this.mimeType, this.detail);
  final String label;
  final String mimeType;
  final String detail;
}

String journalExport(Journal journal, ExportFormat format) {
  if (format == ExportFormat.json) {
    return '${const JsonEncoder.withIndent('  ').convert(journal.toJson())}\n';
  }
  final dates = journal.symptoms.keys.toList()..sort();
  final rows = <List<String>>[
    [
      'record_type',
      'start_date',
      'end_date',
      'ongoing',
      'usual_cycle_length_days',
      'fertility_reminders',
      for (final symptom in Symptom.values) symptom.name,
    ],
    [
      'settings',
      '',
      '',
      '',
      '${journal.usualLength}',
      '${journal.fertilityReminders}',
      for (final _ in Symptom.values) '',
    ],
    for (final period in journal.periods.reversed)
      [
        'period',
        dateKey(period.start),
        period.end == null ? '' : dateKey(period.end!),
        '${period.end == null}',
        '',
        '',
        for (final _ in Symptom.values) '',
      ],
    for (final date in dates)
      [
        'check_in',
        dateKey(date),
        '',
        '',
        '',
        '',
        for (final symptom in Symptom.values)
          '${journal.symptoms[date]!.contains(symptom)}',
      ],
  ];
  // A UTF-8 BOM lets spreadsheet apps recognize the encoding.
  return '\uFEFF${rows.map((row) => row.map((value) => '"${value.replaceAll('"', '""')}"').join(',')).join('\r\n')}\r\n';
}

Future<bool> saveJournalExport(Journal journal, ExportFormat format) async =>
    await const MethodChannel(
      'petal/storage',
    ).invokeMethod<bool>('exportJournal', {
      'fileName': 'petal-${dateKey(today())}.${format.name}',
      'mimeType': format.mimeType,
      'bytes': Uint8List.fromList(utf8.encode(journalExport(journal, format))),
    }) ??
    false;

class ExportEditor extends StatefulWidget {
  const ExportEditor({super.key, required this.journal});
  final Journal journal;

  @override
  State<ExportEditor> createState() => _ExportEditorState();
}

class _ExportEditorState extends State<ExportEditor> {
  ExportFormat format = ExportFormat.csv;
  bool busy = false;
  String? error;

  Future<void> export() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await saveJournalExport(widget.journal, format);
      if (!mounted) return;
      if (saved) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(const SnackBar(content: Text('Export saved.')));
      } else {
        setState(() => busy = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Could not export. Your journal is unchanged. Try another location.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AbsorbPointer(
      absorbing: busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Export data', style: display(28))),
              IconButton(
                tooltip: 'Close',
                onPressed: busy ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Includes all saved periods, symptoms, moods, and your cycle setting. Dates use YYYY-MM-DD; ongoing periods have no end date.',
            style: small,
          ),
          const SizedBox(height: 18),
          SegmentedButton<ExportFormat>(
            showSelectedIcon: false,
            segments: [
              for (final value in ExportFormat.values)
                ButtonSegment(value: value, label: Text(value.label)),
            ],
            selected: {format},
            onSelectionChanged: busy
                ? null
                : (value) => setState(() => format = value.single),
          ),
          const SizedBox(height: 12),
          Text(format.detail, style: small),
          const SizedBox(height: 20),
          const Text('Protect your exported file', style: heading),
          const SizedBox(height: 8),
          const Text(
            'Exports are not encrypted. Anyone with access to the file can read your health data. Choose a location you trust; cloud folders may upload it.',
            style: small,
          ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : () => export(),
            child: Text(busy ? 'Exporting...' : 'Choose where to save'),
          ),
        ],
      ),
    ),
  );
}
