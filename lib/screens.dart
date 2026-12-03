import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import 'health_data.dart';
import 'glucose_insights.dart';
import 'motivation_card.dart';

ThemeData journalTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1E5CBB),
    brightness: brightness,
  );
  final base = ThemeData(
    colorScheme: colors,
    brightness: brightness,
    useMaterial3: true,
  );
  return base.copyWith(
    scaffoldBackgroundColor: dark
        ? const Color(0xFF111827)
        : const Color(0xFFF2F6FC),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.45,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class JournalTabs extends StatelessWidget {
  const JournalTabs({
    super.key,
    required this.labels,
    required this.icons,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final List<IconData> icons;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScaler = MediaQuery.textScalerOf(context);
    final widths = labels.map((label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: theme.textTheme.labelLarge),
        textScaler: textScaler,
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      final width = painter.width + 20;
      painter.dispose();
      return width;
    }).toList();
    return Material(
      color: colors.secondaryContainer,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final equalWidth = constraints.maxWidth / labels.length;
            final scrollable = widths.any((width) => width > equalWidth);
            final row = Row(
              children: [
                for (final (index, label) in labels.indexed)
                  SizedBox(
                    width: scrollable
                        ? math.max(widths[index], equalWidth)
                        : equalWidth,
                    child: Semantics(
                      selected: selected == index,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: selected == index
                              ? colors.onPrimary
                              : colors.onSecondaryContainer,
                          backgroundColor: selected == index
                              ? colors.primary
                              : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => onSelected(index),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icons[index], size: 21),
                            const SizedBox(height: 3),
                            Text(label, textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
            return scrollable
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: row,
                  )
                : row;
          },
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

const _pagePadding = EdgeInsets.fromLTRB(20, 17, 20, 28);

String _dateLabel(DateTime day) => DateUtils.isSameDay(day, DateTime.now())
    ? 'Tänään'
    : DateFormat('EEE d.M.y', 'fi').format(day);

Future<DateTime?> chooseDay(BuildContext context, DateTime day) =>
    showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(math.min(1900, day.year)),
      lastDate: DateTime(math.max(2100, day.year), 12, 31),
      helpText: 'Valitse päivämäärä',
    );

class _DayPicker extends StatelessWidget {
  const _DayPicker({required this.day, required this.onDay});
  final DateTime day;
  final ValueChanged<DateTime> onDay;

  void _step(int offset) =>
      onDay(DateTime(day.year, day.month, day.day + offset));

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => _step(-1),
          tooltip: 'Edellinen päivä',
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: TextButton.icon(
            onPressed: () async {
              final date = await chooseDay(context, day);
              if (context.mounted && date != null) onDay(date);
            },
            icon: const Icon(Icons.calendar_today_outlined, size: 17),
            label: Text(_dateLabel(day), textAlign: TextAlign.center),
          ),
        ),
        IconButton.filledTonal(
          onPressed: () => _step(1),
          tooltip: 'Seuraava päivä',
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.data,
    required this.onSettings,
    required this.onShare,
    required this.onImport,
  });

  final HealthData data;
  final VoidCallback onSettings;
  final VoidCallback onShare;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: _pagePadding,
      children: [
        Text('Oma profiili', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        _Panel(
          child: Column(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: const Icon(Icons.person_outline, size: 35),
              ),
              const SizedBox(height: 12),
              Text(
                data.name.isEmpty ? 'Lisää nimesi' : data.name,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 5),
              Text(
                data.phone.isEmpty
                    ? 'Läheisen numeroa ei ole lisätty'
                    : 'Läheisen numero: ${data.phone}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onSettings,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Muokkaa profiilia'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              icon: const Icon(Icons.account_balance_outlined),
              title: const Text('Pankkitunnistautuminen'),
              content: const Text(
                'Kirjautuminen pankkitunnuksilla on vielä valmisteilla.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Sulje'),
                ),
              ],
            ),
          ),
          icon: const Icon(Icons.account_balance_outlined),
          label: const Text('Kirjaudu pankkitunnuksilla'),
        ),
        const SizedBox(height: 21),
        Text('Tiedot ja asetukset', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        _Panel(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.ios_share, color: colors.primary),
                title: const Text('Jaa tiedot'),
                subtitle: const Text('Glukoosiarvot ja päiväkirjamerkinnät'),
                trailing: const Icon(Icons.chevron_right),
                onTap: data.hasHealthEntries ? onShare : null,
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.file_open_outlined, color: colors.primary),
                title: const Text('Tuo tietoja toiselta laitteelta'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onImport,
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.settings_outlined, color: colors.primary),
                title: const Text('Asetukset'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onSettings,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(Icons.lock_outline, color: colors.onSurfaceVariant, size: 17),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Tiedot tallennetaan tälle laitteelle.'),
            ),
          ],
        ),
      ],
    );
  }
}

