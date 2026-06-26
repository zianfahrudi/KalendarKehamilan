import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kalendar_kehamilan/pregnancy_wheel.dart';

// Renders the wheel to a PNG so we can visually compare it against the
// reference image. Run with: flutter test test/render_wheel.dart
void main() {
  testWidgets('render pregnancy wheel to png', (tester) async {
    final now = DateTime(2026, 3, 25);
    final lastPeriod = now.subtract(const Duration(days: 268));

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFF4F7FC),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 800,
                height: 800,
                child: PregnancyWheel(
                  lastPeriod: lastPeriod,
                  now: now,
                  onDateChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 32));

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('test/wheel_render.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('WROTE ${file.path} ${file.lengthSync()} bytes');
    });
  });
}
