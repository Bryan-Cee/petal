import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:petal/journal.dart';
import 'package:petal/main.dart';
import 'package:petal/storage.dart';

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

void main() {
  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<_TestStore> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _TestStore();
    await tester.pumpWidget(PetalApp(store: store));
    await tester.pumpAndSettle();
    return store;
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
}
