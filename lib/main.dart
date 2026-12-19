import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'calendar.dart';
import 'design.dart';
import 'editors.dart';
import 'export.dart';
import 'history.dart';
import 'journal.dart';
import 'reminders.dart';
import 'storage.dart';
import 'today.dart';

void main() {
  runApp(PetalApp(store: LocalStore()));
}

class PetalApp extends StatelessWidget {
  const PetalApp({
    super.key,
    required this.store,
    this.reminders = const DeviceReminders(),
  });
  final JournalStore store;
  final JournalReminders reminders;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Petal',
    debugShowCheckedModeBanner: false,
    theme: petalTheme(),
    home: _Home(store, reminders),
  );
}

class _Home extends StatefulWidget {
  const _Home(this.store, this.reminders);
  final JournalStore store;
  final JournalReminders reminders;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> with WidgetsBindingObserver {
  late Future<Journal> loading;
  Journal? saved;
  DateTime now = today();
  late DateTime selected = now;
  Timer? midnight;
  int tab = 0;
  bool saving = false;
  Future<void> reminderWork = Future.value();

  @override
  void initState() {
    super.initState();
    loading = load();
    WidgetsBinding.instance.addObserver(this);
    refreshDay();
  }

  Future<Journal> load() async {
    final journal = await widget.store.load();
    saved = journal;
    await synchronizeReminders(journal);
    return journal;
  }

  Future<void> synchronizeReminders(Journal journal) {
    reminderWork = reminderWork.then((_) async {
      try {
        final updated = await widget.reminders.synchronize(journal, now);
        if (updated || !journal.fertilityReminders) return;
      } catch (_) {
        // A reminder failure must not turn a successful journal save into a failure.
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Reminders could not be updated. Check notification settings and reopen Petal to retry.',
              ),
            ),
          );
        }
      });
    });
    return reminderWork;
  }

  void refreshDay() {
    final time = DateTime.now();
    final current = dayOf(time);
    if (current != now) {
      setState(() {
        if (selected == now) selected = current;
        now = current;
      });
      if (saved != null) synchronizeReminders(saved!);
    }
    midnight?.cancel();
    final tomorrow = DateTime(time.year, time.month, time.day + 1);
    midnight = Timer(tomorrow.difference(time), refreshDay);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final previous = now;
      refreshDay();
      if (previous == now && saved != null) synchronizeReminders(saved!);
    }
  }

  @override
  void dispose() {
    midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> save(Journal journal) async {
    if (saving) throw StateError('Save already in progress');
    saving = true;
    try {
      await widget.store.save(journal);
      if (mounted) setState(() => saved = journal);
      await synchronizeReminders(journal);
    } finally {
      saving = false;
    }
  }

  void openDate(DateTime date) => setState(() {
    selected = date;
    tab = 1;
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Journal>(
    future: loading,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Blossom(56),
                  const SizedBox(height: 24),
                  const Text('Could not open your journal', style: heading),
                  const SizedBox(height: 8),
                  const Text(
                    'Your data was not overwritten. Unlock your device and try again.',
                    textAlign: TextAlign.center,
                    style: small,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => setState(() => loading = load()),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: Blossom(64)));
      }
      final journal = saved ?? snapshot.requireData;
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 12, 8),
                    child: Row(
                      children: [
                        if (tab == 0) ...[
                          const Blossom(32),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            ['Petal', 'Calendar', 'History'][tab],
                            style: display(32),
                          ),
                        ),
                        if (tab == 1)
                          TextButton(
                            onPressed: () => openDate(now),
                            child: const Text('Today'),
                          ),
                        if (tab == 2)
                          IconButton(
                            tooltip: 'Export data',
                            icon: const Icon(Icons.file_download_outlined),
                            onPressed: () => showEditor(
                              context,
                              ExportEditor(journal: journal),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Cycle settings',
                          icon: const Icon(Icons.tune_rounded),
                          onPressed: () => showEditor(
                            context,
                            SettingsEditor(
                              journal: journal,
                              save: save,
                              reminders: widget.reminders,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: switch (tab) {
                      0 => TodayPage(
                        journal: journal,
                        now: now,
                        save: save,
                        openDate: openDate,
                      ),
                      1 => CalendarPage(
                        journal: journal,
                        now: now,
                        save: save,
                        selected: selected,
                        select: openDate,
                      ),
                      _ => HistoryPage(
                        journal: journal,
                        now: now,
                        save: save,
                        openDate: openDate,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: line)),
          ),
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (index) => setState(() => tab = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.wb_sunny_outlined),
                selectedIcon: Icon(Icons.wb_sunny_rounded),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_rounded),
                label: 'History',
              ),
            ],
          ),
        ),
      );
    },
  );
}
