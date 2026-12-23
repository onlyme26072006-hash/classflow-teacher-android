import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Builds a closed, C1-continuous undulating wavy rounded-rectangle path.
/// The wave count is snapped to an integer along the full perimeter so the
/// undulating edge joins seamlessly without discontinuities.
Path buildWavyRoundedRectPath(
  Size size, {
  double inset = 6.0,
  double cornerRadius = 24.0,
  double waveAmplitude = 3.2,
  double waveLength = 42.0,
  double phase = 0.0,
}) {
  final left = inset;
  final top = inset;
  final right = math.max(left + 20, size.width - inset);
  final bottom = math.max(top + 20, size.height - inset);
  final w = right - left;
  final h = bottom - top;
  final r = math.min(cornerRadius, math.min(w, h) * 0.42);

  final straightTop = math.max(0.0, w - 2 * r);
  final straightRight = math.max(0.0, h - 2 * r);
  final straightBottom = straightTop;
  final straightLeft = straightRight;
  final arcLen = 0.5 * math.pi * r;

  final segments = <double>[
    straightTop,
    arcLen,
    straightRight,
    arcLen,
    straightBottom,
    arcLen,
    straightLeft,
    arcLen,
  ];
  final totalLen = segments.fold<double>(0.0, (sum, len) => sum + len);
  if (totalLen <= 0) {
    return Path()..addRect(Rect.fromLTWH(left, top, w, h));
  }

  final waveCount = math.max(10, (totalLen / waveLength).round());
  final samples = math.max(160, waveCount * 10);

  final points = <Offset>[];
  for (var i = 0; i < samples; i++) {
    final s = (i / samples) * totalLen;
    final sample = _sampleRoundedRect(
      s: s,
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      r: r,
      segments: segments,
    );
    final waveOffset = waveAmplitude *
        math.sin((2 * math.pi * waveCount * (s / totalLen)) + phase);
    points.add(
      Offset(
        sample.point.dx + sample.normal.dx * waveOffset,
        sample.point.dy + sample.normal.dy * waveOffset,
      ),
    );
  }

  final path = Path();
  if (points.isEmpty) return path;

  // Smooth Catmull-Rom-like quadratic midpoint loop.
  final firstMid = Offset(
    (points.last.dx + points.first.dx) / 2,
    (points.last.dy + points.first.dy) / 2,
  );
  path.moveTo(firstMid.dx, firstMid.dy);
  for (var i = 0; i < points.length; i++) {
    final curr = points[i];
    final next = points[(i + 1) % points.length];
    final mid = Offset((curr.dx + next.dx) / 2, (curr.dy + next.dy) / 2);
    path.quadraticBezierTo(curr.dx, curr.dy, mid.dx, mid.dy);
  }
  path.close();
  return path;
}

class _RectSample {
  final Offset point;
  final Offset normal;
  const _RectSample(this.point, this.normal);
}

_RectSample _sampleRoundedRect({
  required double s,
  required double left,
  required double top,
  required double right,
  required double bottom,
  required double r,
  required List<double> segments,
}) {
  var rem = s;

  // 0: Top straight
  if (rem <= segments[0]) {
    return _RectSample(
      Offset(left + r + rem, top),
      const Offset(0, -1),
    );
  }
  rem -= segments[0];

  // 1: Top-right arc (-pi/2 to 0)
  if (rem <= segments[1] && r > 0) {
    final a = -math.pi / 2 + (rem / r);
    final cx = right - r;
    final cy = top + r;
    return _RectSample(
      Offset(cx + r * math.cos(a), cy + r * math.sin(a)),
      Offset(math.cos(a), math.sin(a)),
    );
  }
  rem -= segments[1];

  // 2: Right straight
  if (rem <= segments[2]) {
    return _RectSample(
      Offset(right, top + r + rem),
      const Offset(1, 0),
    );
  }
  rem -= segments[2];

  // 3: Bottom-right arc (0 to pi/2)
  if (rem <= segments[3] && r > 0) {
    final a = rem / r;
    final cx = right - r;
    final cy = bottom - r;
    return _RectSample(
      Offset(cx + r * math.cos(a), cy + r * math.sin(a)),
      Offset(math.cos(a), math.sin(a)),
    );
  }
  rem -= segments[3];

  // 4: Bottom straight
  if (rem <= segments[4]) {
    return _RectSample(
      Offset(right - r - rem, bottom),
      const Offset(0, 1),
    );
  }
  rem -= segments[4];

  // 5: Bottom-left arc (pi/2 to pi)
  if (rem <= segments[5] && r > 0) {
    final a = math.pi / 2 + (rem / r);
    final cx = left + r;
    final cy = bottom - r;
    return _RectSample(
      Offset(cx + r * math.cos(a), cy + r * math.sin(a)),
      Offset(math.cos(a), math.sin(a)),
    );
  }
  rem -= segments[5];

  // 6: Left straight
  if (rem <= segments[6]) {
    return _RectSample(
      Offset(left, bottom - r - rem),
      const Offset(-1, 0),
    );
  }
  rem -= segments[6];

  // 7: Top-left arc (pi to 3*pi/2)
  final a = math.pi + (r > 0 ? rem / r : 0);
  final cx = left + r;
  final cy = top + r;
  return _RectSample(
    Offset(cx + r * math.cos(a), cy + r * math.sin(a)),
    Offset(math.cos(a), math.sin(a)),
  );
}

