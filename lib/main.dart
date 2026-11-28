import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/aqi_service.dart';
import 'aqi_landscape.dart';
import 'widgets/aqi_atmosphere.dart';

void main() => runApp(const MyApp());

const _appTitle = 'Air Quality Checker';

const _ink = Color(0xFFE2E8F0);
const _secondary = Color(0xFF94A3B8);
const _blue = Color(0xFF38BDF8);
const _glassBorder = Color(0x33FFFFFF);
const _error = Color(0xFFFCA5A5);
const _errorSurface = Color(0x40EF4444);
const _night = Color(0xFF0B1220);
const _label = TextStyle(
  fontSize: 13,
  color: _secondary,
  fontWeight: FontWeight.w500,
  letterSpacing: .4,
);
const _heading = TextStyle(
  fontSize: 18,
  color: Colors.white,
  fontWeight: FontWeight.w600,
);
const _value = TextStyle(fontSize: 16, color: Colors.white);

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.fetchAqi});

  final Future<AqiReading> Function(String city)? fetchAqi;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: _blue,
              brightness: Brightness.dark,
            ).copyWith(
              primary: _blue,
              onPrimary: Colors.white,
              surface: _night,
              onSurface: _ink,
              onSurfaceVariant: _secondary,
              error: _error,
            ),
        scaffoldBackgroundColor: _night,
      ),
      home: AirQualityDashboard(fetchAqi: fetchAqi),
    );
  }
}

class AirQualityDashboard extends StatefulWidget {
  const AirQualityDashboard({super.key, this.fetchAqi});

  final Future<AqiReading> Function(String city)? fetchAqi;

  @override
  State<AirQualityDashboard> createState() => _AirQualityDashboardState();
}

class _AirQualityDashboardState extends State<AirQualityDashboard> {
  static const _initialCity = 'Makassar';
  static const _lastCityKey = 'last_searched_city';

