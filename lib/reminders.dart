import 'package:flutter/services.dart';

import 'fertility.dart';
import 'journal.dart';

abstract interface class JournalReminders {
  Future<bool> requestPermission();
  Future<bool> synchronize(Journal journal, DateTime now);
  Future<void> openSettings();
}

class DeviceReminders implements JournalReminders {
  const DeviceReminders();
  static const _channel = MethodChannel('petal/reminders');

  @override
  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('permission') ?? false;

  @override
  Future<bool> synchronize(Journal journal, DateTime now) async =>
      await _channel.invokeMethod<bool>('schedule', {
        'days': [
          for (final date in fertilityReminderDates(journal, now))
            dateKey(date),
        ],
      }) ??
      false;

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');
}