class WavyCardClipper extends CustomClipper<Path> {
  final double inset;
  final double cornerRadius;
  final double waveAmplitude;
  final double waveLength;
  final double phase;

  const WavyCardClipper({
    this.inset = 6.0,
    this.cornerRadius = 24.0,
    this.waveAmplitude = 3.2,
    this.waveLength = 42.0,
    this.phase = 0.0,
  });

  @override
  Path getClip(Size size) {
    return buildWavyRoundedRectPath(
      size,
      inset: inset,
      cornerRadius: cornerRadius,
      waveAmplitude: waveAmplitude,
      waveLength: waveLength,
      phase: phase,
    );
  }

  @override
  bool shouldReclip(covariant WavyCardClipper oldClipper) {
    return oldClipper.inset != inset ||
        oldClipper.cornerRadius != cornerRadius ||
        oldClipper.waveAmplitude != waveAmplitude ||
        oldClipper.waveLength != waveLength ||
        oldClipper.phase != phase;
  }
}

class _WavyCardPainter extends CustomPainter {
  final double inset;
  final double cornerRadius;
  final double waveAmplitude;
  final double waveLength;
  final double phase;
  final Color borderColor;
  final Color accentColor;
  final bool isPressed;

  const _WavyCardPainter({
    required this.inset,
    required this.cornerRadius,
    required this.waveAmplitude,
    required this.waveLength,
    required this.phase,
    required this.borderColor,
    required this.accentColor,
    required this.isPressed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outerPath = buildWavyRoundedRectPath(
      size,
      inset: inset,
      cornerRadius: cornerRadius,
      waveAmplitude: waveAmplitude,
      waveLength: waveLength,
      phase: phase,
    );

    // Subtle soft blue drop shadow.
    final shadowPaint = Paint()
      ..color = AppColors.primaryBlue.withValues(alpha: isPressed ? 0.16 : 0.10)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isPressed ? 10 : 7);
    canvas.save();
    canvas.translate(0, isPressed ? 2 : 4);
    canvas.drawPath(outerPath, shadowPaint);
    canvas.restore();

    // Pure white card surface with subtle ice-blue bottom highlight.
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          isPressed ? AppColors.surfaceTint : const Color(0xFFF9FCFF),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(outerPath, fillPaint);

    // Soft decorative flowing wave inside the right edge.
    canvas.save();
    canvas.clipPath(outerPath);
    final ribbonPath = Path()
      ..moveTo(size.width * 0.56, size.height)
      ..cubicTo(
        size.width * 0.68,
        size.height * 0.62,
        size.width * 0.84,
        size.height * 0.82,
        size.width,
        size.height * 0.42,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      ribbonPath,
      Paint()..color = accentColor.withValues(alpha: 0.10),
    );
    canvas.restore();

    // Secondary delicate inner wave stroke.
    final innerWavePath = buildWavyRoundedRectPath(
      size,
      inset: inset + 3.5,
      cornerRadius: math.max(12.0, cornerRadius - 3.0),
      waveAmplitude: waveAmplitude * 0.65,
      waveLength: waveLength,
      phase: phase + math.pi * 0.65,
    );
    canvas.drawPath(
      innerWavePath,
      Paint()
        ..color = AppColors.skyBlue.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Primary crisp undulating blue border.
    canvas.drawPath(
      outerPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isPressed ? 2.2 : 1.75
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _WavyCardPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isPressed != isPressed ||
        oldDelegate.phase != phase ||
        oldDelegate.waveAmplitude != waveAmplitude;
  }
}

/// Interactive card with a smooth undulating wavy blue-and-white border and
/// tactile spring press feedback for the feature selection list.
class WavyBorderCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color borderColor;
  final Color accentColor;
  final double wavePhase;
  final EdgeInsetsGeometry padding;

  const WavyBorderCard({
    super.key,
    required this.child,
    required this.onTap,
    this.borderColor = AppColors.primaryBlue,
    this.accentColor = AppColors.skyBlue,
    this.wavePhase = 0.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
  });

  @override
  State<WavyBorderCard> createState() => _WavyBorderCardState();
}

class _WavyBorderCardState extends State<WavyBorderCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.978 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: CustomPaint(
        painter: _WavyCardPainter(
          inset: 6.0,
          cornerRadius: 24.0,
          waveAmplitude: 3.3,
          waveLength: 42.0,
          phase: widget.wavePhase,
          borderColor: widget.borderColor,
          accentColor: widget.accentColor,
          isPressed: _pressed,
        ),
        child: ClipPath(
          clipper: WavyCardClipper(
            inset: 6.0,
            cornerRadius: 24.0,
            waveAmplitude: 3.3,
            waveLength: 42.0,
            phase: widget.wavePhase,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) {
                if (_pressed != value) {
                  setState(() => _pressed = value);
                }
              },
              splashColor: AppColors.primaryBlue.withValues(alpha: 0.08),
              highlightColor: AppColors.surfaceTint.withValues(alpha: 0.45),
              child: Padding(
                padding: const EdgeInsets.all(6).add(widget.padding),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top flowing white-and-blue wave header banner for the teacher home hub.
class WavyHeaderBanner extends StatelessWidget {
  final Widget child;

  const WavyHeaderBanner({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _HeaderWavePainter(),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          child: child,
        ),
      ),
    );
  }
}

class _HeaderWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final backWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h - 14)
      ..cubicTo(w * 0.72, h + 8, w * 0.34, h - 34, 0, h - 8)
      ..close();

