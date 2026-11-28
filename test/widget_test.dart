import 'dart:async';

import 'package:air_quality_checker/main.dart';
import 'package:air_quality_checker/aqi_landscape.dart';
import 'package:air_quality_checker/widgets/aqi_atmosphere.dart';
import 'package:air_quality_checker/services/aqi_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Use the plugin's in-memory platform for SharedPreferencesAsync widget tests.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

AqiReading _reading(String city, {int aqi = 42, String? stationName}) =>
    AqiReading(
      aqi: aqi,
      stationName: stationName ?? '$city Monitoring Station',
      stationUrl: 'https://example.com/station',
      measuredAt: DateTime.utc(2026, 11, 14, 1),
      localMeasurementTime: '2026-11-14 09:00:00',
      stationTimezone: '+08:00',
      attributions: const [
        {'name': 'Example EPA'},
        {'name': 'World Air Quality Index Project'},
      ],
    );

// Advance the loading state and the finite reading entrance.
Future<void> _finishEntrance(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  test('AQI boundaries select the scene used by the badge and painter', () {
    for (final (value, expected) in [
      (0, AqiScene.good),
      (50, AqiScene.good),
      (51, AqiScene.moderate),
      (100, AqiScene.moderate),
      (101, AqiScene.sensitive),
      (150, AqiScene.sensitive),
      (151, AqiScene.unhealthy),
      (200, AqiScene.unhealthy),
      (201, AqiScene.veryUnhealthy),
      (300, AqiScene.veryUnhealthy),
      (301, AqiScene.hazardous),
    ]) {
      expect(AqiScene.fromAqi(value), expected);
    }
  });
  setUp(() {
    final originalPlatform = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(
      () => SharedPreferencesAsyncPlatform.instance = originalPlatform,
    );
  });

  testWidgets('Loads Makassar once and displays the station reading', (
    tester,
  ) async {
    final requests = <String>[];
    final response = Completer<AqiReading>();
    await tester.pumpWidget(
      MyApp(
        fetchAqi: (city) {
          requests.add(city);
          return response.future;
        },
      ),
    );

    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).controller!.text, 'Makassar');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Fetching air quality data...'), findsOneWidget);

    await tester.enterText(field, ' ');
    await tester.tap(find.text('Search'));
    await tester.pump();
    expect(find.text('Enter a city name.'), findsOneWidget);
    expect(requests, ['Makassar']);

    response.complete(_reading('Makassar', stationName: 'Maros, Indonesia'));
    await _finishEntrance(tester);
    final clouds = find.descendant(
      of: find.byType(AqiLandscape),
      matching: find.byType(SlideTransition),
    );
    final position = tester.widget<SlideTransition>(clouds).position;
    final firstOffset = position.value;
    await tester.pump(const Duration(seconds: 2));
    expect(position.value, isNot(firstOffset));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    for (final label in [
      'Measurement details',
      'Monitoring station',
      'Maros, Indonesia',
      'AIR QUALITY INDEX',
      '42',
      'Good',
      '2026-11-14 09:00:00 (+08:00)',
      'https://example.com/station',
      'World Air Quality Index Project',
      'Example EPA',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(requests, ['Makassar']);
  });

  testWidgets('Searches another city and retries the last submitted city', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(
      MyApp(
        fetchAqi: (city) async {
          requests.add(city);
          if (requests.length == 2) {
            throw const FormatException(
              'WAQI returned an invalid station timezone.',
              'https://api.waqi.info/feed/Surabaya/?token=test-secret',
            );
          }
          return _reading(city, aqi: 125);
        },
      ),
    );
    await _finishEntrance(tester);

    final field = find.byType(TextField);
    await tester.enterText(field, '  Surabaya  ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _finishEntrance(tester);

    expect(
      find.textContaining('Could not load air quality data'),
      findsOneWidget,
    );
    expect(
      find.text('WAQI returned an invalid station timezone.'),
      findsOneWidget,
    );
    expect(find.textContaining('test-secret'), findsNothing);
    expect(find.textContaining('api.waqi.info/feed/'), findsNothing);
    expect(find.text('Makassar Monitoring Station'), findsNothing);

    await tester.enterText(field, 'Bandung');
    await tester.tap(find.text('Retry'));
    await _finishEntrance(tester);

    expect(requests, ['Makassar', 'Surabaya', 'Surabaya']);
    expect(find.text('Surabaya'), findsOneWidget);
    expect(find.text('Surabaya Monitoring Station'), findsOneWidget);
    expect(find.text('125'), findsOneWidget);
    expect(find.text('Unhealthy for Sensitive Groups'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Restores the last successful city after a failed search', (
    tester,
  ) async {
    const key = 'last_searched_city';
    final preferences = SharedPreferencesAsync();
    final requests = <String>[];
    final app = MyApp(
      fetchAqi: (city) async {
        requests.add(city);
        if (city == 'Bandung') {
          throw StateError('Could not connect to WAQI.');
        }
        return _reading(city);
      },
    );

    await tester.pumpWidget(app);
    await _finishEntrance(tester);
    expect(await preferences.getKeys(), isEmpty);

    final field = find.byType(TextField);
    await tester.enterText(field, '  Jakarta  ');
    await tester.tap(find.text('Search'));
    await _finishEntrance(tester);
    expect(await preferences.getString(key), 'Jakarta');
    expect(await preferences.getKeys(), {key});

    await tester.enterText(field, 'Bandung');
    await tester.tap(find.text('Search'));
    await _finishEntrance(tester);
    expect(find.text('Could not connect to WAQI.'), findsOneWidget);
    expect(await preferences.getString(key), 'Jakarta');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await _finishEntrance(tester);

    expect(requests, ['Makassar', 'Jakarta', 'Bandung', 'Jakarta']);
    expect(tester.widget<TextField>(field).controller!.text, 'Jakarta');
    expect(find.bySemanticsLabel('City searched: Jakarta'), findsOneWidget);
  });

  testWidgets('Late response cannot replace the newer city or atmosphere', (
    tester,
  ) async {
    final first = Completer<AqiReading>();
    final last = Completer<AqiReading>();
    final requests = <String>[];
    await tester.pumpWidget(
      MyApp(
        fetchAqi: (city) {
          requests.add(city);
          return city == 'Makassar' ? first.future : last.future;
        },
      ),
    );
    await tester.enterText(find.byType(TextField), 'Jakarta');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    last.complete(_reading('Jakarta', aqi: 350));
    await _finishEntrance(tester);
    first.complete(_reading('Makassar'));
    await _finishEntrance(tester);
    expect(
      tester.widget<AqiAtmosphere>(find.byType(AqiAtmosphere)).scene,
      AqiScene.hazardous,
    );
    expect(find.text('350'), findsOneWidget);
    expect(find.text('Jakarta Monitoring Station'), findsOneWidget);
    expect(requests, ['Makassar', 'Jakarta']);
  });

  testWidgets(
    'Narrow dashboard scrolls with large text and reduced motion settles',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        MyApp(
          fetchAqi: (city) async => _reading(
            city,
            aqi: 120,
            stationName: 'Station with a long monitoring location name',
          ),
        ),
      );
      await _finishEntrance(tester);
      await tester.ensureVisible(find.text('Data sources'));
      await tester.pump();
      expect(find.text('Example EPA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  for (final reduced in [false, true]) {
    testWidgets('Result transitions respect reduced motion = $reduced', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final requests = <String>[];
      var response = Completer<AqiReading>();
      await tester.pumpWidget(
        MyApp(
          fetchAqi: (city) {
            requests.add(city);
            return response.future;
          },
        ),
      );
      final field = find.byType(TextField);
      final formPosition = tester.getTopLeft(field);
      AqiScene? scene() =>
          tester.widget<AqiAtmosphere>(find.byType(AqiAtmosphere)).scene;
      expect(scene(), isNull);
      expect(find.text('Fetching air quality data...'), findsOneWidget);
      expect(
        find.byType(CircularProgressIndicator),
        reduced ? findsNothing : findsOneWidget,
      );
      response.complete(_reading('Makassar'));
      await tester.pump();
      await tester.pump();
      final value = find.text('42');
      expect(scene(), AqiScene.good);
      final initialY = tester.getTopLeft(value).dy;
      await tester.pump(const Duration(milliseconds: 100));
      final midwayY = tester.getTopLeft(value).dy;
      await tester.pump(const Duration(milliseconds: 100));
      final finalY = tester.getTopLeft(value).dy;
      expect(initialY - finalY, closeTo(reduced ? 0 : 8, 0.01));
      if (!reduced) expect(midwayY, inExclusiveRange(finalY, initialY));
      expect(tester.getTopLeft(field), formPosition);

      response = Completer<AqiReading>();
      await tester.tap(find.text('Search'));
      await tester.pump();
      expect(value, findsNothing);
      expect(scene(), isNull);
      expect(find.byType(SelectableText), findsNothing);
      response.completeError(StateError('Could not connect to WAQI.'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Retry'), findsOneWidget);
      expect(scene(), isNull);
      if (reduced) {
        expect(
          find.ancestor(
            of: find.text('Retry'),
            matching: find.byType(TweenAnimationBuilder<double>),
          ),
          findsNothing,
        );
      }
      response = Completer<AqiReading>();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.text('Retry'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      expect(requests, ['Makassar', 'Makassar', 'Makassar']);
      response.complete(_reading('Makassar', aqi: 125));
      await _finishEntrance(tester);
      expect(find.text('Unhealthy for Sensitive Groups'), findsOneWidget);
      expect(requests, hasLength(3));
      expect(scene(), AqiScene.sensitive);
    });
  }
}
