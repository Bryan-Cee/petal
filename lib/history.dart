import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'editors.dart';
import 'journal.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    required this.journal,
    required this.now,
    required this.save,
    required this.openDate,
  });
  final Journal journal;
  final DateTime now;
  final SaveJournal save;
  final ValueChanged<DateTime> openDate;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  bool cycles = true;

  @override
  Widget build(BuildContext context) {
    final journal = widget.journal;
    final dates = journal.symptoms.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final count = cycles ? journal.periods.length : dates.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Cycles')),
              ButtonSegment(value: false, label: Text('Check-ins')),
            ],
            selected: {cycles},
            onSelectionChanged: (value) => setState(() => cycles = value.first),
          ),
        ),
        Expanded(
          child: ListView.separated(
            key: ValueKey(cycles),
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
            itemCount: count + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              if (count == 0) {
                return BloomPanel(
                  child: Column(
                    children: [
                      const Blossom(54),
                      const SizedBox(height: 16),
                      Text(
                        cycles ? 'Your cycles' : 'Your check-ins',
                        style: display(28),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        cycles
                            ? 'Add a past period from the calendar to start your history.'
                            : 'Choose a date in the calendar to record symptoms or mood.',
                        style: small,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => widget.openDate(widget.now),
                        child: const Text('Open calendar'),
                      ),
                    ],
                  ),
                );
              }
              if (i == 0) {
                if (!cycles) {
                  return const Text('Recent check-ins', style: heading);
                }
                return Panel(
                  color: mint,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        journal.periods.length == 1
                            ? 'Usual cycle length'
                            : 'Recent median cycle',
                        style: small,
                      ),
                      Text(days(journal.estimatedLength), style: display(32)),
                      const SizedBox(height: 4),
                      Text(
                        journal.periods.length == 1
                            ? 'Log another period to measure your cycle.'
                            : 'Based on the last ${(count - 1).clamp(1, 6)} completed ${count == 2 ? 'cycle' : 'cycles'}.',
                        style: small,
                      ),
                    ],
                  ),
                );
              }
              if (!cycles) {
                final date = dates[i - 1];
                return Panel(
                  onTap: () => widget.openDate(date),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fullDate.format(date), style: heading),
                            Text(
                              journal.symptoms[date]!
                                  .map((s) => s.label)
                                  .join(' · '),
                              style: small,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                );
              }
              final period = journal.periods[i - 1];
              final length = journal.cycleLength(i - 1);
              final duration = period.duration(widget.now);
              final elapsed =
                  length ?? widget.now.difference(period.start).inDays + 1;
              return Panel(
                onTap: () => showEditor(
                  context,
                  PeriodEditor(
                    journal: journal,
                    date: period.start,
                    now: widget.now,
                    save: widget.save,
                    period: period,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            length == null
                                ? 'Current cycle · Day $elapsed'
                                : '${days(length)} cycle',
                            style: heading,
                          ),
                        ),
                        const Icon(Icons.edit_outlined, color: berry, size: 20),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${longDate.format(period.start)} – ${length == null ? 'today' : longDate.format(journal.periods[i - 2].start.subtract(const Duration(days: 1)))}',
                      style: small,
                    ),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: (duration / elapsed).clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      color: berry,
                      backgroundColor: blush,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Period: ${days(duration)}${period.end == null ? ' so far' : ''}',
                      style: small,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
