import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

String dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
String decimal(num value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');
double? parseDecimal(String input) {
  final value = input.trim();
  if (!RegExp(r'^\d+(?:[,.]\d+)?$').hasMatch(value)) return null;
  final parsed = double.tryParse(value.replaceAll(',', '.'));
  return parsed?.isFinite == true ? parsed : null;
}

const diaryUnits = {
  'Pulssi': 'lyöntiä/min',
  'Insuliini': 'yks.',
  'Verenpaine': 'mmHg',
  'Hiilihydraatit': 'g',
  'Kesto': 'min',
};
const samsungStepsField = 'Askeleet';
String newId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

enum DiarySection {
  health('Vointi', [
    'Pulssi',
    'Insuliini',
    'Verenpaine',
    'Kanyylin vaihto',
    'Olo ja oireet',
  ]),
  meals('Ruokailu', ['Ateria', 'Hiilihydraatit', 'Muistiinpanot']),
  activity('Liikunta', ['Liikuntalaji', 'Kesto', 'Muistiinpanot']);

  const DiarySection(this.label, this.fields);
  final String label;
  final List<String> fields;

  List<String> get samsungFields =>
      this == activity ? [...fields, samsungStepsField] : fields;
}

class Reading {
  const Reading(this.id, this.time, this.value, this.imported, {this.updated});

  final String id;
  final DateTime time;
  final double value;
  final bool imported;
  final DateTime? updated;

  factory Reading.fromJson(Map<String, dynamic> json) {
    final value = (json['value'] as num).toDouble();
    if (!value.isFinite || value <= 0) throw const FormatException();
    return Reading(
      json['id'] as String,
      DateTime.parse(json['time'] as String),
      value,
      json['imported'] as bool,
      updated: DateTime.tryParse(json['updated'] as String? ?? ''),
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'time': time.toUtc().toIso8601String(),
    'value': value,
    'imported': imported,
    if (updated != null) 'updated': updated!.toUtc().toIso8601String(),
  };
}

class DiaryEntry {
  const DiaryEntry(this.day, this.section, this.values, this.updated);

  final String day;
  final DiarySection section;
  final Map<String, String> values;
  final DateTime updated;

  String get key => '$day/${section.name}';

  factory DiaryEntry.fromJson(
    Map<String, dynamic> json, {
    bool samsung = false,
  }) {
    final day = json['day'] as String;
    if (dayKey(DateTime.parse(day)) != day) throw const FormatException();
    final section = DiarySection.values.byName(json['section'] as String);
    final values = Map<String, String>.from(json['values'] as Map);
    final allowedFields = samsung ? section.samsungFields : section.fields;
    if (values.keys.any((key) => !allowedFields.contains(key))) {
      throw const FormatException();
    }
    return DiaryEntry(
      day,
      section,
      values,
      DateTime.parse(json['updated'] as String),
    );
  }

  Map<String, Object> toJson() => {
    'day': day,
    'section': section.name,
    'values': values,
    'updated': updated.toUtc().toIso8601String(),
  };
}

class HealthData {
  const HealthData({
    this.name = '',
    this.phone = '',
    this.dark = false,
    this.readings = const {},
    this.labReadings = const {},
    this.entries = const {},
    this.samsungEntries = const {},
    this.acknowledgedGlucoseNotices = const {},
    this.range = const GlucoseRange(3.9, 10),
  });

  final String name;
  final String phone;
  final bool dark;
  final Map<String, Reading> readings;
  final Map<String, Reading> labReadings;
  final Map<String, DiaryEntry> entries;
  final Map<String, DiaryEntry> samsungEntries;
  final Set<String> acknowledgedGlucoseNotices;
  final GlucoseRange range;

  bool get hasHealthEntries =>
      readings.isNotEmpty ||
      entries.isNotEmpty ||
      samsungEntries.values.any((entry) => entry.values.isNotEmpty);

  factory HealthData.decode(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['version'] != 1) throw const FormatException();
    final readings = (json['readings'] as List).map(
      (value) => Reading.fromJson(value as Map<String, dynamic>),
    );
    final labReadings = (json['labReadings'] as List? ?? const []).map(
      (value) => Reading.fromJson(value as Map<String, dynamic>),
    );
    final entries = (json['entries'] as List).map(
      (value) => DiaryEntry.fromJson(value as Map<String, dynamic>),
    );
    final samsung = (json['samsungEntries'] as List? ?? const []).map(
      (value) =>
          DiaryEntry.fromJson(value as Map<String, dynamic>, samsung: true),
    );
    return HealthData(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      dark: json['dark'] as bool? ?? false,
      readings: {for (final reading in readings) reading.id: reading},
      labReadings: {for (final reading in labReadings) reading.id: reading},
      entries: {for (final entry in entries) entry.key: entry},
      samsungEntries: {for (final entry in samsung) entry.key: entry},
      acknowledgedGlucoseNotices: {
        ...(json['acknowledgedGlucoseNotices'] as List? ?? const [])
            .whereType<String>(),
      },
      range: GlucoseRange.fromJson(json['range']),
    );
  }

  // The transfer file deliberately contains only health entries.
  String encode({bool transfer = false}) => jsonEncode({
    'version': 1,
    if (!transfer) ...{
      'name': name,
      'phone': phone,
      'dark': dark,
      'range': [range.low, range.high],
    },
    'readings': readings.values.map((reading) => reading.toJson()).toList(),
    if (!transfer && labReadings.isNotEmpty)
      'labReadings': labReadings.values
          .map((reading) => reading.toJson())
          .toList(),
    if (!transfer && acknowledgedGlucoseNotices.isNotEmpty)
      'acknowledgedGlucoseNotices': acknowledgedGlucoseNotices.toList(),
    'entries': entries.values.map((entry) => entry.toJson()).toList(),
    if (samsungEntries.isNotEmpty)
      'samsungEntries': samsungEntries.values
          .map((entry) => entry.toJson())
          .toList(),
  });

  HealthData copyWith({
    String? name,
    String? phone,
    bool? dark,
    Map<String, Reading>? readings,
    Map<String, Reading>? labReadings,
    Map<String, DiaryEntry>? entries,
    Map<String, DiaryEntry>? samsungEntries,
    Set<String>? acknowledgedGlucoseNotices,
    GlucoseRange? range,
  }) => HealthData(
    name: name ?? this.name,
    phone: phone ?? this.phone,
    dark: dark ?? this.dark,
    readings: readings ?? this.readings,
    labReadings: labReadings ?? this.labReadings,
    entries: entries ?? this.entries,
    samsungEntries: samsungEntries ?? this.samsungEntries,
    acknowledgedGlucoseNotices:
        acknowledgedGlucoseNotices ?? this.acknowledgedGlucoseNotices,
    range: range ?? this.range,
  );

  HealthData merge(HealthData imported) => copyWith(
    readings: {
      ...readings,
      for (final reading in imported.readings.values)
        if (readings[reading.id] == null ||
            (reading.updated ?? reading.time).isAfter(
              readings[reading.id]!.updated ?? readings[reading.id]!.time,
            ))
          reading.id: reading,
    },
    entries: _mergeDiary(entries, imported.entries),
    samsungEntries: _mergeDiary(samsungEntries, imported.samsungEntries),
  );

  static Map<String, DiaryEntry> _mergeDiary(
    Map<String, DiaryEntry> existing,
    Map<String, DiaryEntry> imported,
  ) => {
    ...existing,
    for (final entry in imported.values)
      if (existing[entry.key] == null ||
          entry.updated.isAfter(existing[entry.key]!.updated))
        entry.key: entry,
  };
}

class GlucoseRange {
  const GlucoseRange(this.low, this.high);
  final double low;
  final double high;

  bool contains(double value) => low <= value && value <= high;

  static GlucoseRange fromJson(Object? value) {
    if (value case [final num low, final num high]
        when low.isFinite && high.isFinite && low > 0 && low < high) {
      return GlucoseRange(low.toDouble(), high.toDouble());
    }
    return const GlucoseRange(3.9, 10);
  }
}

class DeviceStore {
  const DeviceStore();
  static const channel = MethodChannel('fi.diabetesapp/files');

  Future<HealthData> load() async {
    final source = await channel.invokeMethod<String>('load');
    return source == null ? const HealthData() : HealthData.decode(source);
  }

  Future<void> save(HealthData data) =>
      channel.invokeMethod('save', data.encode());
  Future<String?> pick(bool csv) => channel.invokeMethod<String>('pick', csv);
  Future<void> share(HealthData data) =>
      channel.invokeMethod('share', data.encode(transfer: true));

  Future<Map<String, Object?>> readSamsungDay(DateTime day) async =>
      await channel.invokeMapMethod<String, Object?>(
        'readSamsungDay',
        dayKey(day),
      ) ??
      const {};
}

({Map<String, Reading> readings, int skipped}) parseGlucoseCsv(String source) {
  final clean = source.replaceFirst('\uFEFF', '');
  for (final separator in [';', ',', '\t']) {
    final rows = _csvRows(clean, separator);
    for (final (index, row) in rows.indexed) {
      final headers = row.map((field) => field.trim().toLowerCase()).toList();
      final time = headers.indexWhere(
        (field) => const {
          'timestamp',
          'aikaleima',
          'device timestamp',
          'laitteen aikaleima',
        }.contains(field),
      );
      final glucose = <int>[
        for (final (column, field) in headers.indexed)
          if (const {
            'glucosemmoll',
            'glukoosimmoll',
            'historicglucosemmoll',
            'historicalglucosemmoll',
            'scanglucosemmoll',
            'glukoosihistoriammoll',
            'historiallinenglukoosimmoll',
            'skannattuglukoosimmoll',
          }.contains(field.replaceAll(RegExp(r'[^a-zäö0-9]'), '')))
            column,
      ];
      if (time < 0 || glucose.isEmpty) continue;

      final readings = <String, Reading>{};
      var skipped = 0;
      for (final row in rows.skip(index + 1)) {
        final values = [
          for (final column in glucose)
            if (column < row.length && row[column].trim().isNotEmpty)
              row[column].trim(),
        ];
        if (values.isEmpty) continue;
        final timestamp = time < row.length ? _csvDate(row[time].trim()) : null;
        for (final raw in values) {
          final value = parseDecimal(raw);
          if (timestamp == null || value == null || value <= 0) {
            skipped++;
            continue;
          }
          final id = 'csv/${timestamp.toUtc().toIso8601String()}/$value';
          readings[id] = Reading(id, timestamp, value, true);
        }
      }
      return (readings: readings, skipped: skipped);
    }
  }
  throw const FormatException(
    'CSV-tiedostosta puuttuu aikaleima tai glukoosisarake (mmol/l).',
  );
}

DateTime? _csvDate(String value) {
  final parsed = parseIsoMeasurementTime(value);
  if (parsed != null) return parsed;
  for (final pattern in [
    'd.M.y H:mm',
    'd.M.y H:mm:ss',
    'M-d-y h:mm a',
    'M/d/y h:mm a',
  ]) {
    final date = DateFormat(pattern, 'en_US').tryParseStrict(value);
    if (date != null) return date;
  }
  return null;
}

DateTime? parseIsoMeasurementTime(String value) {
  final iso = RegExp(
    r'^(\d{4}-\d{2}-\d{2})[T ](?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:[.,]\d+)?)?(?:Z|[+-](?:[01]\d|2[0-3]):?[0-5]\d)?$',
  ).firstMatch(value);
  if (iso != null) {
    final day = DateTime.tryParse(iso[1]!);
    return day != null && dayKey(day) == iso[1]
        ? DateTime.tryParse(value)
        : null;
  }
  return null;
}

List<List<String>> _csvRows(String input, String separator) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var index = 0; index < input.length; index++) {
    final char = input[index];
    if (char == '"' && (quoted || field.isEmpty)) {
      if (quoted && index + 1 < input.length && input[index + 1] == '"') {
        field.write('"');
        index++;
      } else {
        quoted = !quoted;
      }
    } else if (!quoted && (char == separator || char == '\n' || char == '\r')) {
      row.add(field.toString());
      field.clear();
      if (char != separator) {
        rows.add(row);
        row = [];
        if (char == '\r' &&
            index + 1 < input.length &&
            input[index + 1] == '\n') {
          index++;
        }
      }
    } else {
      field.write(char);
    }
  }
  if (quoted) return const [];
  if (row.isNotEmpty || field.isNotEmpty) rows.add([...row, field.toString()]);
  return rows;
}