  final _cityController = TextEditingController(text: _initialCity);
  late final _preferences = SharedPreferencesAsync();
  var _requestedCity = _initialCity;
  late Future<AqiReading> _reading;
  var _searchId = 0;
  var _lastSuccessfulSearchId = 0;
  Future<void> _pendingSave = Future<void>.value();
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _reading = _restoreCity()..ignore();
  }

  Future<AqiReading> _restoreCity() async {
    String? savedCity;
    try {
      savedCity = (await _preferences.getString(_lastCityKey))?.trim();
    } on Exception {
      // A storage failure should not prevent the default search.
    }
    if (!mounted) throw StateError('The dashboard was closed.');
    if (_searchId != 0) return _reading;

    if (savedCity != null && savedCity.isNotEmpty) {
      _requestedCity = savedCity;
      if (_cityController.text == _initialCity) {
        _cityController.text = savedCity;
      }
    }
    return _fetch(_requestedCity);
  }

  Future<AqiReading> _fetch(String city, {int? searchId}) {
    final fetchAqi = widget.fetchAqi ?? const AqiService().fetchByCity;
    final request = _fetchWithDiagnostics(fetchAqi, city).then((reading) {
      if (searchId != null && searchId > _lastSuccessfulSearchId) {
        _lastSuccessfulSearchId = searchId;
        // Serialize writes so an older save cannot finish after a newer one.
        _pendingSave = _pendingSave.then((_) => _saveCity(city));
      }
      return reading;
    });
    // An immediate failure can arrive before FutureBuilder subscribes.
    request.ignore();
    return request;
  }

  Future<void> _saveCity(String city) async {
    try {
      await _preferences.setString(_lastCityKey, city);
    } on Exception {
      // The air quality reading is still usable when storage is unavailable.
    }
  }

  Future<AqiReading> _fetchWithDiagnostics(
    Future<AqiReading> Function(String city) fetchAqi,
    String city,
  ) async {
    try {
      return await fetchAqi(city);
    } catch (error, stack) {
      assert(() {
        debugPrintStack(
          label: 'WAQI ${error.runtimeType}: ${_errorDetail(error)}',
          stackTrace: stack,
        );
        return true;
      }());
      rethrow;
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  void _search() {
    final query = _cityController.text.trim();
    if (query.isEmpty) {
      setState(() => _searchError = 'Enter a city name.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _requestedCity = query;
      _reading = _fetch(query, searchId: ++_searchId);
      _searchError = null;
    });
  }

  void _retry() {
    final request = _fetch(_requestedCity, searchId: ++_searchId);
    setState(() {
      _reading = request;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<AqiReading>(
        future: _reading,
        builder: (context, snapshot) {
          final reading = snapshot.connectionState == ConnectionState.done
              ? snapshot.data
              : null;
          final scene = reading == null ? null : AqiScene.fromAqi(reading.aqi);
          return Stack(
            fit: StackFit.expand,
            children: [
              // The distant atmosphere stays still behind the moving cloud layer.
              MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: AqiAtmosphere(scene: scene),
              ),
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _cityController,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (_) => _search(),
                                  style: _value,
                                  cursorColor: _blue,
                                  decoration: InputDecoration(
                                    labelText: 'City',
                                    labelStyle: const TextStyle(
                                      color: _secondary,
                                    ),
                                    hintText: 'e.g. Jakarta, Makassar, Tokyo',
                                    hintStyle: TextStyle(
                                      color: _secondary.withValues(alpha: .6),
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      color: _secondary,
                                    ),
                                    filled: true,
                                    fillColor: Colors.white.withValues(
                                      alpha: .07,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 18,
                                    ),
                                    border: _searchBorder(_glassBorder),
                                    enabledBorder: _searchBorder(_glassBorder),
                                    focusedBorder: _searchBorder(
                                      _blue,
                                      width: 1.5,
                                    ),
                                    errorStyle: const TextStyle(
                                      color: _error,
                                      fontSize: 13,
                                    ),
                                    errorText: _searchError,
                                    errorMaxLines: 2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _GlassButton(label: 'Search', onPressed: _search),
                            ],
                          ),
                          const SizedBox(height: 24),
                          _buildReading(context, snapshot, scene),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReading(
    BuildContext context,
    AsyncSnapshot<AqiReading> snapshot,
    AqiScene? scene,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return _Entrance(
        key: const ValueKey('loading'),
        duration: const Duration(milliseconds: 120),
        child: _panel(
          primary: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 156),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (MediaQuery.disableAnimationsOf(context))
                  const Icon(Icons.hourglass_empty, size: 36, color: _blue)
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: const Text(
                    'Fetching air quality data...',
                    style: TextStyle(color: _secondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final reading = snapshot.data;
    if (reading == null) {
      return _Entrance(
        key: const ValueKey('error'),
        duration: const Duration(milliseconds: 160),
        child: _panel(
          tint: _errorSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  'Could not load air quality data for $_requestedCity.',
                  style: _heading.copyWith(color: _error),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorDetail(snapshot.error),
                style: const TextStyle(color: _error, fontSize: 16),
              ),
              const SizedBox(height: 16),
              _GlassButton(label: 'Retry', onPressed: _retry),
            ],
          ),
        ),
      );
    }

    final category = scene!.label;
    const projectName = 'World Air Quality Index Project';
    final sourceNames = {
      projectName,
      for (final source in reading.attributions)
        if (source['name'] case final String name when name.trim().isNotEmpty)
          name.trim(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Entrance(
          key: ObjectKey(_reading),
          duration: const Duration(milliseconds: 200),
          slide: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(child: AqiLandscape(scene: scene)),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 310),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 62),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 22,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _requestedCity,
                                semanticsLabel:
                                    'City searched: $_requestedCity',
                                style: _heading.copyWith(fontSize: 22),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'AIR QUALITY INDEX',
                          style: _label.copyWith(
                            color: Colors.white,
                            letterSpacing: 1.6,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${reading.aqi}',
                            style: const TextStyle(
                              fontSize: 96,
                              height: 1.05,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -3,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(category, style: _heading.copyWith(fontSize: 22)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _Entrance(
          duration: const Duration(milliseconds: 160),
          child: _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: const Text('Measurement details', style: _heading),
                ),
                const SizedBox(height: 16),
                const Text('Monitoring station', style: _label),
                const SizedBox(height: 4),
                Text(reading.stationName, style: _value),
                const SizedBox(height: 16),
                const Text('Measurement time', style: _label),
                const SizedBox(height: 4),
                Text(
                  '${reading.localMeasurementTime} (${reading.stationTimezone})',
                  style: _value,
                ),
                const SizedBox(height: 16),
                const Text('Station URL', style: _label),
                const SizedBox(height: 4),
                SelectableText(
                  reading.stationUrl,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF7DD3FC),
                  ),
                ),
                Divider(height: 28, color: Colors.white.withValues(alpha: .12)),
                const Text('Data sources', style: _label),
                for (final name in sourceNames)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      name,
                      style: const TextStyle(fontSize: 14, color: _secondary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _panel({
    required Widget child,
    bool primary = false,
    Color tint = Colors.white,
  }) {
    return _GlassPanel(
      tint: tint,
      opacity: tint == _errorSurface ? _errorSurface.a : .08,
      borderRadius: primary ? 24 : 20,
      padding: EdgeInsets.all(primary ? 28 : 24),
      child: child,
    );
  }

  String _errorDetail(Object? error) {
    // Display only messages the service constructs without request data.
    const safeMessages = {
      'WAQI_TOKEN is missing. Set it with --dart-define-from-file.',
      'Could not connect to WAQI.',
      'WAQI rejected the request. Check the city and API token.',
      'WAQI returned invalid JSON.',
      'The WAQI response is missing a valid status.',
      'The WAQI response is missing reading data.',
      'WAQI AQI must be a non-negative integer.',
      'WAQI returned invalid station information.',
      'WAQI returned invalid measurement time data.',
      'WAQI returned an invalid measurement time.',
      'WAQI returned an invalid local measurement time.',
      'WAQI returned an invalid station timezone.',
      'WAQI returned invalid source attributions.',
    };
    final message = switch (error) {
      StateError(:final message) => message,
      FormatException(:final message) => message,
      _ => '',
    };
    if (safeMessages.contains(message) ||
        RegExp(r'^WAQI returned HTTP [0-9]{3}\.$').hasMatch(message)) {
      return message;
    }
    if (error is TimeoutException) {
      return 'The WAQI request timed out.';
    }
    return 'An unexpected error occurred while loading the WAQI reading.\n'
        'Error type: ${error.runtimeType}';
  }
}

OutlineInputBorder _searchBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color, width: width),
    );

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.tint = Colors.white,
    this.opacity = .08,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.all(24),
  });
  final Widget child;
  final Color tint;
  final double opacity;
  final double borderRadius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: opacity),
            tint.withValues(alpha: opacity * .55),
          ],
        ),
        border: Border.all(color: tint.withValues(alpha: .18)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _GlassButton extends StatefulWidget {
  const _GlassButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;
  @override
  State<_GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<_GlassButton> {
  final _states = WidgetStatesController();
  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(18);
    return ValueListenableBuilder<Set<WidgetState>>(
      valueListenable: _states,
      builder: (context, states, button) {
        final pressed = states.contains(WidgetState.pressed);
        return AnimatedScale(
          scale: pressed && !reduced ? .96 : 1,
          duration: reduced ? Duration.zero : const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                colors: pressed
                    ? const [Color(0xFF0EA5E9), Color(0xFF245A91)]
                    : const [_blue, Color(0xFF0284C7)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: .25)),
              boxShadow: [
                BoxShadow(
                  color: _blue.withValues(alpha: pressed ? .25 : .45),
                  blurRadius: pressed ? 10 : 22,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: button,
          ),
        );
      },
      child: FilledButton(
        statesController: _states,
        onPressed: widget.onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 54),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: .3,
          ),
        ),
        child: Text(widget.label),
      ),
    );
  }
}

/// Only the current snapshot is mounted. Painting the entrance leaves the
/// surrounding form and the panel's layout bounds in place.
class _Entrance extends StatelessWidget {
  const _Entrance({
    super.key,
    required this.child,
    required this.duration,
    this.slide = false,
  });

  final Widget child;
  final Duration duration;
  final bool slide;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: slide ? Curves.easeOutCubic : Curves.easeOut,
      child: child,
      builder: (context, progress, content) {
        // A shallow fade keeps the final reading legible from its first frame.
        final faded = Opacity(
          opacity: 0.95 + 0.05 * progress,
          alwaysIncludeSemantics: true,
          child: content,
        );
        if (!slide) return faded;
        return Transform.translate(
          offset: Offset(0, 8 * (1 - progress)),
          child: faded,
        );
      },
    );
  }
}
