import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/robot_state.dart';

class RobotEyes extends StatefulWidget {
  const RobotEyes({
    super.key,
    required this.emotion,
    this.eyeColor = const Color(0xFF39FF72),
    this.eyeSize = 0.25,
    this.gaze = Offset.zero,
    this.sleeping = false,
  });

  final FaceEmotion emotion;
  final Color eyeColor;
  /// Approximate fraction of available face width used by each eye.
  final double eyeSize;
  final Offset gaze;
  final bool sleeping;

  @override
  State<RobotEyes> createState() => _RobotEyesState();
}

class _RobotEyesState extends State<RobotEyes>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blink;
  Timer? _blinkTimer;
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 115),
      value: 1,
    );
    _scheduleBlink();
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer = Timer(Duration(milliseconds: 1800 + _random.nextInt(4200)), () async {
      if (!mounted) return;
      if (widget.emotion == FaceEmotion.neutral || widget.emotion == FaceEmotion.listening) {
        await _blink.animateTo(0, curve: Curves.easeIn);
        if (mounted) await _blink.animateTo(1, curve: Curves.easeOut);
      }
      if (mounted) _scheduleBlink();
    });
  }

  @override
  void didUpdateWidget(covariant RobotEyes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.emotion != widget.emotion) _scheduleBlink();
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final eyeWidth = math.min(
        constraints.maxWidth * widget.eyeSize,
        constraints.maxHeight * 0.68,
      );
      final eyeHeight = eyeWidth * 1.12;
      return AnimatedBuilder(
        animation: _blink,
        builder: (context, _) {
          return Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _eye(eyeWidth, eyeHeight, left: true),
                SizedBox(width: constraints.maxWidth * 0.10),
                _eye(eyeWidth, eyeHeight, left: false),
              ],
            ),
          );
        },
      );
    });
  }

  Widget _eye(double width, double height, {required bool left}) {
    final closed = widget.sleeping || widget.emotion == FaceEmotion.sleepy;
    final blinkScale = closed ? 0.07 : _blink.value;
    final winkClosed = widget.emotion == FaceEmotion.wink && !left;
    return Transform.translate(
      offset: Offset(widget.gaze.dx * 12, widget.gaze.dy * 9),
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _EyePainter(
            color: widget.eyeColor,
            emotion: widget.emotion,
            verticalScale: winkClosed ? 0.07 : blinkScale,
            left: left,
          ),
        ),
      ),
    );
  }
}

class _EyePainter extends CustomPainter {
  _EyePainter({
    required this.color,
    required this.emotion,
    required this.verticalScale,
    required this.left,
  });

  final Color color;
  final FaceEmotion emotion;
  final double verticalScale;
  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.43;
    final rect = Rect.fromCenter(
      center: center,
      width: radius * 2,
      height: radius * 2 * verticalScale,
    );

    final glow = Paint()
      ..color = color.withOpacity(0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24);
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    if (emotion == FaceEmotion.happy) {
      final path = Path()
        ..moveTo(size.width * 0.08, size.height * 0.62)
        ..quadraticBezierTo(size.width * 0.5, size.height * 0.05,
            size.width * 0.92, size.height * 0.62);
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.12
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, p);
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withOpacity(0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.25
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      return;
    }

    if (emotion == FaceEmotion.sad || emotion == FaceEmotion.angry) {
      final path = Path();
      if (emotion == FaceEmotion.sad) {
        path.moveTo(size.width * 0.08, size.height * 0.35);
        path.quadraticBezierTo(size.width * 0.5, size.height * 0.95,
            size.width * 0.92, size.height * 0.35);
      } else {
        path.moveTo(size.width * 0.08, size.height * 0.25);
        path.lineTo(size.width * 0.92, size.height * 0.48);
      }
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.13
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, p);
      return;
    }

    if (emotion == FaceEmotion.surprised) {
      canvas.drawCircle(center, radius * 0.68, glow);
      canvas.drawCircle(center, radius * 0.68, fill);
      return;
    }

    canvas.drawOval(rect, glow);
    canvas.drawOval(rect, fill);

    if (emotion == FaceEmotion.listening || emotion == FaceEmotion.speaking) {
      final pulse = Paint()
        ..color = color.withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawOval(rect.inflate(5), pulse);
    }
  }

  @override
  bool shouldRepaint(covariant _EyePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.emotion != emotion ||
      oldDelegate.verticalScale != verticalScale;
}
