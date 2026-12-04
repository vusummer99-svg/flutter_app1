import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('render test', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Container(
              width: 300,
              height: 300,
              color: Colors.blue,
              child: const Center(
                child: Text('Hello HealthCare', style: TextStyle(color: Colors.white, fontSize: 20)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    
    RenderRepaintBoundary boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    var byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    File('test_output.png').writeAsBytesSync(byteData!.buffer.asUint8List());
    print('Generated test_output.png size: ');
  });
}
