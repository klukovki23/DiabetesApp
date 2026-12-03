import 'dart:convert';

import 'package:http/http.dart' as http;

import 'health_data.dart';

const labPatient = 'synthetic-diabetes-v1:P00001';
const _labEventType = 'observation.glucose_cgm';
final _labEndpoint = Uri.parse(
  'https://diabetes-app-lab-terveyssovellusten-ohjelmistotuotanto.2.rahtiapp.fi'
  '/api/v1/patients/synthetic-diabetes-v1%3AP00001/events',
);

typedef LabBatch = ({Map<String, Reading> readings, int skipped});

class LabAccessException implements Exception {
  const LabAccessException();
}

class LabGlucose {
  const LabGlucose({this.client});

  final http.Client? client;

  Future<LabBatch> fetch(String key) async {
    final connection = client ?? http.Client();
    try {
      final request =
          http.Request(
              'GET',
              _labEndpoint.replace(
                queryParameters: {
                  'event_types': _labEventType,
                  'limit': '100',
                  'view': 'full',
                  'key': key,
                },
              ),
            )
            ..headers['Accept'] = 'application/json'
            ..followRedirects = false;
      final response = await connection
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const LabAccessException();
      }
      if (response.statusCode != 200) {
        throw const FormatException(
          'Labran palvelu ei palauttanut glukoositietoja.',
        );
      }
      return parseLabGlucose(utf8.decode(response.bodyBytes));
    } finally {
      if (client == null) connection.close();
    }
  }
}

LabBatch parseLabGlucose(String source) {
  final json = jsonDecode(source.replaceFirst(RegExp(r'^\uFEFF'), ''));
  if (json is! Map || json['items'] is! List) throw const FormatException();

  final readings = <String, Reading>{};
  var skipped = 0;
  for (final event in json['items'] as List) {
    final reading = _parseReading(event);
    if (reading == null) {
      skipped++;
    } else {
      readings[reading.id] = reading;
    }
  }
  return (readings: readings, skipped: skipped);
}

Reading? _parseReading(Object? event) {
  if (event
      case {
        'event_id': final String id,
        'patient_id': labPatient,
        'event_type': _labEventType,
        'event_time': final String timestamp,
        'quality': {'status': 'valid'},
        'payload': {'value': final num value, 'unit': 'mg/dL'},
      }
      when id.isNotEmpty && value.isFinite && value > 0) {
    final time = parseIsoMeasurementTime(timestamp);
    final mmol = double.parse((value / 18).toStringAsFixed(2));
    if (time?.isUtc == true && mmol > 0) {
      return Reading(id, time!, mmol, true);
    }
  }
  return null;
}
