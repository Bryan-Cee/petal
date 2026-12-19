import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petal/journal.dart';
import 'package:petal/storage.dart';

void main() {
  final now = DateTime.utc(2024, 5, 31);
  DateTime day(int offset) => now.subtract(Duration(days: offset));
  const empty = Journal.empty();

  test(
    'estimates use start dates, not bleeding duration or the current date',
    () {
      final start = DateTime.utc(2024, 2, 1);
      final first = empty
          .withLength(28)
          .withPeriod(Period(start, DateTime.utc(2024, 2, 5)), now);
      expect(first.nextStart(now), DateTime.utc(2024, 2, 29));
      final next = first
          .withPeriod(Period(day(2)), now)
          .withPeriod(Period(day(33), day(29)), now)
          .withPeriod(Period(day(62), day(59)), now);
      expect(next.cycleLength(1), 31);
      expect(next.cycleLength(2), 29);
      expect(next.estimatedLength, 31);
      expect(next.nextStart(now), day(-29));
      expect(next.periodOn(day(-1), now), isNull);
      expect(next.latest!.duration(now), 3);
    },
  );

  test(
    'editing or deleting an entry recalculates cycles without losing symptoms',
    () {
      final period = Period(day(40), day(38));
      final journal = empty
          .withPeriod(period, now)
          .withPeriod(Period(day(10), day(6)), now)
          .withSymptoms(day(39), {Symptom.fatigue}, now);
      final edited = journal.withPeriod(
        Period(day(38), day(35)),
        now,
        replacing: period,
      );
      expect(edited.estimatedLength, 28);
      expect(journal.estimatedLength, 30);
      final updated = edited.without(edited.latest!);
      expect(updated.nextStart(now), day(10));
      expect(updated.symptoms[day(39)], {Symptom.fatigue});
      expect(updated.withSymptoms(day(39), {}, now).symptoms, isEmpty);
    },
  );

  test('rejects future, inverted, adjacent and overlapping dates, including an ongoing period', () {
    final journal = empty.withPeriod(Period(day(4)), now);
    for (final invalid in [
      Period(day(-1)),
      Period(day(7), day(-1)),
      Period(day(9), day(10)),
      Period(day(7), day(5)),
      Period(day(9), day(2)),
      Period(day(1)),
    ]) {
      expect(() => journal.withPeriod(invalid, now), throwsFormatException);
    }
    expect(
      () => journal.withSymptoms(day(-1), {Symptom.calm}, now),
      throwsArgumentError,
    );
    expect(
      journal.withPeriod(Period(day(9), day(6)), now).periods,
      hasLength(2),
    );
  });

  test(
    'encrypted journal survives reopening and refuses damaged data',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final temp = await Directory.systemTemp.createTemp('petal-store-');
      addTearDown(() => temp.delete(recursive: true));
      LocalStore open() => LocalStore(directory: () async => temp);
      final journal = empty
          .withReminders(true)
          .withLength(30)
          .withPeriod(Period(day(30), day(26)), now)
          .withPeriod(Period(now), now)
          .withSymptoms(now, {Symptom.cramps, Symptom.happy}, now);
      await open().save(journal);
      final reopened = await open().load();
      expect(reopened.toJson(), journal.toJson());
      expect(reopened.periodOn(now, now)!.end, isNull);
      final file = temp.listSync().single as File;
      final bytes = await file.readAsBytes();
      expect(
        utf8.decode(bytes, allowMalformed: true),
        isNot(contains('cramps')),
      );
      bytes[0] ^= 1;
      await file.writeAsBytes(bytes);
      await expectLater(open().load(), throwsA(anything));
      expect(await file.readAsBytes(), bytes);
    },
  );
}
