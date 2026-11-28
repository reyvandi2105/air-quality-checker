import 'package:material_ui/material_ui.dart';

import 'widgets/aqi_atmosphere.dart';

/// The landscape is painted once per size and category. Only the transform of
/// the small cloud bank changes while the reading is on screen.
class AqiLandscape extends StatefulWidget {
  const AqiLandscape({super.key, required this.scene});
  final AqiScene scene;

  @override
  State<AqiLandscape> createState() => _AqiLandscapeState();
}

class _AqiLandscapeState extends State<AqiLandscape>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  late final _position = Tween<Offset>(
    begin: const Offset(-.22, .03),
    end: const Offset(.16, -.03),
  ).animate(_drift.drive(CurveTween(curve: Curves.easeInOut)));
  bool _visible = true;
  bool _motion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _visible = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (!_visible || !_motion) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: _LakePainter(widget.scene)),
          ),
          Positioned(
            right: 4,
            top: 18,
            width: 142,
            height: 56,
            child: SlideTransition(
              position: _position,
              child: const RepaintBoundary(
                child: CustomPaint(painter: _CloudPainter()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LakePainter extends CustomPainter {
  const _LakePainter(this.scene);
  final AqiScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    // A normalized landscape keeps the shoreline aligned across screen sizes.
    canvas.save();
    canvas.scale(size.width / 480, size.height / 310);
    const bounds = Rect.fromLTWH(0, 0, 480, 310);
    final top = Color(scene.top);
    final horizon = Color(scene.horizon);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, horizon, Color.lerp(top, const Color(0xff246c86), .52)!],
        stops: const [0, .69, 1],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    paint.shader = null;
    paint.color = Color.lerp(horizon, Colors.white, .65)!;
    canvas.drawCircle(const Offset(388, 99), 17, paint);
    // Two distant ridges break up the horizon, with a quiet lake below.
    paint.color = Color.lerp(top, horizon, .45)!;
    final ridge = Path()
      ..moveTo(0, 193)
      ..quadraticBezierTo(51, 174, 93, 192)
      ..quadraticBezierTo(139, 209, 196, 196)
      ..quadraticBezierTo(228, 180, 263, 193)
      ..quadraticBezierTo(309, 205, 345, 184)
      ..quadraticBezierTo(389, 154, 430, 176)
      ..lineTo(480, 161)
      ..lineTo(480, 216)
      ..lineTo(0, 216)
      ..close();
    canvas.drawPath(ridge, paint);
    paint.color = Color.lerp(top, horizon, .25)!;
    canvas.drawPath(
      Path()
        ..moveTo(244, 216)
        ..quadraticBezierTo(298, 215, 347, 195)
        ..quadraticBezierTo(372, 184, 401, 192)
        ..quadraticBezierTo(427, 198, 480, 177)
        ..lineTo(480, 216)
        ..close(),
      paint,
    );
    paint.color = Colors.white.withValues(alpha: .30);
    paint.strokeCap = StrokeCap.round;
    for (var i = 0; i < 19; i++) {
      final x = (i * 73 % 450).toDouble();
      final y = (220 + i * 17 % 49).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x + 8 + i % 5 * 4, y), paint);
    }
    paint.color = Color.lerp(const Color(0xff499879), top, .38)!;
    canvas.drawPath(
      Path()
        ..moveTo(0, 256)
        ..cubicTo(120, 236, 198, 284, 320, 263)
        ..quadraticBezierTo(423, 241, 480, 250)
        ..lineTo(480, 310)
        ..lineTo(0, 310)
        ..close(),
      paint,
    );
    paint.color = Color.lerp(const Color(0xff245f50), top, .24)!;
    canvas.drawPath(
      Path()
        ..moveTo(0, 280)
        ..cubicTo(147, 238, 284, 314, 480, 264)
        ..lineTo(480, 310)
        ..lineTo(0, 310)
        ..close(),
      paint,
    );
    paint.shader = const LinearGradient(
      colors: [Color(0xb31a3249), Color(0x071a3249)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LakePainter oldDelegate) => oldDelegate.scene != scene;
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cloud = Path()
      ..moveTo(6, 34)
      ..quadraticBezierTo(6, 27, 20, 26)
      ..cubicTo(24, 14, 35, 14, 42, 19)
      ..cubicTo(49, 0, 74, 0, 84, 20)
      ..quadraticBezierTo(102, 13, 110, 26)
      ..quadraticBezierTo(130, 24, 135, 35)
      ..cubicTo(111, 40, 27, 42, 6, 34)
      ..close();
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xe6ffffff), Color(0x66e0eef4)],
      ).createShader(cloud.getBounds());
    canvas.drawPath(cloud, paint);
  }

  @override
  bool shouldRepaint(_CloudPainter oldDelegate) => false;
}
