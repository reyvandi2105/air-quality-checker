import 'dart:convert';

import 'package:air_quality_checker/services/aqi_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Parses the Jakarta reading and both WAQI attributions', () {
    final payload = jsonDecode('''
{
  "status": "ok",
  "data": {
    "aqi": 94,
    "city": {
      "name": "Kemayoran, Jakarta",
      "url": "https://aqicn.org/city/jakarta/"
    },
    "time": {
      "iso": "2026-11-24T12:00:00+07:00",
      "s": "2026-11-24 12:00:00",
      "tz": "+07:00"
    },
    "attributions": [
      {"name": "BMKG", "url": "https://www.bmkg.go.id/"},
      {"name": "World Air Quality Index Project", "url": "https://waqi.info/"}
    ]
  }
}
''');

    final reading = AqiReading.fromJson(payload);

    expect(reading.aqi, 94);
    expect(reading.stationName, 'Kemayoran, Jakarta');
    expect(reading.stationUrl, 'https://aqicn.org/city/jakarta/');
    expect(reading.measuredAt, DateTime.utc(2026, 11, 24, 5));
    expect(reading.localMeasurementTime, '2026-11-24 12:00:00');
    expect(reading.stationTimezone, '+07:00');
    expect(reading.attributions, [
      {'name': 'BMKG', 'url': 'https://www.bmkg.go.id/'},
      {'name': 'World Air Quality Index Project', 'url': 'https://waqi.info/'},
    ]);
  });
}
