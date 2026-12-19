import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:petal/calendar.dart';
import 'package:petal/fertility.dart';
import 'package:petal/fertility_view.dart';
import 'package:petal/journal.dart';

void main() {
  final now = DateTime.utc(2024, 7, 10);
  final start = DateTime.utc(2024, 7, 1);
  Journal history(List<int> lengths, {bool ongoing = false}) {
    var date = start;
    var journal = const Journal.empty().withPeriod(
      Period(date, ongoing ? null : date.add(const Duration(days: 4))),
      now,
    );
    for (final length in lengths) {
      date = date.subtract(Duration(days: length));
      journal = journal.withPeriod(
        Period(date, date.add(const Duration(days: 4))),
        now,
      );
    }
    return journal;
  }

  test('estimates use observed median cycle intervals and calendar days', () {
    final journal = history([27, 28, 30]).withLength(100);
    final estimate = estimateFertility(journal, now)!;
    expect(estimate.nextPeriod, DateTime.utc(2024, 7, 29));
    expect(estimate.ovulation, DateTime.utc(2024, 7, 15));
    expect(estimate.firstDay, DateTime.utc(2024, 7, 10));
    expect(estimate.lastDay, DateTime.utc(2024, 7, 16));
    expect(estimate.contains(estimate.firstDay), isTrue);
    expect(estimate.contains(estimate.lastDay), isTrue);
    expect(
      estimate.contains(estimate.firstDay.subtract(const Duration(days: 1))),
      isFalse,
    );
    expect(
      estimate.contains(estimate.lastDay.add(const Duration(days: 1))),
      isFalse,
    );
  });

  test(
    'insufficient, irregular, ongoing and stale history produce no estimate',
    () {
      for (final journal in [
        const Journal.empty(),
        history([28, 28]),
        history([28, 28, 28], ongoing: true),
        history([20, 28, 28]),
        history([28, 28, 36]),
        history([21, 28, 29]),
        history([21, 21, 21]),
      ]) {
        expect(estimateFertility(journal, now), isNull);
      }
      final journal = history([28, 28, 28]);
      expect(estimateFertility(journal, DateTime.utc(2024, 7, 30)), isNull);
      expect(estimateFertility(journal, DateTime.utc(2024, 6, 30)), isNull);
      expect(estimateFertility(history([35, 35, 35]), now), isNotNull);
      expect(estimateFertility(history([27, 28, 34]), now), isNotNull);
    },
  );

  test('fertility and period forecasts use the same recent median with longer history', () {
    final journal = history([28, 28, 28, 34, 34, 34]);
    final estimate = estimateFertility(journal, now)!;
    expect(estimate.nextPeriod, journal.nextStart(now));
    expect(estimate.nextPeriod, DateTime.utc(2024, 8, 1));
    expect(estimate.ovulation, DateTime.utc(2024, 7, 18));
    expect(estimateFertility(history([28, 28, 28, 40]), now), isNull);
  });

  test(
    'reminders default off and only cover remaining days in the observed cycle',
    () {
      final journal = history([28, 28, 28]);
      expect(fertilityReminderDates(journal, now), isEmpty);
      final enabled = journal.withReminders(true);
      expect(fertilityReminderDates(enabled, now), [
        DateTime.utc(2024, 7, 10),
        DateTime.utc(2024, 7, 15),
      ]);
      expect(fertilityReminderDates(enabled, DateTime.utc(2024, 7, 11)), [
        DateTime.utc(2024, 7, 15),
      ]);
      expect(
        fertilityReminderDates(enabled, DateTime.utc(2024, 7, 16)),
        isEmpty,
      );
      expect(
        fertilityReminderDates(enabled, DateTime.utc(2024, 7, 30)),
        isEmpty,
      );
      expect(
        fertilityReminderDates(enabled.withReminders(false), now),
        isEmpty,
      );
      expect(
        fertilityReminderDates(const Journal.empty().withReminders(true), now),
        isEmpty,
      );
    },
  );

  test(
    'reminder preference is backward compatible and survives journal edits',
    () {
      final old = history([28, 28, 28]).toJson()..remove('fertilityReminders');
      expect(Journal.fromJson(old).fertilityReminders, isFalse);
      final journal = history([28, 28, 28]).withReminders(true);
      expect(Journal.fromJson(journal.toJson()).fertilityReminders, isTrue);
      expect(journal.withLength(29).fertilityReminders, isTrue);
      expect(
        journal.withSymptoms(now, {Symptom.calm}, now).fertilityReminders,
        isTrue,
      );
      expect(journal.without(journal.latest!).fertilityReminders, isTrue);
      expect(
        journal
            .withPeriod(
              Period(start, DateTime.utc(2024, 7, 6)),
              now,
              replacing: journal.latest,
            )
            .fertilityReminders,
        isTrue,
      );
    },
  );

  testWidgets('the card gives the next step and explains limits on demand', (
    tester,
  ) async {
    Future<void> showCard(Journal journal, DateTime date) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FertilityCard(journal: journal, now: date),
        ),
      ),
    );

    await showCard(history([28, 28]), now);
    expect(find.textContaining('Log 1 more period start'), findsOneWidget);
    expect(find.textContaining('Hormonal contraception'), findsNothing);
    await tester.tap(find.byTooltip('How fertility estimates work'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hormonal contraception'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hormonal contraception'), findsNothing);

    await showCard(history([28, 28, 28], ongoing: true), now);
    expect(find.textContaining('Add the end date'), findsOneWidget);
    await showCard(history([28, 28, 36]), now);
    expect(find.textContaining('No estimate this cycle'), findsOneWidget);
    await showCard(history([28, 28, 28]), DateTime.utc(2024, 7, 30));
    expect(find.textContaining('consider a pregnancy test'), findsOneWidget);
    expect(find.text('Ovulation'), findsNothing);
  });

  testWidgets(
    'dates and caution stay readable at large text sizes outside the window',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SingleChildScrollView(
                child: SizedBox(
                  width: 280,
                  child: FertilityCard(
                    journal: history([28, 28, 28]),
                    now: DateTime.utc(2024, 7, 17),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('may be more likely today'), findsNothing);
      expect(
        find.textContaining('possible outside this window'),
        findsOneWidget,
      );
      expect(find.text('Jul 15'), findsOneWidget);
    },
  );

  testWidgets(
    'fertile days and ovulation are labeled as estimates with safety limits',
    (tester) async {
      final journal = history([28, 28, 28]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FertilityCard(journal: journal, now: now),
          ),
        ),
      );
      expect(find.text('Jul 10 to Jul 16'), findsOneWidget);
      expect(find.text('Jul 15'), findsOneWidget);
      expect(find.textContaining('may be more likely today'), findsOneWidget);
      expect(find.textContaining('Not for contraception'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CalendarPage(
              journal: journal,
              now: now,
              selected: DateTime.utc(2024, 7, 15),
              save: (_) async {},
              select: (_) {},
            ),
          ),
        ),
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label?.contains('Estimated ovulation') ??
                  false),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('ovulation is not confirmed'), findsOneWidget);
      expect(
        find.textContaining('rule out pregnancy on other days'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
