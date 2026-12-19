import 'journal.dart';

class FertilityEstimate {
  const FertilityEstimate(this.ovulation, this.nextPeriod);
  final DateTime ovulation;
  final DateTime nextPeriod;

  DateTime get firstDay => ovulation.subtract(const Duration(days: 5));
  DateTime get lastDay => ovulation.add(const Duration(days: 1));

  bool contains(DateTime date) =>
      !date.isBefore(firstDay) && !date.isAfter(lastDay);
}

FertilityEstimate? estimateFertility(Journal journal, DateTime now) {
  if (journal.periods.length < 4 || journal.latest!.end == null) return null;
  final lengths = [
    for (var i = 1; i < journal.periods.length && i <= 6; i++)
      journal.cycleLength(i)!,
  ]..sort();
  // Conservative eligibility checks, not clinically validated accuracy cutoffs.
  if (lengths.first < 21 ||
      lengths.last > 35 ||
      lengths.last - lengths.first > 7) {
    return null;
  }
  final next = journal.latest!.start.add(
    Duration(days: journal.estimatedLength),
  );
  if (now.isBefore(journal.latest!.start) || now.isAfter(next)) return null;
  final estimate = FertilityEstimate(
    next.subtract(const Duration(days: 14)),
    next,
  );
  if (!journal.latest!.end!.isBefore(estimate.firstDay)) return null;
  return estimate;
}

List<DateTime> fertilityReminderDates(Journal journal, DateTime now) {
  if (!journal.fertilityReminders) return const [];
  final estimate = estimateFertility(journal, now);
  if (estimate == null) return const [];
  return [
    for (final date in [estimate.firstDay, estimate.ovulation])
      if (!date.isBefore(now)) date,
  ];
}
