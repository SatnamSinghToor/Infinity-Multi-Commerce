import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('icon probe', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader('Poppins')
            ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf')))
          .load();
      final f = rootBundle.load(
        'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
      );
      await (FontLoader('packages/iconsax_flutter/FlutterIconsax')
            ..addFont(f))
          .load();
      await (FontLoader('FlutterIconsax')
            ..addFont(
              rootBundle.load(
                'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
              ),
            ))
          .load();
    });
    tester.view.physicalSize = const Size(560, 110);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const icons = <String, IconData>{
      'star': Iconsax.star,
      'star_1': Iconsax.star_1,
      'star_1_copy': Iconsax.star_1_copy,
      'star_copy': Iconsax.star_copy,
      'heart': Iconsax.heart,
      'heart_copy': Iconsax.heart_copy,
    };
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final e in icons.entries)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(e.value, size: 32, color: const Color(0xFFFFC93D)),
                          Text(e.key, style: const TextStyle(fontSize: 9, fontFamily: 'Poppins')),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = File(
        '${Directory.systemTemp.path}/icon_probe.png',
      );
      await out.writeAsBytes(data!.buffer.asUint8List());
    });
  });
}
