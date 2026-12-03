import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:material_ui/material_ui.dart';

import 'editors.dart';
import 'glucose_insights.dart';
import 'health_data.dart';
import 'lab_glucose.dart';
import 'screens.dart';

void main() => runApp(const DiabetesApp());

const _appName = 'GlucoseBuddy';

enum _JournalView {
  glucose('Seuranta', Icons.show_chart),
  diary('Päiväkirja', Icons.menu_book_outlined),
  profile('Profiili', Icons.person_outline);

  const _JournalView(this.label, this.icon);
  final String label;
  final IconData icon;
}

class DiabetesApp extends StatefulWidget {
  const DiabetesApp({
    super.key,
    this.store = const DeviceStore(),
    this.lab = const LabGlucose(),
  });

  final DeviceStore store;
  final LabGlucose lab;

  @override
  State<DiabetesApp> createState() => _DiabetesAppState();
}

class _DiabetesAppState extends State<DiabetesApp> {
  HealthData? _data;
  bool _loadFailed = false;
  bool _busy = false;
  _JournalView _tab = _JournalView.glucose;
  bool _showLab = false;
  DateTime _glucoseDay = DateUtils.dateOnly(DateTime.now());
  DateTime _labDay = DateUtils.dateOnly(DateTime.now());
  DateTime _diaryDay = DateUtils.dateOnly(DateTime.now());
  DiarySection _section = DiarySection.health;
  final _messages = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final data = await widget.store.load();
      if (mounted) {
        setState(() {
          _data = data;
          if (data.labReadings.isNotEmpty) {
            _labDay = _latestLabDay(data.labReadings.values);
          }
        });
      }
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    } on Error {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _message(String message) {
    _messages.currentState?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _perform(Future<void> Function() action, String error) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception {
      if (mounted) _message(error);
    } on Error {
      if (mounted) _message(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(HealthData data, {VoidCallback? onSaved}) async {
    await widget.store.save(data);
    if (!mounted) return;
    setState(() {
      _data = data;
      onSaved?.call();
    });
  }

  DateTime _latestLabDay(Iterable<Reading> readings) => DateUtils.dateOnly(
    readings
        .reduce((first, next) => first.time.isAfter(next.time) ? first : next)
        .time
        .toLocal(),
  );

  Future<void> _fetchLab(BuildContext context) async {
    final key = await showLabKeyDialog(context);
    if (key == null || !mounted) return;
    await _perform(() async {
      try {
        final batch = await widget.lab.fetch(key);
        await _saveLabBatch(batch);
      } on LabAccessException {
        if (mounted) {
          _message('Labra ei hyväksynyt tiimiavainta. Tarkista avain.');
        }
      }
    }, 'Labra-aineiston haku epäonnistui. Tarkista yhteys ja yritä uudelleen.');
  }

  Future<void> _importLabFile() => _perform(
    () async {
      final json = await widget.store.pick(false);
      if (json == null || !mounted) return;
      await _saveLabBatch(await compute(parseLabGlucose, json));
    },
    'Labra-aineiston tuonti epäonnistui. Valitse rajapinnasta ladattu JSON-tiedosto.',
  );

  Future<void> _saveLabBatch(LabBatch batch) async {
    if (!mounted) return;
    if (batch.readings.isEmpty) {
      _message('Aineistossa ei ollut kelvollisia labramittauksia.');
      return;
    }
    await _save(
      _data!.copyWith(labReadings: batch.readings),
      onSaved: () => _labDay = _latestLabDay(batch.readings.values),
    );
    final skipped = batch.skipped == 0
        ? ''
        : ' Ohitettu ${batch.skipped} tapahtumaa.';
    _message('Labramittauksia tallennettu ${batch.readings.length}.$skipped');
  }

  Future<void> _import(bool csv) => _perform(() async {
    final source = await widget.store.pick(csv);
    if (source == null || !mounted) return;
    final data = _data!;
    if (csv) {
      final result = await compute(parseGlucoseCsv, source);
      if (!mounted) return;
      final added = result.readings.values
          .where((reading) => !data.readings.containsKey(reading.id))
          .toList();
      if (added.isNotEmpty) {
        final latest = added.reduce((a, b) => a.time.isAfter(b.time) ? a : b);
        await _save(
          data.merge(HealthData(readings: result.readings)),
          onSaved: () {
            _glucoseDay = DateUtils.dateOnly(latest.time.toLocal());
            _tab = _JournalView.glucose;
          },
        );
      }
      final skipped = result.skipped == 0
          ? ''
          : ' Virheellisiä arvoja: ${result.skipped}.';
      _message(
        added.isEmpty
            ? 'Ei uusia glukoosiarvoja.$skipped'
            : 'Tuotu ${added.length} glukoosiarvoa.$skipped',
      );
    } else {
      final imported = await compute(HealthData.decode, source);
      if (!mounted) return;
      await _save(data.merge(imported));
      _message('Tiedot tuotu.');
    }
  }, 'Tiedoston tuonti epäonnistui. Tarkista tiedoston muoto.');

  Future<void> _importSamsung() => _perform(
    () async {
      final date = _diaryDay;
      final Map<String, Object?> imported;
      try {
        imported = await widget.store.readSamsungDay(date);
      } on MissingPluginException {
        _message(
          'Samsung Health -tuonti on käytettävissä Android 14:ssä tai uudemmassa.',
        );
        return;
      } on PlatformException catch (error) {
        if (error.code == 'unsupported') {
          _message(
            'Samsung Health -tuonti tarvitsee Android 14:n tai uudemman ja Health Connectin.',
          );
          return;
        }
        if (error.code == 'permission_denied') {
          _message(
            'Salli tietojen luku puhelimen Health Connect -asetuksissa ja yritä uudelleen.',
          );
          return;
        }
        rethrow;
      }
      if (!mounted) return;
      final data = _data!;
      final entries = {...data.samsungEntries};
      final day = dayKey(date);
      final now = DateTime.now();
      var changed = false;
      for (final section in DiarySection.values) {
        final key = '$day/${section.name}';
        final previous = entries[key]?.values ?? const <String, String>{};
        final values = {...previous};
        for (final field in section.samsungFields.where(imported.containsKey)) {
          final value = imported[field] as String?;
          if (value == null) {
            values.remove(field);
          } else {
            values[field] = value;
          }
        }
        if (values.length == previous.length &&
            values.entries.every(
              (field) => previous[field.key] == field.value,
            )) {
          continue;
        }
        entries[key] = DiaryEntry(day, section, values, now);
        changed = true;
      }
      if (changed) {
        await _save(data.copyWith(samsungEntries: entries));
      }
      _message(
        changed
            ? 'Samsung Health -tiedot päivitetty valitulle päivälle.'
            : 'Valitulle päivälle ei löytynyt uusia Samsung Health -tietoja.',
      );
    },
    'Samsung Health -tuonti epäonnistui. Tarkista yhteys ja luvat Health Connectissä.',
  );

  Future<void> _share(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Jaa tiedot'),
        content: const Text(
          'Tiedosto sisältää glukoosiarvot ja päiväkirjamerkinnät. Valitse vastaanottaja, jolle haluat jakaa terveystietosi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Peruuta'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Jatka jakamiseen'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _perform(() => widget.store.share(_data!), 'Jakaminen epäonnistui.');
  }

  Future<void> _settings(BuildContext context) async {
    final updated = await showSettings(context, _data!);
    if (updated != null && mounted) {
      await _perform(() => _save(updated), 'Asetuksia ei voitu tallentaa.');
    }
  }

  Future<void> _acknowledgeNotices(Set<String> keys) => _perform(
    () => _save(
      _data!.copyWith(
        acknowledgedGlucoseNotices: {
          ..._data!.acknowledgedGlucoseNotices,
          ...keys,
        },
      ),
    ),
    'Ilmoituksia ei voitu kuitata. Yritä uudelleen.',
  );

  Future<void> _editReading(BuildContext context, [Reading? reading]) async {
    final updated = await showReadingEditor(context, _glucoseDay, reading);
    if (updated == null || !mounted) return;
    await _perform(() async {
      await _save(
        _data!.copyWith(readings: {..._data!.readings, updated.id: updated}),
        onSaved: () => _glucoseDay = DateUtils.dateOnly(updated.time.toLocal()),
      );
      if (mounted) {
        final data = _data!;
        final notices = GlucoseDay([
          updated,
        ], data.range).unreadNotices(data.acknowledgedGlucoseNotices);
        if (notices.count > 0) {
          _message('Tallennettu mittaus on tavoitealueen ulkopuolella.');
        }
      }
    }, 'Glukoosiarvoa ei voitu tallentaa.');
  }

  Future<void> _editDiary(BuildContext context) async {
    final key = '${dayKey(_diaryDay)}/${_section.name}';
    final entry = await showDiaryEditor(
      context,
      _diaryDay,
      _section,
      _data!.entries[key],
    );
    if (entry == null || !mounted) return;
    await _perform(
      () => _save(
        _data!.copyWith(entries: {..._data!.entries, entry.key: entry}),
      ),
      'Merkintää ei voitu tallentaa.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _appName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messages,
      locale: const Locale('fi'),
      supportedLocales: const [Locale('fi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: journalTheme(Brightness.light),
      darkTheme: journalTheme(Brightness.dark),
      themeMode: _data?.dark == true ? ThemeMode.dark : ThemeMode.light,
      home: Builder(
        builder: (context) {
          final data = _data;
          final colors = Theme.of(context).colorScheme;
          return Scaffold(
            body: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: data == null
                      ? Center(
                          child: _loadFailed
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Tallennettuja tietoja ei voitu avata.',
                                    ),
                                    TextButton(
                                      onPressed: _load,
                                      child: const Text('Yritä uudelleen'),
                                    ),
                                  ],
                                )
                              : const CircularProgressIndicator(
                                  semanticsLabel: 'Ladataan tietoja',
                                ),
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                14,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Icon(
                                      Icons.water_drop_outlined,
                                      color: colors.onPrimary,
                                      size: 21,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Text(
                                      _appName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: JournalTabs(
                                labels: _JournalView.values
                                    .map((view) => view.label)
                                    .toList(),
                                icons: _JournalView.values
                                    .map((view) => view.icon)
                                    .toList(),
                                selected: _tab.index,
                                onSelected: (index) => setState(
                                  () => _tab = _JournalView.values[index],
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 4,
                              child: _busy
                                  ? const LinearProgressIndicator()
                                  : null,
                            ),
                            Expanded(
                              child: AbsorbPointer(
                                absorbing: _busy,
                                child: switch (_tab) {
                                  _JournalView.profile => ProfileScreen(
                                    data: data,
                                    onSettings: () => _settings(context),
                                    onShare: () => _share(context),
                                    onImport: () => _import(false),
                                  ),
                                  _JournalView.glucose when _showLab =>
                                    LabGlucoseScreen(
                                      readings: data.labReadings.values,
                                      day: _labDay,
                                      onDay: (day) =>
                                          setState(() => _labDay = day),
                                      onFetch: () => _fetchLab(context),
                                      onImport: _importLabFile,
                                      acknowledgedNotices:
                                          data.acknowledgedGlucoseNotices,
                                      onAcknowledge: _acknowledgeNotices,
                                      onExit: () =>
                                          setState(() => _showLab = false),
                                    ),
                                  _JournalView.glucose => GlucoseScreen(
                                    data: data,
                                    day: _glucoseDay,
                                    onDay: (day) =>
                                        setState(() => _glucoseDay = day),
                                    onAdd: () => _editReading(context),
                                    onEdit: (reading) =>
                                        _editReading(context, reading),
                                    onImport: () => _import(true),
                                    onAcknowledge: _acknowledgeNotices,
                                    onLab: () =>
                                        setState(() => _showLab = true),
                                  ),
                                  _JournalView.diary => DiaryScreen(
                                    day: _diaryDay,
                                    section: _section,
                                    entry: data
                                        .entries['${dayKey(_diaryDay)}/${_section.name}'],
                                    onDay: (day) =>
                                        setState(() => _diaryDay = day),
                                    onSection: (section) =>
                                        setState(() => _section = section),
                                    onEdit: () => _editDiary(context),
                                    onImport: () => _import(false),
                                    onShare: data.hasHealthEntries
                                        ? () => _share(context)
                                        : null,
                                    onSamsungImport: _importSamsung,
                                    samsungEntry: data
                                        .samsungEntries['${dayKey(_diaryDay)}/${_section.name}'],
                                  ),
                                },
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
