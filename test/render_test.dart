import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalendar_kehamilan/pregnancy_wheel.dart';

void main() {
  testWidgets('capture wheel image', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: SizedBox(
              width: 700,
              height: 700,
              child: RepaintBoundary(
                key: key,
                child: PregnancyWheel(
                  lastPeriod: DateTime(2025, 6, 30),
                  now: DateTime(2026, 3, 25),
                  onDateChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/wheel_preview.png').writeAsBytesSync(
      bytes!.buffer.asUint8List(),
    );
  });
}
