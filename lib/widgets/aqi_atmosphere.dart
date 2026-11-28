import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum AqiScene {
  good('Good', 0xff166534, 0xffe7f7ec, 0xff358bc6, 0xffa7e5f5, 1, 3, 46),
  moderate(
    'Moderate',
    0xff854d0e,
    0xfffff4ce,
    0xff627f95,
    0xffd3dce0,
    2,
    6,
    58,
  ),
  sensitive(
    'Unhealthy for Sensitive Groups',
    0xff9a3412,
    0xffffebdd,
    0xff837c71,
    0xffdfbd78,
    3,
    9,
    52,
  ),
  unhealthy(
    'Unhealthy',
    0xff991b1b,
    0xffffe8e8,
    0xff62524c,
    0xffbb9160,
    4,
    13,
    40,
  ),
  veryUnhealthy(
    'Very Unhealthy',
    0xff6b21a8,
    0xfff3e8ff,
    0xff413b51,
    0xff8b7991,
    5,
    17,
    60,
  ),
  hazardous(
    'Hazardous',
    0xff881337,
    0xfffce7ef,
    0xff28272e,
    0xff805054,
    6,
    22,
    78,
  );

  const AqiScene(
    this.label,
    this.ink,
    this.fill,
    this.top,
    this.horizon,
    this.layers,
    this.particles,
    this.seconds,
  );
  final String label;
  final int ink, fill, top, horizon, layers, particles, seconds;

  static AqiScene fromAqi(int value) => switch (value) {
    <= 50 => good,
    <= 100 => moderate,
    <= 150 => sensitive,
    <= 200 => unhealthy,
    <= 300 => veryUnhealthy,
    _ => hazardous,
  };
}

class AqiAtmosphere extends StatefulWidget {
  const AqiAtmosphere({super.key, required this.scene});
  final AqiScene? scene;
  @override
  State<AqiAtmosphere> createState() => _AqiAtmosphereState();
}

class _AqiAtmosphereState extends State<AqiAtmosphere>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _clock = AnimationController(vsync: this);
  bool _reduced = false;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _visible = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _syncClock();
  }

  @override
  void didUpdateWidget(AqiAtmosphere oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene != widget.scene) _syncClock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    _syncClock();
  }

  void _syncClock() {
    final scene = widget.scene;
    if (_reduced ||
        !_visible ||
        scene == null ||
        !TickerMode.valuesOf(context).enabled) {
      _clock.stop();
      return;
    }
    final period = Duration(seconds: scene.seconds);
    if (!_clock.isAnimating || _clock.duration != period) {
      _clock.duration = period;
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const neutral = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff344c60), Color(0xff223541), Color(0xff172630)],
        ),
      ),
    );
    final scene = widget.scene;
    final sky = CustomPaint(
      key: ValueKey(scene),
      painter: _SkyPainter(scene, _clock),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              neutral,
              if (_reduced && scene != null) sky,
              if (!_reduced && scene != null)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeInOut,
                  builder: (_, opacity, child) =>
                      Opacity(opacity: opacity, child: child),
                  child: AnimatedSwitcher(
                    // A neutral snapshot immediately discards any outgoing category.

                    duration: const Duration(milliseconds: 650),
                    switchInCurve: Curves.easeInOut,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: sky,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.scene, this.clock) : super(repaint: clock);
  final AqiScene? scene;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final s = scene;
    if (s == null || size.isEmpty) return;
    final bounds = Offset.zero & size;
    final w = size.width, h = size.height;
    final phase = clock.value * math.pi * 2;
    final paint = Paint();
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(s.top), Color(s.horizon), Color(s.top)],
    ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    final glowCenter = Offset(
      w * (.77 + .018 * math.sin(phase)),
      h * (.30 + s.index * .025),
    );
    final radius = w * (.40 + s.index * .07);
    paint.shader = RadialGradient(
      colors: [
        Colors.white.withValues(
          alpha: (.62 - .09 * s.index) * (.94 + .06 * math.cos(phase)),
        ),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: glowCenter, radius: radius));
    canvas.drawCircle(glowCenter, radius, paint);

    // Clear air has isolated high wisps. As visibility drops the light
    // spreads into horizontal banks, then settles into a low, dark veil.
    if (s == AqiScene.good) {
      for (var i = 0; i < 3; i++) {
        final center = Offset(
          w * (.55 + i * .17 + .04 * math.sin(phase)),
          h * (.24 + i * .026),
        );
        final oval = Rect.fromCenter(
          center: center,
          width: w * .38,
          height: h * .023,
        );
        paint.shader = const RadialGradient(
          colors: [Color(0x75ffffff), Colors.transparent],
        ).createShader(oval);
        canvas.drawOval(oval, paint);
      }
    } else if (s == AqiScene.veryUnhealthy || s == AqiScene.hazardous) {
      final band = Rect.fromLTWH(
        0,
        h * (.4 + .018 * math.sin(phase)),
        w,
        h * .6,
      );
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Color(s.top).withValues(alpha: .85)],
      ).createShader(band);
      canvas.drawRect(band, paint);
    }

    for (var i = 0; i < s.layers; i++) {
      final y = h * (.29 + i * .072);
      final drift = math.sin(phase * (1 + i % 2) + i) * w * .07;
      final depth = h * (.035 + .017 * s.index);
      final haze = Path()
        ..moveTo(-w * .2, y + depth)
        ..cubicTo(
          w * .2 + drift,
          y + depth,
          w * .55 + drift,
          y - depth,
          w * 1.2,
          y,
        )
        ..lineTo(w * 1.2, y + depth * 2)
        ..cubicTo(
          w * .7 + drift,
          y - depth * .4,
          w * .35 + drift,
          y + depth * 2,
          -w * .2,
          y + depth * 1.3,
        )
        ..close();
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Color.lerp(
            Colors.white,
            Color(s.horizon),
            s.index / 6,
          )!.withValues(alpha: .30),
          Colors.transparent,
        ],
      ).createShader(haze.getBounds());
      canvas.drawPath(haze, paint);
    }
    paint.shader = null;
    for (var i = 0; i < s.particles; i++) {
      final x = ((i * .618 + .72) % 1) * w + 6 * math.sin(phase + i);
      final y =
          ((i * .381 + .19) % 1) * h + (3 + s.index) * math.cos(phase + i);
      paint.color = Colors.white.withValues(
        alpha: .24 + .09 * math.sin(phase + i),
      );
      canvas.drawCircle(Offset(x, y), .8 + (i % 3) * .45, paint);
    }
    // Shade the reading column while leaving the illuminated horizon visible.
    paint
      ..color = Colors.white
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xcb102433), Color(0xa6102433), Color(0x98102433)],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      scene != old.scene || clock != old.clock;
}
