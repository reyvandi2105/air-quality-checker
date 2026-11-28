import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AqiReading {
  const AqiReading({
    required this.aqi,
    required this.stationName,
    required this.stationUrl,
    required this.measuredAt,
    required this.localMeasurementTime,
    required this.stationTimezone,
    required this.attributions,
  });

  final int aqi;
  final String stationName;
  final String stationUrl;
  final DateTime measuredAt;
  final String localMeasurementTime;
  final String stationTimezone;
  final List<Map<String, dynamic>> attributions;

  factory AqiReading.fromJson(Object? payload) {
    if (payload is! Map<String, dynamic> || payload['status'] is! String) {
      throw const FormatException(
        'The WAQI response is missing a valid status.',
      );
    }
    if (payload['status'] != 'ok') {
      throw StateError(
        'WAQI rejected the request. Check the city and API token.',
      );
    }

    final data = payload['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('The WAQI response is missing reading data.');
    }
    final aqi = data['aqi'];
    if (aqi is! int || aqi < 0) {
      throw const FormatException('WAQI AQI must be a non-negative integer.');
    }

    final station = data['city'];
    final name = station is Map<String, dynamic> ? station['name'] : null;
    final url = station is Map<String, dynamic> ? station['url'] : null;
    if (name is! String || url is! String || name.isEmpty || url.isEmpty) {
      throw const FormatException('WAQI returned invalid station information.');
    }

    final time = data['time'];
    if (time is! Map<String, dynamic>) {
      throw const FormatException(
        'WAQI returned invalid measurement time data.',
      );
    }
    final iso = time['iso'];
    final measuredAt = iso is String ? DateTime.tryParse(iso) : null;
    if (measuredAt == null) {
      throw const FormatException('WAQI returned an invalid measurement time.');
    }

    final localMeasurementTime = time['s'];
    if (localMeasurementTime is! String ||
        localMeasurementTime.trim().isEmpty) {
      throw const FormatException(
        'WAQI returned an invalid local measurement time.',
      );
    }

    final stationTimezone = time['tz'];
    if (stationTimezone is! String || stationTimezone.trim().isEmpty) {
      throw const FormatException('WAQI returned an invalid station timezone.');
    }

    final sources = data['attributions'];
    if (sources is! List ||
        sources.any((source) => source is! Map<String, dynamic>)) {
      throw const FormatException('WAQI returned invalid source attributions.');
    }

    return AqiReading(
      aqi: aqi,
      stationName: name,
      stationUrl: url,
      measuredAt: measuredAt,
      localMeasurementTime: localMeasurementTime,
      stationTimezone: stationTimezone,
      attributions: List.unmodifiable(
        sources.cast<Map<String, dynamic>>().map(
          Map<String, dynamic>.unmodifiable,
        ),
      ),
    );
  }
}

class AqiService {
  const AqiService();

  static const _token = String.fromEnvironment('WAQI_TOKEN');

  Future<AqiReading> fetchByCity(String city) async {
    if (_token.trim().isEmpty) {
      throw StateError(
        'WAQI_TOKEN is missing. Set it with --dart-define-from-file.',
      );
    }

    final query = city.trim();
    if (query.isEmpty) {
      throw ArgumentError('Enter a city name.');
    }

    final feed = query.toLowerCase() == 'makassar'
        ? 'geo:-5.1477;119.4327'
        : query;
    final uri = Uri(
      scheme: 'https',
      host: 'api.waqi.info',
      pathSegments: ['feed', feed, ''],
      queryParameters: {'token': _token},
    );

    final http.Response response;
    try {
      response = await http.get(uri).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw TimeoutException('The WAQI request timed out after 15 seconds.');
    } on http.ClientException {
      throw StateError('Could not connect to WAQI.');
    }

    if (response.statusCode != 200) {
      throw StateError('WAQI returned HTTP ${response.statusCode}.');
    }

    final Object? payload;
    try {
      payload = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const FormatException('WAQI returned invalid JSON.');
    }
    return AqiReading.fromJson(payload);
  }
}
