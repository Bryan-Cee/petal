import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'fertility.dart';
import 'journal.dart';

class FertilityCard extends StatelessWidget {
  const FertilityCard({super.key, required this.journal, required this.now});
  final Journal journal;
  final DateTime now;

  String get _noEstimate {
    final next = journal.nextStart(now);
    if (next != null && now.isAfter(next)) {
      return 'Your expected period date has passed. If pregnancy is possible, consider a pregnancy test.';
    }
    if (journal.periods.isEmpty) {
      return 'Log at least 4 period starts for an estimate.';
    }
    final remaining = 4 - journal.periods.length;
    if (remaining == 1) return 'Log 1 more period start for an estimate.';
    if (remaining > 1) {
      return 'Log $remaining more period starts for an estimate.';
    }
    if (journal.latest!.end == null) {
      return 'Add the end date once your period is over.';
    }
    return 'No estimate this cycle. Keep logging your periods.';
  }

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('How fertility estimates work'),
        content: const Text(
          'Petal estimates ovulation about 14 days before your next expected period. The window runs from 5 days before that estimate to 1 day after.\n\n'
          'Log 4 period starts and the end of your latest period. Your last 3 to 6 cycles must be 21 to 35 days long and vary by no more than 7 days. Petal skips windows that overlap your period.\n\n'
          'Dates alone cannot confirm ovulation or pregnancy. Hormonal contraception can change or prevent ovulation. Do not use these estimates for contraception.',
          style: small,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _date(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: small),
      Text(value, style: heading),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final estimate = estimateFertility(journal, now);
    return Stack(
      children: [
        Panel(
          color: mint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 36),
                child: Semantics(
                  header: true,
                  child: const Text('Fertility estimates', style: heading),
                ),
              ),
              if (estimate == null) ...[
                const SizedBox(height: 4),
                Text(_noEstimate, style: small),
              ] else ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 28,
                  runSpacing: 8,
                  children: [
                    _date(
                      'Fertile days',
                      '${shortDate.format(estimate.firstDay)} to ${shortDate.format(estimate.lastDay)}',
                    ),
                    _date('Ovulation', shortDate.format(estimate.ovulation)),
                  ],
                ),
                const SizedBox(height: 12),
                if (estimate.contains(now)) ...[
                  Text(
                    'Pregnancy may be more likely today.',
                    style: small.copyWith(
                      color: teal,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                const Text(
                  'Pregnancy is possible outside this window. Not for contraception.',
                  style: small,
                ),
              ],
            ],
          ),
        ),
        PositionedDirectional(
          top: 6,
          end: 6,
          child: Material(
            type: MaterialType.transparency,
            child: IconButton(
              tooltip: 'How fertility estimates work',
              icon: const Icon(Icons.info_outline_rounded, color: teal),
              onPressed: () => _showDetails(context),
            ),
          ),
        ),
      ],
    );
  }
}
