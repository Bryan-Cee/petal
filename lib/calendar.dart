import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'editors.dart';
import 'fertility.dart';
import 'journal.dart';

class DayButton extends StatelessWidget {
  const DayButton({
    super.key,
    required this.date,
    required this.journal,
    required this.now,
    required this.selected,
    required this.onSelect,
    this.showWeekday = false,
  });
  final DateTime date;
  final Journal journal;
  final DateTime now;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final bool showWeekday;

  @override
  Widget build(BuildContext context) {
    final period = journal.periodOn(date, now) != null;
    final checkIn = journal.symptoms.containsKey(date);
    final estimate = date == journal.nextStart(now);
    final fertility = estimateFertility(journal, now);
    final fertile = fertility?.contains(date) ?? false;
    final ovulation = date == fertility?.ovulation;
    final chosen = date == selected;
    final label = [
      fullDate.format(date),
      if (date == now) 'Today',
      if (period) 'Period',
      if (checkIn) 'Check-in',
      if (estimate) 'Estimated start',
      if (fertile) 'Estimated fertile day',
      if (ovulation) 'Estimated ovulation',
    ].join(', ');
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      onTap: () => onSelect(date),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onSelect(date),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showWeekday)
              Text(DateFormat.E().format(date).substring(0, 1), style: small),
            const SizedBox(height: 3),
            Container(
              alignment: Alignment.center,
              constraints: const BoxConstraints(minHeight: 38, minWidth: 38),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: chosen
                    ? plum
                    : period
                    ? blush
                    : fertile
                    ? mint
                    : null,
                border: estimate || ovulation
                    ? Border.all(color: estimate ? berry : teal, width: 2)
                    : null,
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: date == now || chosen || period
                      ? FontWeight.w700
                      : FontWeight.w400,
                  decoration: date == now && !chosen
                      ? TextDecoration.underline
                      : null,
                  color: chosen
                      ? Colors.white
                      : period || estimate
                      ? berry
                      : ink,
                ),
              ),
            ),
            SizedBox(
              height: 9,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (period) const _Dot(berry),
                  if (checkIn) const _Dot(teal),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class CalendarPage extends StatelessWidget {
  const CalendarPage({
    super.key,
    required this.journal,
    required this.now,
    required this.save,
    required this.selected,
    required this.select,
  });
  final Journal journal;
  final DateTime now;
  final SaveJournal save;
  final DateTime selected;
  final ValueChanged<DateTime> select;

  void move(int offset) {
    final last = DateTime.utc(selected.year, selected.month + offset + 1, 0);
    if (last.year >= 1900 && last.year <= now.year + 10) {
      select(
        DateTime.utc(last.year, last.month, math.min(last.day, selected.day)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(selected.year, selected.month);
    final count = DateTime.utc(first.year, first.month + 1, 0).day;
    final offset = first.weekday - 1;
    final period = journal.periodOn(selected, now);
    final estimated = journal.nextStart(now) == selected;
    final fertility = estimateFertility(journal, now);
    final fertile = fertility?.contains(selected) ?? false;
    final ovulation = selected == fertility?.ovulation;
    final future = selected.isAfter(now);
    return ListView(
      key: const PageStorageKey('calendar'),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      children: [
        GestureDetector(
          onHorizontalDragEnd: (drag) {
            if ((drag.primaryVelocity ?? 0).abs() > 100) {
              move(drag.primaryVelocity! < 0 ? 1 : -1);
            }
          },
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => move(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM().format(selected),
                      textAlign: TextAlign.center,
                      style: heading,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => move(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final day in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                    Expanded(
                      child: Center(child: Text(day, style: small)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (var week = 0; week < offset + count; week += 7)
                Row(
                  children: [
                    for (var i = week; i < week + 7; i++)
                      Expanded(
                        child: i < offset || i >= offset + count
                            ? const SizedBox.shrink()
                            : DayButton(
                                date: first.add(Duration(days: i - offset)),
                                journal: journal,
                                now: now,
                                selected: selected,
                                onSelect: select,
                              ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Wrap(
          spacing: 14,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Dot(berry),
                Text(' Period', style: small),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Dot(teal),
                Text(' Check-in', style: small),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle_outlined, color: berry, size: 14),
                Text(' Estimate', style: small),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, color: teal, size: 14),
                Text(' Fertile estimate', style: small),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle_outlined, color: teal, size: 14),
                Text(' Ovulation estimate', style: small),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Calendar estimates cannot confirm ovulation or rule out pregnancy on other days. Do not use them for contraception.',
          style: small,
          textAlign: TextAlign.center,
        ),
        const Divider(height: 34),
        Text(fullDate.format(selected), style: heading),
        const SizedBox(height: 10),
        if (estimated)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Estimated period start. The actual date can vary.',
              style: small,
            ),
          ),
        if (fertile)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              ovulation
                  ? 'Estimated ovulation day. Actual timing can vary; ovulation is not confirmed.'
                  : 'Estimated fertile day. Pregnancy may be more likely around this time, but is also possible outside these days.',
              style: small,
            ),
          ),
        if (future && !estimated)
          const Text('You can log this day when it arrives.', style: small),
        if (!future) ...[
          Panel(
            color: blush,
            onTap: () => showEditor(
              context,
              PeriodEditor(
                journal: journal,
                now: now,
                period: period,
                date: selected,
                save: save,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.water_drop_outlined, color: berry),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    period == null
                        ? 'Log period'
                        : 'Period day ${selected.difference(period.start).inDays + 1}',
                    style: heading,
                  ),
                ),
                Icon(
                  period == null ? Icons.add_rounded : Icons.edit_outlined,
                  color: berry,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CheckInCard(journal: journal, date: selected, now: now, save: save),
        ],
      ],
    );
  }
}
