import 'dart:convert';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'health_data.dart';

({int current, int best}) measurementStreaks(
  Iterable<Reading> readings,
  DateTime today,
) {
  // Use UTC midnights for calendar-day comparisons across daylight-saving changes.
  DateTime calendarDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
  final todayKey = calendarDay(today);
  final days =
      readings
          .map((reading) => calendarDay(reading.time.toLocal()))
          .where((day) => !day.isAfter(todayKey))
          .toSet()
          .toList()
        ..sort();
  var currentRun = 0;
  var best = 0;
  DateTime? previous;
  for (final day in days) {
    currentRun = previous != null && day.difference(previous).inDays == 1
        ? currentRun + 1
        : 1;
    if (currentRun > best) best = currentRun;
    previous = day;
  }
  return (
    current: previous != null && todayKey.difference(previous).inDays <= 1
        ? currentRun
        : 0,
    best: best,
  );
}

class GlucoseDay {
  GlucoseDay(List<Reading> readings, this.range)
    : total = readings.length,
      below = readings.where((reading) => reading.value < range.low).toList(),
      above = readings.where((reading) => reading.value > range.high).toList();

  final int total;
  final GlucoseRange range;
  final List<Reading> below;
  final List<Reading> above;

  int get warningCount => below.length + above.length;
  int get inRange => total - warningCount;
  String get rangeLabel =>
      '${decimal(range.low)}–${decimal(range.high)} mmol/l';

  GlucoseNotices unreadNotices(Set<String> acknowledged, {bool isLab = false}) {
    Map<String, Reading> unread(List<Reading> readings, String direction) {
      final result = <String, Reading>{};
      for (final reading in readings) {
        final key = jsonEncode([
          isLab ? 'lab' : 'personal',
          reading.id,
          reading.time.microsecondsSinceEpoch,
          reading.value,
          direction,
        ]);
        if (!acknowledged.contains(key)) result[key] = reading;
      }
      return result;
    }

    return GlucoseNotices(unread(below, 'below'), unread(above, 'above'));
  }

  String get tip {
    if (total == 0) {
      return 'Tälle päivälle ei ole mittauksia. Lisää mittaus tai tuo tiedosto, niin näet yhteenvedon.';
    }
    if (warningCount == 0) {
      return total == 1
          ? 'Päivän ainoa kirjattu arvo on tavoitealueella.'
          : 'Kaikki $total kirjattua arvoa ovat tavoitealueella.';
    }
    if (below.isNotEmpty && above.isNotEmpty) {
      return 'Mittauksia on sekä tavoitealueen ala- että yläpuolella. Voit tarkastella vaihtelua kuvaajasta.';
    }
    return below.isNotEmpty
        ? 'Päivän mittauksissa on tavoitealueen alittavia arvoja. Voit tarkastella vaihtelua kuvaajasta.'
        : 'Päivän mittauksissa on tavoitealueen ylittäviä arvoja. Voit tarkastella vaihtelua kuvaajasta.';
  }
}

class GlucoseNotices {
  const GlucoseNotices(this.below, this.above);

  final Map<String, Reading> below;
  final Map<String, Reading> above;

  int get count => below.length + above.length;
  Set<String> get keys => {...below.keys, ...above.keys};
}

class GlucoseNoticeButton extends StatelessWidget {
  const GlucoseNoticeButton({
    super.key,
    required this.day,
    required this.date,
    required this.acknowledged,
    required this.onAcknowledge,
    this.isLab = false,
  });

  final GlucoseDay day;
  final DateTime date;
  final Set<String> acknowledged;
  final ValueChanged<Set<String>> onAcknowledge;
  final bool isLab;

  @override
  Widget build(BuildContext context) {
    final notices = day.unreadNotices(acknowledged, isLab: isLab);
    final title = isLab
        ? 'Labramittausten huomautukset'
        : 'Ilmoitukset ja huomautukset';
    Future<void> openNotices() async {
      final read = await _showGlucoseNotices(
        context,
        day,
        date,
        notices,
        isLab: isLab,
      );
      if (context.mounted && read == true) onAcknowledge(notices.keys);
    }

    return Semantics(
      button: true,
      label: title,
      value: notices.count == 1
          ? '1 lukematon ilmoitus'
          : '${notices.count} lukematonta ilmoitusta',
      onTap: openNotices,
      excludeSemantics: true,
      child: IconButton.filledTonal(
        tooltip: title,
        icon: Badge.count(
          count: notices.count,
          isLabelVisible: notices.count > 0,
          child: const Icon(Icons.notifications_none),
        ),
        onPressed: openNotices,
      ),
    );
  }
}

Future<bool?> _showGlucoseNotices(
  BuildContext context,
  GlucoseDay day,
  DateTime date,
  GlucoseNotices notices, {
  required bool isLab,
}) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(
      isLab ? 'Labramittausten huomautukset' : 'Ilmoitukset ja huomautukset',
    ),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(DateFormat('d.M.y').format(date)),
        Text('${isLab ? 'Vertailualue' : 'Tavoitealue'} ${day.rangeLabel}'),
        const SizedBox(height: 12),
        if (notices.count == 0)
          const Text('Valitulle päivälle ei ole lukemattomia ilmoituksia.'),
        if (notices.below.isNotEmpty)
          _GlucoseNotice(
            title: 'Tavoitealueen alapuolella',
            readings: notices.below.values,
          ),
        if (notices.above.isNotEmpty)
          _GlucoseNotice(
            title: 'Tavoitealueen yläpuolella',
            readings: notices.above.values,
          ),
        const SizedBox(height: 12),
        Text(
          isLab ? 'Huomautukset perustuvat synteettiseen labra-aineistoon.' : 'Ilmoitukset perustuvat tallennettuihin mittauksiin ja näkyvät sovelluksessa.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Sulje'),
      ),
      if (notices.count > 0)
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Merkitse luetuiksi'),
        ),
    ],
  ),
);

class _GlucoseNotice extends StatelessWidget {
  const _GlucoseNotice({required this.title, required this.readings});

  final String title;
  final Iterable<Reading> readings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = readings.last;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          Text('Mittauksia ${readings.length}'),
          Text(
            'Viimeisin klo ${DateFormat.Hm().format(latest.time.toLocal())}, ${decimal(latest.value)} mmol/l',
          ),
        ],
      ),
    );
  }
}
