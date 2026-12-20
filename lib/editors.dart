import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'design.dart';
import 'journal.dart';
import 'reminders.dart';

final privacyPolicy = Uri.https('iamcee.com', '/petal/privacy/');

typedef SaveJournal = Future<void> Function(Journal);

class CheckInCard extends StatelessWidget {
  const CheckInCard({
    super.key,
    required this.journal,
    required this.date,
    required this.now,
    required this.save,
  });
  final Journal journal;
  final DateTime date;
  final DateTime now;
  final SaveJournal save;

  @override
  Widget build(BuildContext context) {
    final symptoms = journal.symptoms[date];
    return Panel(
      onTap: () => showEditor(
        context,
        SymptomEditor(journal: journal, date: date, now: now, save: save),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: mint,
            foregroundColor: teal,
            radius: 23,
            child: Icon(Icons.spa_outlined),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  symptoms == null ? 'How are you feeling?' : 'Your check-in',
                  style: heading,
                ),
                const SizedBox(height: 4),
                Text(
                  symptoms?.map((s) => s.label).join(' · ') ??
                      'Log symptoms and mood',
                  style: small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            symptoms == null ? Icons.add_rounded : Icons.edit_outlined,
            color: teal,
          ),
        ],
      ),
    );
  }
}

Future<void> showEditor(BuildContext context, Widget editor) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: paper,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            child: editor,
          ),
        ),
      ),
    );

class _Form extends StatefulWidget {
  const _Form({
    required this.title,
    required this.child,
    required this.submit,
    required this.save,
    this.remove,
    this.action = 'Save',
  });

  final String title;
  final Widget child;
  final String action;
  final Journal Function() submit;
  final SaveJournal save;
  final ({String label, String detail, Journal result})? remove;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  bool busy = false;
  String? error;

  Future<void> commit({bool deleting = false}) async {
    if (busy) return;
    if (deleting) {
      final remove = widget.remove!;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${remove.label}?'),
          content: Text(remove.detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(deleting ? widget.remove!.result : widget.submit());
      if (mounted) Navigator.pop(context);
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Not saved. Check device storage and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AbsorbPointer(
      absorbing: busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.title, style: display(28))),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          widget.child,
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => commit(),
            child: Text(busy ? 'Saving...' : widget.action),
          ),
          if (widget.remove != null)
            TextButton(
              onPressed: () => commit(deleting: true),
              child: Text(widget.remove!.label),
            ),
        ],
      ),
    ),
  );
}

class PeriodEditor extends StatefulWidget {
  const PeriodEditor({
    super.key,
    required this.journal,
    required this.date,
    required this.now,
    required this.save,
    this.period,
    this.ending = false,
  });
  final Journal journal;
  final DateTime date;
  final DateTime now;
  final SaveJournal save;
  final Period? period;
  final bool ending;

  @override
  State<PeriodEditor> createState() => _PeriodEditorState();
}

class _PeriodEditorState extends State<PeriodEditor> {
  late DateTime start = widget.period?.start ?? widget.date;
  late DateTime end =
      widget.period?.end ?? (widget.period == null ? widget.date : widget.now);
  late bool ongoing =
      !widget.ending &&
      (widget.period == null
          ? widget.date == widget.now
          : widget.period!.end == null);

  Future<void> pick({required bool first}) async {
    final picked = await showDatePicker(
      context: context,
      helpText: first ? 'First day of bleeding' : 'Last day of bleeding',
      initialDate: first ? start : end,
      currentDate: widget.now,
      firstDate: first ? DateTime(1900) : start,
      lastDate: widget.now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      final date = dayOf(picked);
      if (first) {
        if (start == end || end.isBefore(date)) end = date;
        start = date;
        if (widget.period == null && start != widget.now) ongoing = false;
      } else {
        end = date;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = Period(start, ongoing ? null : end);
    return _Form(
      title: widget.ending
          ? 'End period'
          : widget.period == null
          ? 'Log period'
          : 'Edit period',
      save: widget.save,
      submit: () => widget.journal.withPeriod(
        entry,
        widget.now,
        replacing: widget.period,
      ),
      action: 'Save period',
      remove: widget.period == null
          ? null
          : (
              label: 'Delete period',
              detail:
                  'This removes the period starting ${longDate.format(widget.period!.start)}. Your symptoms will stay.',
              result: widget.journal.without(widget.period!),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DateRow(
            label: 'First day',
            date: start,
            tap: () => pick(first: true),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Still on my period'),
            value: ongoing,
            onChanged: (value) => setState(() {
              ongoing = value;
              if (!value) end = widget.now;
            }),
          ),
          if (!ongoing)
            _DateRow(
              label: 'Last day',
              date: end,
              tap: () => pick(first: false),
            ),
          const SizedBox(height: 12),
          Text(
            '${days(entry.duration(widget.now))} ${ongoing ? 'so far' : 'in total'}',
            style: small,
          ),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.date, required this.tap});
  final String label;
  final DateTime date;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: tap,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: small),
              Text(longDate.format(date), style: heading),
            ],
          ),
        ),
        const Icon(Icons.calendar_month_outlined, color: berry),
      ],
    ),
  );
}

class SymptomEditor extends StatefulWidget {
  const SymptomEditor({
    super.key,
    required this.journal,
    required this.date,
    required this.now,
    required this.save,
  });
  final Journal journal;
  final DateTime date;
  final DateTime now;
  final SaveJournal save;

