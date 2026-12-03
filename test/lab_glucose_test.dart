import 'dart:convert';

import 'package:diabetes_app/health_data.dart';
import 'package:diabetes_app/lab_glucose.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Based on the ClinicalEvent example in the lab's public OpenAPI schema.
const event = {
  'event_id': 'SYN-P00001-E000010',
  'patient_id': labPatient,
  'event_type': 'observation.glucose_cgm',
  'event_time': '2026-11-01T08:15:00Z',
  'available_at': '2026-11-01T08:16:20Z',
  'payload': {'value': 147.2, 'unit': 'mg/dL'},
  'quality': {'status': 'valid'},
};

void main() {
  test('Parses the documented event shape and skips unusable readings', () {
    final actual = parseLabGlucose(
      jsonEncode({
        'items': [
          event,
          event,
          {
            ...event,
            'quality': {'status': 'invalid'},
          },
          {
            ...event,
            'payload': {'value': null, 'unit': 'mg/dL'},
          },
          {
            ...event,
            'payload': {'value': 147.2, 'unit': 'mmol/L'},
          },
          {...event, 'patient_id': 'synthetic-diabetes-v1:P00002'},
          {...event, 'event_time': '2026-02-31T08:15:00Z'},
        ],
        'next_cursor': null,
      }),
    );
    final reading = actual.readings.values.single;
    expect(reading.time, DateTime.utc(2026, 11, 1, 8, 15));
    expect(reading.value, 8.18);
    expect(actual.skipped, 5);
  });

  test(
    'Makes the requested history call with the key and no redirects',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.scheme, 'https');
        expect(request.url.pathSegments, [
          'api',
          'v1',
          'patients',
          labPatient,
          'events',
        ]);
        expect(request.url.queryParameters, {
          'event_types': 'observation.glucose_cgm',
          'limit': '100',
          'view': 'full',
          'key': 'example key+&',
        });
        expect(request.followRedirects, isFalse);
        return http.Response(
          jsonEncode({
            'items': [event],
            'next_cursor': null,
          }),
          200,
        );
      });
      addTearDown(client.close);
      final batch = await LabGlucose(client: client).fetch('example key+&');
      final data = HealthData(labReadings: batch.readings);
      expect(
        HealthData.decode(data.encode()).labReadings.values.single.value,
        8.18,
      );
      expect(data.hasHealthEntries, isFalse);
      expect(
        HealthData.decode(data.encode(transfer: true)).labReadings,
        isEmpty,
      );
      expect(data.encode(), isNot(contains('example key')));
    },
  );

  test(
    'Reports a key rejection without exposing the request or response',
    () async {
      final client = MockClient(
        (_) async => http.Response('Untrusted response', 403),
      );
      addTearDown(client.close);
      await expectLater(
        LabGlucose(client: client).fetch('example'),
        throwsA(isA<LabAccessException>()),
      );
    },
  );
}
