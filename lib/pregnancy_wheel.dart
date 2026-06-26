import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'pregnancy_data.dart';

/// An interactive "roda kehamilan" (pregnancy wheel).
///
/// The month calendar stays fixed. The inner disc — gestational weeks, the
/// fetal weight/length and maternal weight gain table, and the needles — spins
/// under the finger with momentum. Rotating the disc points the `menstruasi
/// terakhir` needle at a date on the fixed calendar, which drives the result
/// in realtime.
class PregnancyWheel extends StatefulWidget {
  const PregnancyWheel({
    super.key,
    required this.lastPeriod,
    required this.now,
    required this.onDateChanged,
  });

  final DateTime lastPeriod;
  final DateTime now;
  final ValueChanged<DateTime> onDateChanged;

  @override
  State<PregnancyWheel> createState() => _PregnancyWheelState();
}

class _PregnancyWheelState extends State<PregnancyWheel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final ValueNotifier<double> _rotation = ValueNotifier<double>(0);

  Offset _center = Offset.zero;
  double _lastTouchAngle = 0;
  double _angularVelocity = 0;
  int _lastMoveMicros = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this)
      ..addListener(() => _applyRotation(_controller.value));
    _rotation.value = rotationForDate(widget.lastPeriod);
  }

  @override
  void didUpdateWidget(covariant PregnancyWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_controller.isAnimating &&
        oldWidget.lastPeriod != widget.lastPeriod &&
        _dateUnderNeedleResolved() != widget.lastPeriod) {
      _rotation.value = rotationForDate(widget.lastPeriod);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _rotation.dispose();
    super.dispose();
  }

  DateTime _dateUnderNeedleResolved() {
    final md = dateUnderNeedle(_rotation.value);
    return resolveRecentDate(md.month, md.day, widget.now);
  }

  void _applyRotation(double value) {
    _rotation.value = value;
    final md = dateUnderNeedle(value);
    widget.onDateChanged(resolveRecentDate(md.month, md.day, widget.now));
  }

  double _angleTo(Offset p) => math.atan2(p.dy - _center.dy, p.dx - _center.dx);

  void _onPanStart(DragStartDetails d) {
    _controller.stop();
    _lastTouchAngle = _angleTo(d.localPosition);
    _angularVelocity = 0;
    _lastMoveMicros = DateTime.now().microsecondsSinceEpoch;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final angle = _angleTo(d.localPosition);
    double delta = angle - _lastTouchAngle;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;
    _lastTouchAngle = angle;

    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final dt = (nowMicros - _lastMoveMicros) / 1e6;
    if (dt > 0) _angularVelocity = delta / dt;
    _lastMoveMicros = nowMicros;

    _applyRotation(_rotation.value + delta);
  }

  void _onPanEnd(DragEndDetails d) {
    final v = _angularVelocity.clamp(-12.0, 12.0);
    if (v.abs() < 0.25) return;
    _controller.animateWith(FrictionSimulation(0.18, _rotation.value, v));
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _center = Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
          return GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _MonthRingPainter()),
                RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _rotation,
                    builder: (context, rot, _) {
                      return CustomPaint(painter: _DiscPainter(rotation: rot));
                    },
                  ),
                ),
                CustomPaint(painter: _HubPainter()),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Palette + geometry helpers
// ---------------------------------------------------------------------------

const _kBlueMonth = Color(0xFF1565C0);
const _kOrangeTick = Color(0xFFF57C00);
const _kInk = Color(0xFF0E2440);
const _kFullTerm = Color(0xFFD32F2F);
const _kGrid = Color(0xFF4A6075);

const List<int> _kMonthDays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

// First and last gestational week shown in the data table.
const int _kFirstWeek = 8;
const int _kLastWeek = 44;
const int _kFullTermStart = 40; // weeks 40..44 form the "cukup bulan" band.

Offset _polar(Offset center, double clockwiseFromTop, double radius) {
  return Offset(
    center.dx + radius * math.sin(clockwiseFromTop),
    center.dy - radius * math.cos(clockwiseFromTop),
  );
}

