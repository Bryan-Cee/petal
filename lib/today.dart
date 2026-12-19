import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'calendar.dart';
import 'design.dart';
import 'editors.dart';
import 'fertility_view.dart';
import 'journal.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({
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
  Widget build(BuildContext context) {
    final last = journal.latest;
    final active = last != null && last.end == null;
    final next = journal.nextStart(now);
    final remaining = next?.difference(now).inDays;
    final String label;
    final String title;
    final String detail;
    if (last == null) {
      label = 'YOUR FIRST ENTRY';
      title = 'Let’s get started';
      detail =
          'Add your most recent period to see your next estimated start date.';
    } else if (active) {
      label = 'ON YOUR PERIOD';
      title = 'Day ${last.duration(now)}';
      detail =
          'Started ${longDate.format(last.start)}'
          '${next == null ? '' : '\nNext period estimated for ${shortDate.format(next)}'}';
    } else {
      label = 'CYCLE DAY ${now.difference(last.start).inDays + 1}';
      title = switch (remaining) {
        null => 'No estimate yet',
        0 => 'Due today',
        < 0 => '${days(-remaining)} past',
        _ => 'In ${days(remaining)}',
      };
      detail = next == null
          ? 'Check your dates and usual cycle length.'
          : '${remaining! < 0 ? 'Estimated start was' : 'Next period estimated for'} ${shortDate.format(next)}';
    }

    return ListView(
      key: const PageStorageKey('today'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        Text(
          DateFormat.MMMMEEEEd().format(now),
          textAlign: TextAlign.center,
          style: small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 1; i <= 7; i++)
              Expanded(
                child: DayButton(
                  date: now.add(Duration(days: i - now.weekday)),
                  journal: journal,
                  now: now,
                  selected: now,
                  onSelect: openDate,
                  showWeekday: true,
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        BloomPanel(
          child: Column(
            children: [
              Text(label, style: eyebrow, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(
                title,
                style: display(last == null ? 36 : 43),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: small.copyWith(color: plum),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: plum),
                icon: Icon(
                  active ? Icons.check_rounded : Icons.water_drop_outlined,
                  size: 19,
                ),
                label: Text(
                  active
                      ? 'End period'
                      : last?.end == now
                      ? 'Edit period'
                      : 'Log period',
                ),
                onPressed: () => showEditor(
                  context,
                  PeriodEditor(
                    journal: journal,
                    now: now,
                    date: now,
                    save: save,
                    period: journal.periodOn(now, now),
                    ending: active,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('Daily check-in', style: heading),
        const SizedBox(height: 12),
        CheckInCard(journal: journal, date: now, now: now, save: save),
        const SizedBox(height: 16),
        FertilityCard(journal: journal, now: now),
        const SizedBox(height: 16),
        if (last != null) ...[
          Panel(
            onTap: () => showEditor(
              context,
              PeriodEditor(
                journal: journal,
                period: last,
                now: now,
                date: last.start,
                save: save,
              ),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 23,
                  backgroundColor: blush,
                  foregroundColor: berry,
                  child: Icon(Icons.water_drop_outlined),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        active ? 'Current period' : 'Last period',
                        style: heading,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${shortDate.format(last.start)} · ${days(last.duration(now))}${active ? ' so far' : ''}',
                        style: small,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.edit_outlined, color: berry),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${journal.periods.length == 1 ? 'Using your usual cycle' : 'Recent median cycle'}: ${days(journal.estimatedLength)}. '
            'Estimates can vary. Not for contraception.',
            textAlign: TextAlign.center,
            style: small,
          ),
        ] else
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: muted),
              SizedBox(width: 6),
              Flexible(
                child: Text('Encrypted on this device only', style: small),
              ),
            ],
          ),
      ],
    );
  }
}
