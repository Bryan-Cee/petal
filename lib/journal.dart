// A date is the user's calendar day, not an instant. UTC keeps day math
// independent of daylight saving and preserves dates across time zones.
DateTime dayOf(DateTime date) => DateTime.utc(date.year, date.month, date.day);

DateTime today() => dayOf(DateTime.now());

String dateKey(DateTime date) => date.toIso8601String().split('T').first;

DateTime _readDate(String value) => DateTime.parse('${value}T00:00:00Z');

enum Symptom {
  cramps('Cramps'),
  headache('Headache'),
  bloating('Bloating'),
  fatigue('Fatigue'),
  backache('Backache'),
  tenderBreasts('Tender breasts'),
  acne('Acne'),
  nausea('Nausea'),
  cravings('Cravings'),
  calm('Calm'),
  happy('Happy'),
  irritable('Irritable'),
  anxious('Anxious'),
  sad('Sad'),
  sensitive('Sensitive');

  const Symptom(this.label);
  final String label;
}

class Period {
  const Period(this.start, [this.end]);

  final DateTime start;
  final DateTime? end;

  int duration(DateTime now) => (end ?? now).difference(start).inDays + 1;

  bool contains(DateTime date, DateTime now) =>
      !date.isBefore(start) && !date.isAfter(end ?? now);
}

class Journal {
  const Journal._(
    this.periods,
    this.symptoms,
    this.usualLength, [
    this.fertilityReminders = false,
  ]);
  const Journal.empty() : this._(const [], const {}, 28);

  // Most recent first. Only the newest period may be ongoing.
  final List<Period> periods;
  final Map<DateTime, Set<Symptom>> symptoms;
  final int usualLength;
  final bool fertilityReminders;

  Period? get latest => periods.firstOrNull;

  Period? periodOn(DateTime date, DateTime now) =>
      periods.where((p) => p.contains(date, now)).firstOrNull;

  int? cycleLength(int index) => index == 0
      ? null
      : periods[index - 1].start.difference(periods[index].start).inDays;

  int get estimatedLength {
    if (periods.length < 2) return usualLength;
    final lengths = [
      for (var i = 1; i < periods.length && i <= 6; i++) cycleLength(i)!,
    ]..sort();
    final mid = lengths.length ~/ 2;
    return ((lengths[mid] + lengths[(lengths.length - 1) ~/ 2]) / 2).round();
  }

  DateTime? nextStart(DateTime now) {
    final period = latest;
    if (period == null) return null;
    final estimate = period.start.add(Duration(days: estimatedLength));
    return estimate.isAfter(period.end ?? now) ? estimate : null;
  }

  Journal withLength(int days) {
    if (days < 1 || days > 365) throw RangeError.range(days, 1, 365);
    return Journal._(periods, symptoms, days, fertilityReminders);
  }

  Journal withReminders(bool enabled) =>
      Journal._(periods, symptoms, usualLength, enabled);

  Journal withSymptoms(DateTime date, Set<Symptom> values, DateTime now) {
    if (date.isAfter(now)) throw ArgumentError('Choose today or a past day.');
    final updated = Map.of(symptoms);
    if (values.isEmpty) {
      updated.remove(date);
    } else {
      updated[date] = Set.unmodifiable(values);
    }
    return Journal._(
      periods,
      Map.unmodifiable(updated),
      usualLength,
      fertilityReminders,
    );
  }

  Journal without(Period period) => Journal._(
    List.unmodifiable(periods.where((p) => p != period)),
    symptoms,
    usualLength,
    fertilityReminders,
  );

  Journal withPeriod(Period entry, DateTime now, {Period? replacing}) {
    final end = entry.end ?? now;
    if (entry.start.isAfter(end) || end.isAfter(now)) {
      throw const FormatException(
        'Check the dates. Both must be today or earlier, in order.',
      );
    }
    final updated = periods.where((p) => p != replacing).toList();
    for (final p in updated) {
      if (entry.start.difference(p.end ?? now).inDays <= 1 &&
          p.start.difference(end).inDays <= 1) {
        throw const FormatException(
          'These dates touch or overlap another period. Edit that period or leave at least one day between them.',
        );
      }
    }
    updated.add(entry);
    updated.sort((a, b) => b.start.compareTo(a.start));
    return Journal._(
      List.unmodifiable(updated),
      symptoms,
      usualLength,
      fertilityReminders,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'usualLength': usualLength,
    'fertilityReminders': fertilityReminders,
    'periods': [
      for (final period in periods)
        [dateKey(period.start), if (period.end != null) dateKey(period.end!)],
    ],
    'symptoms': {
      for (final entry in symptoms.entries)
        dateKey(entry.key): [for (final s in entry.value) s.name],
    },
  };

  factory Journal.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown journal format');
    }
    return Journal._(
      List.unmodifiable([
        for (final pair in json['periods'] as List)
          Period(
            _readDate(pair[0]),
            pair.length == 2 ? _readDate(pair[1]) : null,
          ),
      ]),
      Map.unmodifiable({
        for (final e in (json['symptoms'] as Map<String, dynamic>).entries)
          _readDate(e.key): Set<Symptom>.unmodifiable([
            for (final name in e.value as List) Symptom.values.byName(name),
          ]),
      }),
      json['usualLength'] as int,
      json['fertilityReminders'] as bool? ?? false,
    );
  }
}