double _arcAngle(double clockwiseFromTop) => clockwiseFromTop - math.pi / 2;

/// Rotation (radians) that makes text run *radially* — i.e. "vertical" inside a
/// ring cell, pointing toward the hub — while staying upright. The result is
/// clamped to [-pi/2, pi/2] so digits never appear upside down no matter where
/// the cell sits on the wheel. Radial text fits the narrow angular width of a
/// week column far better than tangential text, which overflowed into the
/// neighbouring week's numbers.
double _radialUpright(double clockwiseFromTop) {
  double rot = (clockwiseFromTop - math.pi / 2) % (2 * math.pi);
  if (rot > math.pi) rot -= 2 * math.pi;
  if (rot > math.pi / 2) rot -= math.pi;
  if (rot < -math.pi / 2) rot += math.pi;
  return rot;
}

/// Clockwise-from-top angle at the *start* edge of gestational [week].
double _weekAngle(num week) =>
    kNeedleAngle + (week * 7 / kCalendarDays) * 2 * math.pi;

void _drawRotatedText(
  Canvas canvas,
  String text,
  Offset at,
  TextStyle style, {
  double rotation = 0,
  double maxWidth = double.infinity,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout(maxWidth: maxWidth);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(rotation);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}

String _gramLabel(int g) {
  if (g < 1000) return '$g';
  final thousands = g ~/ 1000;
  final rest = (g % 1000).toString().padLeft(3, '0');
  return '$thousands.$rest';
}

/// Format desimal 1 angka di belakang koma, gaya Indonesia (pakai koma).
String _decimal1(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Builds a filled/strokable annular sector (one table cell).
Path _cellPath(
  Offset center,
  double rInner,
  double rOuter,
  double startTop,
  double endTop,
) {
  final outer = Rect.fromCircle(center: center, radius: rOuter);
  final inner = Rect.fromCircle(center: center, radius: rInner);
  final sweep = endTop - startTop;
  return Path()
    ..moveTo(_polar(center, startTop, rInner).dx, _polar(center, startTop, rInner).dy)
    ..lineTo(_polar(center, startTop, rOuter).dx, _polar(center, startTop, rOuter).dy)
    ..arcTo(outer, _arcAngle(startTop), sweep, false)
    ..lineTo(_polar(center, endTop, rInner).dx, _polar(center, endTop, rInner).dy)
    ..arcTo(inner, _arcAngle(endTop), -sweep, false)
    ..close();
}

// ---------------------------------------------------------------------------
// Fixed layer: disc background + month calendar
// ---------------------------------------------------------------------------

class _MonthRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;

    final disc = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFFEFF4FB)],
        stops: [0.55, 1],
      ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawCircle(center, r, disc);

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.012
      ..color = _kBlueMonth;
    // Outer border ring removed per design; only the blue separator between the
    // month band and the data disc remains.
    canvas.drawCircle(center, r * 0.80, rim);

    final tickPaint = Paint()
      ..color = _kOrangeTick
      ..strokeCap = StrokeCap.round;
    int dayOffset = 0;
    for (int m = 0; m < 12; m++) {
      final daysThisMonth = _kMonthDays[m];
      for (int day = 1; day <= daysThisMonth; day++) {
        final doy = dayOffset + (day - 1);
        final top = (doy / kCalendarDays) * 2 * math.pi;
        final isMajor = day % 5 == 0 || day == 1;
        tickPaint.strokeWidth = isMajor ? r * 0.006 : r * 0.003;
        canvas.drawLine(
          _polar(center, top, r * 0.80),
          _polar(center, top, isMajor ? r * 0.835 : r * 0.82),
          tickPaint,
        );
        if (day % 5 == 0) {
          _drawRotatedText(
            canvas,
            '$day',
            _polar(center, top, r * 0.865),
            TextStyle(
              color: _kInk,
              fontSize: r * 0.034,
              fontWeight: FontWeight.w700,
            ),
            rotation: top,
          );
        }
      }
      final midDoy = dayOffset + daysThisMonth / 2;
      final midTop = (midDoy / kCalendarDays) * 2 * math.pi;
      _drawRotatedText(
        canvas,
        kMonthLong[m],
        _polar(center, midTop, r * 0.95),
        TextStyle(
          color: _kBlueMonth,
          fontSize: r * 0.044,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
        rotation: midTop,
      );
      dayOffset += daysThisMonth;
    }
  }

  @override
  bool shouldRepaint(covariant _MonthRingPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Rotating layer: the data table disc (cached as a Picture)
// ---------------------------------------------------------------------------

class _DiscPainter extends CustomPainter {
  _DiscPainter({required this.rotation});

  final double rotation;

  static ui.Picture? _picture;
  static Size? _pictureSize;

  // Radii (fraction of wheel radius) for the three concentric data rings.
  static const double _rWeekTickOuter = 0.78;
  static const double _rGrOuter = 0.745; // gram ring
  static const double _rGrInner = 0.575;
  static const double _rCmInner = 0.45; // cm ring (between gr & kg)
  static const double _rKgInner = 0.325; // kg ring (innermost)

  @override
  void paint(Canvas canvas, Size size) {
    if (_picture == null || _pictureSize != size) {
      _picture?.dispose();
      _picture = _record(size);
      _pictureSize = size;
    }
    final center = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawPicture(_picture!);
    canvas.restore();
  }

  ui.Picture _record(Size size) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;

    _paintTable(canvas, center, r);
    _paintFullTermBanner(canvas, center, r);
    _paintWeekNumbers(canvas, center, r);
    _paintLegend(canvas, center, r);
    _paintNeedles(canvas, center, r);
    return recorder.endRecording();
  }

  // The three data rings, outer -> inner: gram, kg, cm (urutan sesuai cetakan).
  List<({double inner, double outer, int kind})> _rings(double r) => [
        (inner: _rGrInner * r, outer: _rGrOuter * r, kind: 0), // gram (luar)
        (inner: _rCmInner * r, outer: _rGrInner * r, kind: 1), // kg (tengah)
        (inner: _rKgInner * r, outer: _rCmInner * r, kind: 2), // cm (dalam)
      ];

  void _paintTable(Canvas canvas, Offset center, double r) {
    final gridStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.0045
      ..color = _kGrid;

    for (final ring in _rings(r)) {
      for (int w = _kFirstWeek; w <= _kLastWeek; w++) {
        final startTop = _weekAngle(w);
        final endTop = _weekAngle(w + 1);
        final cell = _cellPath(center, ring.inner, ring.outer, startTop, endTop);

        final isFullTerm = w >= _kFullTermStart;
        final fill = Paint()..color = _cellColor(w, ring.kind);
        canvas.drawPath(cell, fill);
        canvas.drawPath(cell, gridStroke);

        // Sel kg (ring tengah) di rentang cukup bulan ditutup banner merah.
        if (isFullTerm && ring.kind == 1) continue;

        final midTop = (startTop + endTop) / 2;
        final m = milestoneForWeek(w);
        // Ring order, outer -> inner: gram (berat janin), kg (BB ibu),
        // cm (panjang janin) — sesuai gambar acuan roda kehamilan.
        final label = switch (ring.kind) {
          0 => _gramLabel(m.weightGram),
          1 => _decimal1(m.motherGainKg),
          _ => _decimal1(m.lengthCm),
        };
        final midRadius = (ring.inner + ring.outer) / 2;
        _drawRotatedText(
          canvas,
          label,
          _polar(center, midTop, midRadius),
          TextStyle(
            color: isFullTerm
                ? _kFullTerm
                : (w >= 27 ? const Color(0xFF8A1B2B) : const Color(0xFF0B2E52)),
            fontSize: r * 0.037,
            fontWeight: FontWeight.w700,
          ),
          rotation: _radialUpright(midTop),
        );
      }
    }

    // Ring separator arcs (heavier than the cell grid).
    final sep = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.008
      ..color = _kInk;
    for (final rad in [_rGrOuter, _rGrInner, _rCmInner, _rKgInner]) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: rad * r),
        _arcAngle(_weekAngle(_kFirstWeek)),
        _weekAngle(_kLastWeek + 1) - _weekAngle(_kFirstWeek),
        false,
        sep,
      );
    }
  }

  Color _cellColor(int week, int kind) {
    if (week >= _kFullTermStart) return const Color(0xFFFBE3E6); // pink
    if (week >= 27) {
      final t = (week - 27) / 12;
      return Color.lerp(const Color(0xFFFDECEF), const Color(0xFFFAD2DA), t)!;
    }
    final t = (week - _kFirstWeek) / 18;
    return Color.lerp(const Color(0xFFEAF3FD), const Color(0xFFC6E0F7), t)!;
  }

  void _paintFullTermBanner(Canvas canvas, Offset center, double r) {
    final startTop = _weekAngle(_kFullTermStart);
    final endTop = _weekAngle(_kLastWeek + 1);
    final banner = _cellPath(
      center,
      _rCmInner * r,
      _rGrInner * r,
      startTop,
      endTop,
    );
    canvas.drawPath(banner, Paint()..color = _kFullTerm);

    final midTop = (startTop + endTop) / 2;
    final midRadius = (_rCmInner + _rGrInner) / 2 * r;
    _drawRotatedText(
      canvas,
      'Cukup bulan',
      _polar(center, midTop, midRadius),
      TextStyle(
        color: Colors.white,
        fontSize: r * 0.034,
        fontWeight: FontWeight.w900,
      ),
      rotation: _radialUpright(midTop),
    );

    // Red arrow at the 40-week boundary pointing outward past the rim.
    final mark = _weekAngle(_kFullTermStart);
    final arrowPaint = Paint()
      ..color = _kFullTerm
      ..strokeWidth = r * 0.012
      ..strokeCap = StrokeCap.round;
    final from = _polar(center, mark, _rGrOuter * r);
    final to = _polar(center, mark, 0.86 * r);
    canvas.drawLine(from, to, arrowPaint);
    final ah1 = _polar(center, mark + 0.025, 0.835 * r);
    final ah2 = _polar(center, mark - 0.025, 0.835 * r);
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy)
        ..lineTo(ah1.dx, ah1.dy)
        ..lineTo(ah2.dx, ah2.dy)
        ..close(),
      arrowPaint..style = PaintingStyle.fill,
    );
  }

  void _paintWeekNumbers(Canvas canvas, Offset center, double r) {
    final tick = Paint()..strokeWidth = r * 0.004;
    for (int w = _kFirstWeek; w <= _kLastWeek; w++) {
      final top = _weekAngle(w);
      final isFullTerm = w == _kFullTermStart;
      canvas.drawLine(
        _polar(center, top, _rGrOuter * r),
        _polar(center, top, _rWeekTickOuter * r),
        tick..color = isFullTerm ? _kFullTerm : _kInk,
      );
      // Label centred over each cell.
      final mid = (_weekAngle(w) + _weekAngle(w + 1)) / 2;
      _drawRotatedText(
        canvas,
        '$w',
        _polar(center, mid, (_rWeekTickOuter + 0.005) * r),
        TextStyle(
          color: w >= _kFullTermStart ? _kFullTerm : _kInk,
          fontSize: w >= _kFullTermStart ? r * 0.04 : r * 0.034,
          fontWeight:
              w >= _kFullTermStart ? FontWeight.w900 : FontWeight.w700,
        ),
        rotation: mid,
      );
    }
  }

  void _paintLegend(Canvas canvas, Offset center, double r) {
    // Sits in the empty wedge between the needle and the first data week.
    final entries = [
      (radius: (_rGrInner + _rGrOuter) / 2, unit: 'gr', caption: 'berat\njanin'),
      (radius: (_rCmInner + _rGrInner) / 2, unit: 'kg', caption: 'BB ibu'),
      (radius: (_rKgInner + _rCmInner) / 2, unit: 'cm', caption: 'panjang\njanin'),
    ];
    final legendTop = _weekAngle(4.0); // a few "weeks" clockwise from needle
    for (final e in entries) {
      final at = _polar(center, legendTop, e.radius * r);
      // Unit chip.
      final chipRect = Rect.fromCenter(
        center: at,
        width: r * 0.11,
        height: r * 0.085,
      );
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(legendTop);
      canvas.translate(-at.dx, -at.dy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(chipRect, Radius.circular(r * 0.02)),
        Paint()..color = _kBlueMonth,
      );
      canvas.restore();
      _drawRotatedText(
        canvas,
        e.unit,
        at,
        TextStyle(
          color: Colors.white,
          fontSize: r * 0.04,
          fontWeight: FontWeight.w800,
        ),
        rotation: legendTop,
      );
    }
    // Heading near the centre.
    _drawRotatedText(
      canvas,
      'berat • BB ibu • panjang',
      _polar(center, _weekAngle(4.0), _rKgInner * r * 0.78),
      TextStyle(
        color: _kInk,
        fontSize: r * 0.028,
        fontWeight: FontWeight.w700,
      ),
      rotation: _weekAngle(4.0),
      maxWidth: r * 0.5,
    );
  }

  void _paintNeedles(Canvas canvas, Offset center, double r) {
    _needle(
      canvas,
      center,
      r,
      angleTop: kNeedleAngle,
      color: _kFullTerm,
      length: _rGrOuter * r,
      label: 'menstruasi terakhir',
      labelSide: -1,
    );
    _needle(
      canvas,
      center,
      r,
      angleTop: _weekAngle(2),
      color: _kBlueMonth,
      length: _rGrInner * r,
      label: 'awal kehamilan',
      labelSide: 1,
    );
  }

  void _needle(
    Canvas canvas,
    Offset center,
    double r, {
    required double angleTop,
    required Color color,
    required double length,
    required String label,
    double labelSide = -1,
  }) {
    final tip = _polar(center, angleTop, length);
    final paint = Paint()
      ..color = color
      ..strokeWidth = r * 0.013
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, paint);
    final headBase = _polar(center, angleTop, length - r * 0.05);
    final left = _polar(center, angleTop + 0.045, length - r * 0.07);
    final right = _polar(center, angleTop - 0.045, length - r * 0.07);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(left.dx, left.dy)
        ..lineTo(headBase.dx, headBase.dy)
        ..lineTo(right.dx, right.dy)
        ..close(),
      paint..style = PaintingStyle.fill,
    );
    // Label sejajar arah jarum, tapi digeser ke samping garis (perpendikular)
    // supaya tidak tertutup jarum — sesuai gambar acuan.
    final perp = Offset(math.cos(angleTop), math.sin(angleTop));
    final labelAt =
        _polar(center, angleTop, length * 0.52) + perp * (r * 0.05 * labelSide);
    _drawRotatedText(
      canvas,
      label,
      labelAt,
      TextStyle(
        color: color,
        fontSize: r * 0.032,
        fontWeight: FontWeight.w800,
      ),
      rotation: _radialUpright(angleTop),
    );
  }

  @override
  bool shouldRepaint(covariant _DiscPainter old) => old.rotation != rotation;
}

// ---------------------------------------------------------------------------
// Fixed centre hub (drawn above the needles)
// ---------------------------------------------------------------------------

class _HubPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(center, r * 0.085, Paint()..color = _kBlueMonth);
    canvas.drawCircle(
      center,
      r * 0.085,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.012
        ..color = Colors.white,
    );
    canvas.drawCircle(center, r * 0.032, Paint()..color = _kInk);
  }

  @override
  bool shouldRepaint(covariant _HubPainter oldDelegate) => false;
}