  @override
  State<SymptomEditor> createState() => _SymptomEditorState();
}

class _SymptomEditorState extends State<SymptomEditor> {
  late final selected = <Symptom>{...?widget.journal.symptoms[widget.date]};

  Widget group(Iterable<Symptom> items) => Wrap(
    spacing: 8,
    children: [
      for (final s in items)
        FilterChip(
          label: Text(s.label),
          selected: selected.contains(s),
          onSelected: (on) =>
              setState(() => on ? selected.add(s) : selected.remove(s)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => _Form(
    title: 'Daily check-in',
    action: 'Save check-in',
    save: widget.save,
    submit: () =>
        widget.journal.withSymptoms(widget.date, selected, widget.now),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(fullDate.format(widget.date), style: small),
        const SizedBox(height: 18),
        const Text('Symptoms', style: heading),
        group(Symptom.values.take(Symptom.calm.index)),
        const SizedBox(height: 14),
        const Text('Mood', style: heading),
        group(Symptom.values.skip(Symptom.calm.index)),
        if (selected.isNotEmpty)
          TextButton(
            onPressed: () => setState(selected.clear),
            child: const Text('Clear selection'),
          ),
      ],
    ),
  );
}

class SettingsEditor extends StatefulWidget {
  const SettingsEditor({
    super.key,
    required this.journal,
    required this.save,
    this.reminders = const DeviceReminders(),
  });
  final Journal journal;
  final SaveJournal save;
  final JournalReminders reminders;

  @override
  State<SettingsEditor> createState() => _SettingsEditorState();
}

class _SettingsEditorState extends State<SettingsEditor> {
  late String length = widget.journal.usualLength.toString();
  late bool reminders = widget.journal.fertilityReminders;
  bool requesting = false;
  String? reminderError;
  bool policyFailed = false;

  Future<void> toggleReminders(bool value) async {
    if (!value) {
      setState(() {
        reminders = false;
        reminderError = null;
      });
      return;
    }
    setState(() {
      requesting = true;
      reminderError = null;
    });
    var allowed = false;
    try {
      allowed = await widget.reminders.requestPermission();
    } catch (_) {
      // In-app estimates remain available when notifications are unavailable.
    }
    if (!mounted) return;
    setState(() {
      requesting = false;
      reminders = allowed;
      if (!allowed) reminderError = 'Notifications are unavailable. You can enable them in device settings. In-app estimates still work.';
    });
  }

  Future<void> openNotificationSettings() async {
    try {
      await widget.reminders.openSettings();
    } catch (_) {
      if (mounted) {
        setState(
          () => reminderError = 'Open your device settings and find Petal to manage notifications.',
        );
      }
    }
  }

  Future<void> openPrivacyPolicy() async {
    var opened = false;
    try {
      opened = await launchUrl(
        privacyPolicy,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // The address is shown below instead.
    }
    if (mounted) setState(() => policyFailed = !opened);
  }

  @override
  Widget build(BuildContext context) => _Form(
    title: 'Cycle settings',
    save: widget.save,
    submit: () {
      if (requesting) {
        throw const FormatException(
          'Wait for notification permission to finish.',
        );
      }
      final value = int.tryParse(length.trim());
      if (value == null || value < 1 || value > 365) {
        throw const FormatException('Enter a whole number from 1 to 365.');
      }
      return widget.journal.withLength(value).withReminders(reminders);
    },
    remove: (
      label: 'Delete all data',
      detail: 'This permanently removes every period and check-in and resets your settings. Exported files must be deleted separately.',
      result: const Journal.empty(),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          initialValue: length,
          onChanged: (value) => length = value,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'Usual cycle length',
            suffixText: 'days',
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Count from the first day of one period to the first day of the next. Petal uses this setting until you log two periods.',
          style: small,
        ),
        const SizedBox(height: 20),
        const Text('How estimates work', style: heading),
        const Text(
          'After two periods, Petal uses the median of up to six recent cycle lengths. Missing entries or irregular cycles can make estimates less useful. Don’t use them for contraception or medical decisions.',
          style: small,
        ),
        const SizedBox(height: 20),
        const Text('Fertility reminders', style: heading),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Notify me about estimates'),
          value: reminders,
          onChanged: requesting ? null : toggleReminders,
        ),
        const Text(
          'Optional, discreet reminders around 9 AM on the first estimated fertile day and estimated ovulation day. Delivery may be delayed. The app name can still appear on your lock screen. Save to apply changes.',
          style: small,
        ),
        if (requesting)
          const Text('Requesting notification permission...', style: small),
        if (reminderError != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(reminderError!, style: small),
          ),
          TextButton(
            onPressed: openNotificationSettings,
            child: const Text('Open notification settings'),
          ),
        ],
        const SizedBox(height: 20),
        const Text('Only on this device', style: heading),
        const Text(
          'Your journal is encrypted and excluded from backups. No account or cloud sync. Uninstalling Petal removes your journal.',
          style: small,
        ),
        TextButton(
          onPressed: openPrivacyPolicy,
          child: const Text('Privacy policy'),
        ),
        if (policyFailed)
          Semantics(
            liveRegion: true,
            child: SelectableText(
              'Couldn’t open your browser. Read the policy at $privacyPolicy',
              style: small,
            ),
          ),
      ],
    ),
  );
}