class GlucoseScreen extends StatefulWidget {
  const GlucoseScreen({
    super.key,
    required this.data,
    required this.day,
    required this.onDay,
    required this.onAdd,
    required this.onEdit,
    required this.onImport,
    required this.onLab,
    required this.onAcknowledge,
  });

  final HealthData data;
  final DateTime day;
  final ValueChanged<DateTime> onDay;
  final VoidCallback onAdd;
  final ValueChanged<Reading> onEdit;
  final VoidCallback onImport;
  final VoidCallback onLab;
  final ValueChanged<Set<String>> onAcknowledge;

  @override
  State<GlucoseScreen> createState() => _GlucoseScreenState();
}

class _GlucoseScreenState extends State<GlucoseScreen> {
  int _shown = 8;

  @override
  void didUpdateWidget(covariant GlucoseScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.day != oldWidget.day) _shown = 8;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final readings =
        widget.data.readings.values
            .where(
              (reading) =>
                  DateUtils.isSameDay(reading.time.toLocal(), widget.day),
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final latest = readings.lastOrNull;
    final day = GlucoseDay(readings, widget.data.range);
    final streaks = measurementStreaks(
      widget.data.readings.values,
      DateTime.now(),
    );
    return ListView(
      padding: _pagePadding,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Glukoosiseuranta',
                style: theme.textTheme.headlineMedium,
              ),
            ),
            GlucoseNoticeButton(
              day: day,
              date: widget.day,
              acknowledged: widget.data.acknowledgedGlucoseNotices,
              onAcknowledge: widget.onAcknowledge,
            ),
          ],
        ),
        const SizedBox(height: 9),
        MotivationCard(
          date: widget.day,
          day: day,
          streak: streaks.current,
          best: streaks.best,
        ),
        const SizedBox(height: 10),
        _DayPicker(day: widget.day, onDay: widget.onDay),
        const SizedBox(height: 9),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Päivän glukoosi',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.monitor_heart_outlined, color: colors.primary),
                ],
              ),
              const SizedBox(height: 8),
              if (latest == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Center(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 29,
                          backgroundColor: colors.primaryContainer,
                          foregroundColor: colors.onPrimaryContainer,
                          child: const Icon(Icons.show_chart, size: 29),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Ei glukoosiarvoja tälle päivälle',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Lisää mittaus tai tuo sensorin tiedosto.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: decimal(latest.value),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                      TextSpan(
                        text: ' mmol/l',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Text(
                  'Viimeisin mittaus klo ${DateFormat.Hm().format(latest.time.toLocal())}',
                ),
                const SizedBox(height: 15),
                _GlucoseChart(readings: readings),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Lisää glukoosiarvo'),
        ),
        const SizedBox(height: 5),
        OutlinedButton.icon(
          onPressed: widget.onImport,
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Tuo sensorin CSV-tiedosto'),
        ),
        TextButton.icon(
          onPressed: widget.onLab,
          icon: const Icon(Icons.science_outlined),
          label: const Text('Avaa labra-aineisto'),
        ),
        if (latest != null) ...[
          const SizedBox(height: 19),
          Text('Mittaukset', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Panel(
            child: Column(
              children: [
                for (final reading in readings.reversed.take(_shown))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${decimal(reading.value)} mmol/l'),
                    subtitle: Text(
                      '${DateFormat.Hm().format(reading.time.toLocal())}  ·  ${reading.imported ? 'CSV-tuonti' : 'Käsin kirjattu'}',
                    ),
                    trailing: reading.imported
                        ? null
                        : const Icon(Icons.edit_outlined),
                    onTap: reading.imported
                        ? null
                        : () => widget.onEdit(reading),
                  ),
                if (readings.length > _shown)
                  TextButton(
                    onPressed: () => setState(() => _shown += 50),
                    child: const Text('Näytä lisää'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class LabGlucoseScreen extends StatelessWidget {
  const LabGlucoseScreen({
    super.key,
    required this.readings,
    required this.day,
    required this.onDay,
    required this.onFetch,
    required this.onImport,
    required this.onExit,
    required this.acknowledgedNotices,
    required this.onAcknowledge,
  });

  final Iterable<Reading> readings;
  final DateTime day;
  final ValueChanged<DateTime> onDay;
  final VoidCallback onFetch;
  final VoidCallback onImport;
  final VoidCallback onExit;
  final Set<String> acknowledgedNotices;
  final ValueChanged<Set<String>> onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dailyReadings =
        readings
            .where(
              (reading) => DateUtils.isSameDay(reading.time.toLocal(), day),
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final summary = GlucoseDay(dailyReadings, const GlucoseRange(3.9, 10));
    final latest = dailyReadings.lastOrNull;
    return ListView(
      padding: _pagePadding,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: onExit,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Omat mittaukset'),
          ),
        ),
        Text('Labra-aineisto', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text('Synteettiset glukoosimittaukset · Testipotilas P00001'),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onFetch,
          icon: const Icon(Icons.cloud_download_outlined),
          label: const Text('Hae labramittaukset'),
        ),
        OutlinedButton.icon(
          onPressed: onImport,
          icon: const Icon(Icons.file_open_outlined),
          label: const Text('Tuo labran JSON-tiedosto'),
        ),
        if (readings.isNotEmpty) ...[
          const SizedBox(height: 10),
          _DayPicker(day: day, onDay: onDay),
          const SizedBox(height: 8),
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Päivän labramittaukset',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    GlucoseNoticeButton(
                      day: summary,
                      date: day,
                      acknowledged: acknowledgedNotices,
                      onAcknowledge: onAcknowledge,
                      isLab: true,
                    ),
                  ],
                ),
                if (latest != null) ...[
                  Text(
                    '${decimal(latest.value)} mmol/l',
                    style: theme.textTheme.headlineMedium,
                  ),
                  Text(
                    'Viimeisin labramittaus klo ${DateFormat.Hm().format(latest.time.toLocal())}',
                  ),
                  const SizedBox(height: 12),
                  _GlucoseChart(readings: dailyReadings),
                ],
                const SizedBox(height: 12),
                Text('Päivän vinkki', style: theme.textTheme.titleMedium),
                Text(
                  latest == null
                      ? 'Tälle päivälle ei löydy labramittauksia.'
                      : summary.tip,
                ),
                if (latest != null)
                  Text(
                    '${summary.inRange}/${summary.total} mittausta vertailualueella (${summary.rangeLabel}).',
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class DiaryScreen extends StatelessWidget {
  const DiaryScreen({
    super.key,
    required this.day,
    required this.section,
    required this.entry,
    required this.onDay,
    required this.onSection,
    required this.onEdit,
    required this.onImport,
    required this.onShare,
    required this.onSamsungImport,
    required this.samsungEntry,
  });

  final DateTime day;
  final DiarySection section;
  final DiaryEntry? entry;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DiarySection> onSection;
  final VoidCallback onEdit;
  final VoidCallback onImport;
  final VoidCallback? onShare;
  final VoidCallback onSamsungImport;
  final DiaryEntry? samsungEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final values = entry?.values ?? const <String, String>{};
    final samsung = samsungEntry?.values ?? const <String, String>{};
    return ListView(
      padding: _pagePadding,
      children: [
        Text('Päiväkirja', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 13),
        JournalTabs(
          labels: DiarySection.values.map((section) => section.label).toList(),
          icons: const [
            Icons.favorite_border,
            Icons.restaurant,
            Icons.directions_run,
          ],
          selected: section.index,
          onSelected: (index) => onSection(DiarySection.values[index]),
        ),
        const SizedBox(height: 7),
        _DayPicker(day: day, onDay: onDay),
        const SizedBox(height: 9),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      section.label,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: values.isEmpty
                        ? 'Lisää merkintä'
                        : 'Muokkaa merkintää',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
              if (values.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 5, bottom: 8),
                  child: Text('Ei merkintää tälle päivälle.'),
                ),
              for (final field in section.fields)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(field, style: theme.textTheme.labelLarge),
                      Text(
                        values[field] == null
                            ? '–'
                            : [values[field]!, ?diaryUnits[field]].join(' '),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onEdit,
          icon: Icon(values.isEmpty ? Icons.add : Icons.edit_outlined),
          label: Text(values.isEmpty ? 'Lisää merkintä' : 'Muokkaa merkintää'),
        ),
        const SizedBox(height: 12),
        if (samsung.isNotEmpty || section == DiarySection.activity)
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Samsung Health', style: theme.textTheme.titleMedium),
                if (section == DiarySection.activity)
                  _SamsungSteps(
                    count: int.tryParse(samsung[samsungStepsField] ?? ''),
                  ),
                for (final field in section.fields)
                  if (samsung[field] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '$field: ${[samsung[field]!, ?diaryUnits[field]].join(' ')}',
                      ),
                    ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: onSamsungImport,
          icon: const Icon(Icons.monitor_heart_outlined),
          label: const Text('Tuo päivä Samsung Healthista'),
        ),
        const SizedBox(height: 5),
        OutlinedButton.icon(
          onPressed: onImport,
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Tuo merkintöjä toiselta laitteelta'),
        ),
        TextButton.icon(
          onPressed: onShare,
          icon: const Icon(Icons.ios_share),
          label: const Text('Jaa tiedot'),
        ),
      ],
    );
  }
}

class _SamsungSteps extends StatelessWidget {
  const _SamsungSteps({required this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: const Icon(Icons.directions_walk_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Päivän askeleet'),
                Text(
                  count == null || count! < 0
                      ? 'Ei tuotu'
                      : NumberFormat.decimalPattern('fi').format(count),
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _maxContinuousGlucoseGap = Duration(minutes: 30);

class _GlucoseChart extends StatelessWidget {
  const _GlucoseChart({required this.readings});
  final List<Reading> readings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fontSize = MediaQuery.textScalerOf(context).scale(11);
    final hasLongGap = readings.indexed
        .skip(1)
        .any(
          (item) =>
              item.$2.time.difference(readings[item.$1 - 1].time) >
              _maxContinuousGlucoseGap,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          image: true,
          label: 'Glukoosikäyrä, ${readings.length} mittausta',
          child: SizedBox(
            height: 184 + fontSize * 2,
            width: double.infinity,
            child: CustomPaint(
              painter: _ChartPainter(readings, colors, fontSize),
            ),
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              '● Mittauspiste (mmol/l)',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            if (hasLongGap)
              Text(
                'Katkoviiva: yli 30 min mittausten välissä',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.readings, this.colors, this.fontSize);
  final List<Reading> readings;
  final ColorScheme colors;
  final double fontSize;

  @override
  void paint(Canvas canvas, Size size) {
    final style = TextStyle(color: colors.onSurfaceVariant, fontSize: fontSize);
    TextPainter label(String text) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    final minValue = readings.map((reading) => reading.value).reduce(math.min);
    final maxValue = readings.map((reading) => reading.value).reduce(math.max);
    final axisMin = math.max(0, minValue.floorToDouble() - 1).toDouble();
    final axisMax = maxValue.ceilToDouble() + 1;
    final grid = Paint()..color = colors.outlineVariant;
    final line = Paint()
      ..color = colors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final topLabel = label(_axisLabel(axisMax));
    final middleLabel = label(_axisLabel(axisMin + (axisMax - axisMin) / 2));
    final bottomLabel = label(_axisLabel(axisMin));
    final labelsWidth = math.max(
      topLabel.width,
      math.max(middleLabel.width, bottomLabel.width),
    );
    final plot = Rect.fromLTRB(
      labelsWidth + 8,
      fontSize / 2 + 2,
      size.width - 4,
      size.height - fontSize * 2 - 7,
    );
    if (plot.width < 5 || plot.height < 5) return;
    for (final (index, axisLabel) in [
      topLabel,
      middleLabel,
      bottomLabel,
    ].indexed) {
      final y = plot.top + index * plot.height / 2;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      axisLabel.paint(canvas, Offset(0, y - axisLabel.height / 2));
    }

    final first = readings.first.time.toLocal();
    final startOfDay = DateTime(first.year, first.month, first.day);
    final endOfDay = DateTime(first.year, first.month, first.day + 1);
    final totalMinutes = endOfDay.difference(startOfDay).inMinutes;
    final elapsed = readings.last.time.difference(startOfDay).inMinutes;
    final start = math.max(0, first.difference(startOfDay).inMinutes - 15);
    final end = math.min(totalMinutes, math.max(start + 60, elapsed + 15));
    final duration = math.max(1, end - start);
    final ticks = plot.width / fontSize > 15 ? 3 : 2;
    for (var index = 0; index < ticks; index++) {
      final fraction = index / (ticks - 1);
      final time = startOfDay.add(
        Duration(minutes: start + (duration * fraction).round()),
      );
      final tick = label(DateFormat.Hm().format(time));
      final x = plot.left + plot.width * fraction;
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), grid);
      tick.paint(
        canvas,
        Offset(
          (x - tick.width * fraction).clamp(
            0,
            math.max(0, size.width - tick.width),
          ),
          plot.bottom + 5,
        ),
      );
    }
    final points = readings.map((reading) {
      final minutes =
          reading.time.difference(startOfDay).inMilliseconds / 60000;
      final x =
          plot.left + plot.width * ((minutes - start) / duration).clamp(0, 1);
      final ratio = axisMax > axisMin
          ? (reading.value - axisMin) / (axisMax - axisMin)
          : 0.5;
      final y = plot.bottom - plot.height * ratio;
      return Offset(x, y);
    }).toList();
    final shade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colors.primary.withValues(alpha: .23),
          colors.primary.withValues(alpha: .02),
        ],
      ).createShader(plot);
    final gapLine = Paint()
      ..color = colors.onSurfaceVariant.withValues(alpha: .65)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var index = 1; index < points.length; index++) {
      final previous = points[index - 1];
      final point = points[index];
      if (point.dx <= previous.dx) continue;
      if (readings[index].time.difference(readings[index - 1].time) >
          _maxContinuousGlucoseGap) {
        _drawGap(canvas, previous, point, gapLine);
        continue;
      }
      // The control points stay between the readings in both time and value.
      final middleX = (previous.dx + point.dx) / 2;
      final curve = Path()
        ..moveTo(previous.dx, previous.dy)
        ..cubicTo(middleX, previous.dy, middleX, point.dy, point.dx, point.dy);
      final area = Path.from(curve)
        ..lineTo(point.dx, plot.bottom)
        ..lineTo(previous.dx, plot.bottom)
        ..close();
      canvas.drawPath(area, shade);
      canvas.drawPath(curve, line);
    }

    final dot = Paint()..color = colors.primary;
    for (final point in points) {
      canvas.drawCircle(point, 2.6, dot);
    }
    canvas.drawCircle(points.last, 6, Paint()..color = colors.surface);
    canvas.drawCircle(points.last, 4.1, dot);
  }

  void _drawGap(Canvas canvas, Offset start, Offset end, Paint paint) {
    final segment = end - start;
    final length = segment.distance;
    for (var offset = 0.0; offset < length; offset += 9) {
      final dashEnd = math.min(offset + 4.5, length);
      canvas.drawLine(
        start + segment * (offset / length),
        start + segment * (dashEnd / length),
        paint,
      );
    }
  }

  String _axisLabel(double value) =>
      decimal(double.parse(value.toStringAsPrecision(3)));

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) =>
      oldDelegate.readings != readings ||
      oldDelegate.colors != colors ||
      oldDelegate.fontSize != fontSize;
}
