import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petal/export.dart';
import 'package:petal/journal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2024, 5, 31);
  final journal = const Journal.empty()
      .withReminders(true)
      .withLength(31)
      .withPeriod(
        Period(DateTime.utc(2024, 4, 1), DateTime.utc(2024, 4, 5)),
        now,
      )
      .withPeriod(Period(now), now)
      .withSymptoms(now, {Symptom.happy, Symptom.cramps}, now)
      .withSymptoms(DateTime.utc(2024, 4, 2), Symptom.values.toSet(), now);

  test('JSON preserves every saved value and the ongoing period', () {
    final before = jsonEncode(journal);
    final exported = jsonDecode(
      journalExport(journal, ExportFormat.json),
    ) as Map<String, dynamic>;
    expect(Journal.fromJson(exported).toJson(), journal.toJson());
    expect(exported['periods'], [
      ['2024-05-31'],
      ['2024-04-01', '2024-04-05'],
    ]);
    expect(jsonEncode(journal), before);
    expect(
      Journal.fromJson(
        jsonDecode(journalExport(const Journal.empty(), ExportFormat.json)),
      ).toJson(),
      const Journal.empty().toJson(),
    );
  });

  test(
    'CSV includes settings, completed and ongoing periods, and every check-in',
    () {
      final before = jsonEncode(journal);
      final csv = journalExport(journal, ExportFormat.csv);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv.endsWith('\r\n'), isTrue);
      final rows = csv
          .substring(1)
          .trimRight()
          .split('\r\n')
          .map(
            (line) => line
                .split(',')
                .map((cell) => cell.substring(1, cell.length - 1))
                .toList(),
          )
          .toList();
      final columns = rows.first;
      final records = [
        for (final row in rows.skip(1)) Map.fromIterables(columns, row),
      ];
      expect(rows.every((row) => row.length == columns.length), isTrue);
      expect(records.map((row) => row['record_type']), [
        'settings',
        'period',
        'period',
        'check_in',
        'check_in',
      ]);
      expect(records[0]['usual_cycle_length_days'], '31');
      expect(records[0]['fertility_reminders'], 'true');
      expect(records[1]['start_date'], '2024-04-01');
      expect(records[1]['end_date'], '2024-04-05');
      expect(records[1]['ongoing'], 'false');
      expect(records[2]['start_date'], '2024-05-31');
      expect(records[2]['end_date'], '');
      expect(records[2]['ongoing'], 'true');
      for (final symptom in Symptom.values) {
        expect(records[1][symptom.name], '');
        expect(records[3][symptom.name], 'true');
        expect(
          records[4][symptom.name],
          '${symptom == Symptom.cramps || symptom == Symptom.happy}',
        );
      }
      expect(records[3]['start_date'], '2024-04-02');
      expect(records[4]['start_date'], '2024-05-31');
      expect(jsonEncode(journal), before);
    },
  );

  test('an empty CSV still exports a header and the saved cycle setting', () {
    final csv = journalExport(
      const Journal.empty().withLength(30),
      ExportFormat.csv,
    );
    expect(csv.split('\r\n'), hasLength(3));
    expect(csv, contains('"settings","","","","30"'));
    expect(csv, isNot(contains('"period"')));
    expect(csv, isNot(contains('"check_in"')));
  });

  for (final format in ExportFormat.values) {
    test(
      'the platform receives a named ${format.label} file and returns cancellation',
      () async {
        const channel = MethodChannel('petal/storage');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'exportJournal');
              expect(call.arguments, {
                'fileName': 'petal-${dateKey(today())}.${format.name}',
                'mimeType': format.mimeType,
                'bytes': utf8.encode(journalExport(journal, format)),
              });
              return false;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        expect(await saveJournalExport(journal, format), isFalse);
      },
    );
  }
}
