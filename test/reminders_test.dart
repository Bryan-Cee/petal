import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petal/journal.dart';
import 'package:petal/reminders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('petal/reminders');
  const reminders = DeviceReminders();
  final now = DateTime.utc(2024, 7, 5);
  var journal = const Journal.empty().withReminders(true);
  for (var i = 0; i < 4; i++) {
    final start = DateTime.utc(2024, 7, 1).subtract(Duration(days: 28 * i));
    journal = journal.withPeriod(
      Period(start, start.add(const Duration(days: 4))),
      now,
    );
  }
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test('scheduling sends only local dates, never health details in a notification payload', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'schedule');
          expect(call.arguments, {
            'days': ['2024-07-10', '2024-07-15'],
          });
          return true;
        });
    expect(await reminders.synchronize(journal, now), isTrue);
  });

  test(
    'disabling reminders or deleting history cancels the device schedule',
    () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls++;
            expect(call.arguments, {'days': <String>[]});
            return true;
          });
      await reminders.synchronize(journal.withReminders(false), now);
      await reminders.synchronize(const Journal.empty(), now);
      expect(calls, 2);
    },
  );

  test(
    'permission denial is explicit and never schedules notifications',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'permission');
            return false;
          });
      expect(await reminders.requestPermission(), isFalse);
    },
  );
}