    canvas.drawPath(
      backWave,
      Paint()..color = AppColors.softSky.withValues(alpha: 0.65),
    );

    final mainWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h - 22)
      ..cubicTo(w * 0.68, h - 2, w * 0.35, h - 42, 0, h - 16)
      ..close();

    final gradientPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.royalBlue,
          AppColors.primaryBlue,
          AppColors.brightAzure,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(mainWave, gradientPaint);

    // Subtle translucent white wave ornament in the top-right.
    final ornament = Path()
      ..moveTo(w * 0.45, 0)
      ..cubicTo(w * 0.62, h * 0.35, w * 0.82, h * 0.12, w, h * 0.48)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(
      ornament,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sleek wavy top border for the bottom navigation bar.
class WavyBottomBarShell extends StatelessWidget {
  final Widget child;

  const WavyBottomBarShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BottomWavePainter(),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: child,
        ),
      ),
    );
  }
}

class _BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path()..moveTo(0, 10);
    const waveCount = 7;
    final segW = w / waveCount;
    for (var i = 0; i < waveCount; i++) {
      final startX = i * segW;
      final midX = startX + segW / 2;
      final endX = startX + segW;
      final peakY = i.isEven ? 3.0 : 14.0;
      path.quadraticBezierTo(midX, peakY, endX, 9.0);
    }
    path
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.primaryBlue.withValues(alpha: 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(path, Paint()..color = Colors.white);

    final topBorder = Path()..moveTo(0, 10);
    for (var i = 0; i < waveCount; i++) {
      final startX = i * segW;
      final midX = startX + segW / 2;
      final endX = startX + segW;
      final peakY = i.isEven ? 3.0 : 14.0;
      topBorder.quadraticBezierTo(midX, peakY, endX, 9.0);
    }
    canvas.drawPath(
      topBorder,
      Paint()
        ..color = AppColors.lightBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
