import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:petal/export.dart';
import 'package:petal/journal.dart';
import 'package:petal/fertility.dart';
import 'package:petal/main.dart';
import 'package:petal/storage.dart';
import 'package:petal/reminders.dart';

class _TestStore implements JournalStore {
  Journal value = const Journal.empty();
  bool fail = false;

  @override
  Future<Journal> load() async => value;

  @override
  Future<void> save(Journal journal) async {
    if (fail) throw StateError('Unavailable');
    value = journal;
  }
}

class _TestReminders implements JournalReminders {
  bool allowed = true;
  bool fail = false;
  int requests = 0;
  final schedules = <List<DateTime>>[];

  @override
  Future<bool> requestPermission() async {
    requests++;
    return allowed;
  }

  @override
  Future<bool> synchronize(Journal journal, DateTime now) async {
    if (fail) throw StateError('Unavailable');
    schedules.add(fertilityReminderDates(journal, now));
    return allowed || !journal.fertilityReminders;
  }

  @override
  Future<void> openSettings() async {}
}

void main() {
  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label, skipOffstage: false).last;
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<_TestStore> launch(
    WidgetTester tester, {
    Journal? journal,
    _TestReminders? reminders,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _TestStore();
    store.value = journal ?? const Journal.empty();
    await tester.pumpWidget(
      PetalApp(store: store, reminders: reminders ?? _TestReminders()),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Journal history() {
    var journal = const Journal.empty();
    for (var i = 0; i < 4; i++) {
      final start = today().subtract(Duration(days: 6 + i * 28));
      journal = journal.withPeriod(
        Period(start, start.add(const Duration(days: 4))),
        today(),
      );
    }
    return journal;
  }

  void mockExport(Future<dynamic> Function(MethodCall) handler) {
    const channel = MethodChannel('petal/storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  testWidgets('start and end a period, then remove it from history', (
    tester,
  ) async {
    final store = await launch(tester);
    await tap(tester, 'Log period');
    await tap(tester, 'Save period');
    expect(find.text('Day 1'), findsOneWidget);
    await tap(tester, 'End period');
    await tap(tester, 'Save period');
    expect(store.value.latest!.end, today());
    expect(find.text('In 28 days'), findsOneWidget);
    await tap(tester, 'History');
    await tap(tester, 'Current cycle · Day 1');
    await tap(tester, 'Delete period');
    await tap(tester, 'Delete');
    expect(store.value.periods, isEmpty);
    expect(find.text('Open calendar'), findsOneWidget);
  });

  testWidgets('a past check-in can be found in history and cleared', (
    tester,
  ) async {
    final store = await launch(tester);
    await tap(tester, 'Calendar');
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tap(tester, '12');
    await tap(tester, 'Log symptoms and mood');
    await tap(tester, 'Cramps');
    await tap(tester, 'Happy');
    await tap(tester, 'Save check-in');
    final date = DateTime.utc(today().year, today().month - 1, 12);
    expect(store.value.symptoms[date], {Symptom.cramps, Symptom.happy});
    await tap(tester, 'History');
    await tap(tester, 'Check-ins');
    await tap(tester, 'Cramps · Happy');
    await tap(tester, 'Your check-in');
    await tap(tester, 'Clear selection');
    await tap(tester, 'Save check-in');
    expect(store.value.symptoms, isEmpty);
  });

  testWidgets('a failed save preserves the draft and permits retry', (
    tester,
  ) async {
    final store = await launch(tester);
    store.fail = true;
    await tap(tester, 'Log period');
    await tap(tester, 'Save period');
    expect(find.textContaining('Not saved'), findsOneWidget);
    expect(store.value.periods, isEmpty);
    store.fail = false;
    await tap(tester, 'Save period');
    expect(store.value.latest!.start, today());
    expect(find.text('End period'), findsOneWidget);
  });

  for (final format in ExportFormat.values) {
    testWidgets('History exports the latest saved data as ${format.label}', (
      tester,
    ) async {
      final store = await launch(tester);
      await tap(tester, 'Log symptoms and mood');
      await tap(tester, 'Cramps');
      await tap(tester, 'Happy');
      await tap(tester, 'Save check-in');
      final before = jsonEncode(store.value);
      var calls = 0;
      mockExport((call) async {
        calls++;
        expect(call.method, 'exportJournal');
        expect(call.arguments['mimeType'], format.mimeType);
        expect(
          call.arguments['bytes'],
          utf8.encode(journalExport(store.value, format)),
        );
        return true;
      });
      await tap(tester, 'History');
      await tester.tap(find.byTooltip('Export data'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Exports are not encrypted'), findsOneWidget);
      await tap(tester, format.label);
      await tap(tester, 'Choose where to save');
      expect(find.text('Export saved.'), findsOneWidget);
      expect(find.byType(ExportEditor), findsNothing);
      expect(calls, 1);
      expect(jsonEncode(store.value), before);
    });
  }

  testWidgets('a cancelled export remains open and can be retried', (
    tester,
  ) async {
    final store = await launch(tester);
    var calls = 0;
    mockExport((_) async => ++calls > 1);
    await tap(tester, 'History');
    await tester.tap(find.byTooltip('Export data'));
    await tester.pumpAndSettle();
    await tap(tester, 'JSON');
    await tap(tester, 'Choose where to save');
    expect(find.byType(ExportEditor), findsOneWidget);
    expect(find.text('Export saved.'), findsNothing);
    expect(find.textContaining('Could not export'), findsNothing);
    await tap(tester, 'Choose where to save');
    expect(find.text('Export saved.'), findsOneWidget);
    expect(calls, 2);
    expect(store.value.toJson(), const Journal.empty().toJson());
  });

  testWidgets(
    'a failed export shows a recoverable error without changing data',
    (tester) async {
      final store = await launch(tester);
      var fail = true;
      mockExport((_) async {
        if (fail) throw PlatformException(code: 'export');
        return true;
      });
      await tap(tester, 'History');
      await tester.tap(find.byTooltip('Export data'));
      await tester.pumpAndSettle();
      await tap(tester, 'Choose where to save');
      expect(
        find.textContaining('Could not export. Your journal is unchanged.'),
        findsOneWidget,
      );
      expect(find.byType(ExportEditor), findsOneWidget);
      expect(store.value.toJson(), const Journal.empty().toJson());
      fail = false;
      await tap(tester, 'Choose where to save');
      expect(find.text('Export saved.'), findsOneWidget);
    },
  );

  testWidgets(
    'an export blocks dismissal and duplicate requests until the picker returns',
    (tester) async {
      await launch(tester);
      final pending = Completer<bool>();
      var calls = 0;
      mockExport((_) {
        calls++;
        return pending.future;
      });
      await tap(tester, 'History');
      await tester.tap(find.byTooltip('Export data'));
      await tester.pumpAndSettle();
      await tap(tester, 'Choose where to save');
      expect(find.text('Exporting...'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Exporting...'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byTooltip('Close'),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ExportEditor), findsOneWidget);
      expect(calls, 1);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Choose where to save'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(ExportEditor), findsNothing);
    },
  );

  testWidgets(
    'reminders require opt-in and are cancelled when all data is deleted',
    (tester) async {
      final reminders = _TestReminders();
      final store = await launch(
        tester,
        journal: history(),
        reminders: reminders,
      );
      expect(reminders.requests, 0);
      expect(reminders.schedules.single, isEmpty);
      await tester.tap(find.byTooltip('Cycle settings'));
      await tester.pumpAndSettle();
      await tap(tester, 'Notify me about estimates');
      expect(reminders.requests, 1);
      expect(store.value.fertilityReminders, isFalse);
      await tap(tester, 'Save');
      expect(store.value.fertilityReminders, isTrue);
      expect(reminders.schedules.last, [
        today().add(const Duration(days: 3)),
        today().add(const Duration(days: 8)),
      ]);
      await tester.tap(find.byTooltip('Cycle settings'));
      await tester.pumpAndSettle();
      await tap(tester, 'Delete all data');
      expect(
        find.textContaining('Exported files must be deleted separately'),
        findsOneWidget,
      );
      await tap(tester, 'Delete');
      expect(store.value.toJson(), const Journal.empty().toJson());
      expect(reminders.schedules.last, isEmpty);
    },
  );

  testWidgets(
    'permission denial keeps reminders off without blocking settings',
    (tester) async {
      final reminders = _TestReminders()..allowed = false;
      final store = await launch(tester, reminders: reminders);
      await tester.tap(find.byTooltip('Cycle settings'));
      await tester.pumpAndSettle();
      await tap(tester, 'Notify me about estimates');
      expect(
        find.textContaining('Notifications are unavailable'),
        findsOneWidget,
      );
      expect(find.text('Open notification settings'), findsOneWidget);
      await tap(tester, 'Save');
      expect(store.value.fertilityReminders, isFalse);
      expect(reminders.requests, 1);
    },
  );

  testWidgets('settings open the privacy policy or show its address', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final urls = <Object?>[];
    var opens = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') urls.add((call.arguments as Map)['url']);
      return opens;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await launch(tester);
    await tester.tap(find.byTooltip('Cycle settings'));
    await tester.pumpAndSettle();
    await tap(tester, 'Privacy policy');
    expect(urls, ['https://iamcee.com/petal/privacy/']);
    expect(find.textContaining('Couldn’t open'), findsNothing);
    opens = false;
    await tap(tester, 'Privacy policy');
    expect(
      find.textContaining('https://iamcee.com/petal/privacy/'),
      findsOneWidget,
    );
  });

  testWidgets(
    'a reminder failure does not misreport a successful journal save',
    (tester) async {
      final reminders = _TestReminders();
      final store = await launch(tester, reminders: reminders);
      reminders.fail = true;
      await tap(tester, 'Log period');
      await tap(tester, 'Save period');
      expect(store.value.latest!.start, today());
      expect(find.textContaining('Not saved'), findsNothing);
      expect(
        find.textContaining('Reminders could not be updated'),
        findsOneWidget,
      );
    },
  );
}
