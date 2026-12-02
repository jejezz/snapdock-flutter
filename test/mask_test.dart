import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_canvas.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/l10n/app_localizations.dart';

/// 왼쪽 절반(x<100)은 흰색, 오른쪽 절반은 검정인 200×100 이미지.
Future<ui.Image> _halves() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 200, 100), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  canvas.drawRect(const ui.Rect.fromLTWH(100, 0, 100, 100), ui.Paint()..color = const ui.Color(0xFF000000));
  return recorder.endRecording().toImage(200, 100);
}

/// 1픽셀 바둑판(검정·흰색이 번갈아): 뭉개면 회색 하나가 된다.
Future<ui.Image> _checker() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 100, 100), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  final black = ui.Paint()
    ..color = const ui.Color(0xFF000000)
    ..isAntiAlias = false;
  for (var y = 0; y < 100; y++) {
    for (var x = 0; x < 100; x++) {
      if ((x + y).isEven) canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), black);
    }
  }
  return recorder.endRecording().toImage(100, 100);
}

/// 픽셀의 빨강 값(0..255). 흑백만 다루므로 이것으로 충분하다.
Future<int Function(int, int)> _gray(ui.Image source, EditDocument document) async {
  final png = await renderPng(source, document);
  final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (x, y) => data.getUint8((y * image.width + x) * 4);
}

Annotation _mask(ShapeKind kind, ui.Rect area, [StrokeSize strength = StrokeSize.medium]) =>
    Annotation(kind: kind, points: [area.topLeft, area.bottomRight], style: ShapeStyle(width: strength));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mosaic', () {
    test('turns the area into flat squares and leaves the rest alone', () async {
      final area = _mask(ShapeKind.mosaic, const ui.Rect.fromLTWH(20, 20, 60, 60), StrokeSize.thin); // 칸 10px
      final at = await _gray(await _checker(), EditDocument(shapes: [area]));
      // 안: 한 칸 안은 모두 같은 회색이다. 1픽셀 바둑판의 평균은 중간 회색.
      final value = at(24, 24);
      expect(value, inInclusiveRange(100, 155), reason: 'black and white average to a grey');
      for (var y = 20; y < 30; y++) {
        for (var x = 20; x < 30; x++) {
          expect(at(x, y), value, reason: 'inside one square ($x, $y)');
        }
      }
      // 밖: 바둑판 그대로 (x+y가 짝수인 칸이 검정).
      expect(at(10, 10), 0);
      expect(at(11, 10), 255);
    });

    test('squares follow the area, not the picture, and are as big as the strength says', () async {
      final image = await _halves();
      // 영역 왼쪽이 25라서 칸의 경계는 25, 35, 45, 55 … 이므로 x=100의 경계는 칸 하나(95~105)의 한가운데를 지난다.
      final at = await _gray(image, EditDocument(shapes: [_mask(ShapeKind.mosaic, const ui.Rect.fromLTWH(25, 10, 150, 60), StrokeSize.thin)]));
      expect(at(96, 40), inInclusiveRange(100, 155), reason: 'the square across the edge is grey');
      expect(at(103, 40), at(96, 40), reason: 'one square');
      expect(at(94, 40), 255, reason: 'the next square over is still white');
      expect(at(106, 40), 0, reason: 'and still black');
      expect(at(20, 40), 255, reason: 'outside the area nothing changed');
      expect(at(180, 40), 0);
      expect(at(60, 75), 255, reason: 'below the area');

      final coarse = await _gray(image, EditDocument(shapes: [_mask(ShapeKind.mosaic, const ui.Rect.fromLTWH(25, 10, 150, 60), StrokeSize.thick)])); // 32px
      expect(coarse(95, 40), coarse(110, 40), reason: 'a 32 px square spans both');
    });

    test('works the same on a turned and resized picture', () async {
      final turned = EditDocument(
        transform: ImageTransform.identity.rotatedRight(),
        shapes: [_mask(ShapeKind.mosaic, const ui.Rect.fromLTWH(25, 10, 150, 60), StrokeSize.thin)],
      );
      final at = await _gray(await _halves(), turned);
      // 돌린 그림은 100×200. 원본의 (96,40)은 화면의 (100-40, 96)=(60, 96)이다.
      expect(at(60, 96), inInclusiveRange(100, 155));
      expect(at(60, 103), at(60, 96));
      expect(at(60, 60), 255);
    });
  });

  group('blur', () {
    test('softens an edge inside the area and not outside it', () async {
      final image = await _halves();
      final at = await _gray(image, EditDocument(shapes: [_mask(ShapeKind.blur, const ui.Rect.fromLTWH(60, 10, 80, 80), StrokeSize.medium)]));
      expect(at(99, 50), inInclusiveRange(80, 200), reason: 'the white side is already darker at the edge');
      expect(at(100, 50), inInclusiveRange(40, 180), reason: 'the black side is already lighter');
      expect(at(99, 50), greaterThan(at(100, 50)));
      expect(at(70, 50), greaterThanOrEqualTo(at(90, 50)), reason: 'a smooth ramp, from white towards the edge');
      expect(at(50, 50), 255, reason: 'outside the area it is untouched');
      expect(at(150, 50), 0);
      // 영역 위·아래는 흐려지지 않아 경계가 칼같이 남는다.
      expect(at(99, 95), 255);
      expect(at(100, 95), 0);
      expect(at(99, 5), 255);
      expect(at(100, 5), 0);
    });

    test('a stronger blur reaches further', () async {
      final image = await _halves();
      final light = await _gray(image, EditDocument(shapes: [_mask(ShapeKind.blur, const ui.Rect.fromLTWH(20, 10, 160, 80), StrokeSize.thin)]));
      final strong = await _gray(image, EditDocument(shapes: [_mask(ShapeKind.blur, const ui.Rect.fromLTWH(20, 10, 160, 80), StrokeSize.thick)]));
      // 가장자리에서 15픽셀 떨어진 흰 쪽: 약하면 아직 거의 흰색이고 강하면 이미 회색이다.
      expect(light(85, 50), greaterThan(strong(85, 50)));
      expect(strong(85, 50), lessThan(250));
    });
  });

  group('as a shape', () {
    test('is picked anywhere in its area, has box anchors, and has no color', () {
      final area = _mask(ShapeKind.mosaic, const ui.Rect.fromLTWH(20, 20, 60, 60));
      expect(area.hits(const ui.Offset(50, 50), 0), isTrue);
      expect(area.hits(const ui.Offset(90, 50), 0), isFalse);
      expect(area.handles.length, 8);
      expect(ShapeKind.mosaic.hasColor, isFalse);
      expect(ShapeKind.blur.hasColor, isFalse);
      expect(ShapeKind.pen.hasColor, isTrue);
      final resized = area.resized(7, const ui.Offset(120, 100));
      expect(resized.bounds, const ui.Rect.fromLTRB(20, 20, 120, 100));
    });

    test('survives JSON with its strength', () {
      final document = EditDocument(shapes: [_mask(ShapeKind.blur, const ui.Rect.fromLTWH(1, 2, 30, 40), StrokeSize.thick)]);
      final back = EditDocument.fromJson(document.toJson());
      expect(back, document);
      expect(back.shapes.single.kind, ShapeKind.blur);
      expect(back.shapes.single.style.width, StrokeSize.thick);
    });
  });

  group('editing', () {
    Future<EditorController> editor() async => EditorController(itemId: 1, source: await _halves());

    test('dragging with the tool draws the area, and its strength is its own', () async {
      final e = await editor()..setTool(EditTool.mosaic);
      e.pointerDown(const ui.Offset(20, 20), tolerance: 3, handleRadius: 4);
      e.pointerMove(const ui.Offset(80, 70), slop: 1);
      e.pointerUp();
      expect(e.document.shapes.single.kind, ShapeKind.mosaic);
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(20, 20, 80, 70));
      expect(e.selectedIndex, 0);

      e.setStrokeSize(StrokeSize.thick);
      expect(e.document.shapes.single.style.width, StrokeSize.thick);
      expect(e.style.width, StrokeSize.medium, reason: 'the pen width is not touched');
      e.setTool(EditTool.blur);
      expect(e.activeStyle.width, StrokeSize.thick, reason: 'mosaic and blur share a strength');
      e.setTool(EditTool.pen);
      expect(e.activeStyle.width, StrokeSize.medium);
    });

    test('Shift keeps the area square', () async {
      final e = await editor()..setTool(EditTool.blur);
      e.pointerDown(const ui.Offset(20, 20), tolerance: 3, handleRadius: 4);
      e.pointerMove(const ui.Offset(80, 40), slop: 1, constrain: true);
      e.pointerUp();
      expect(e.document.shapes.single.bounds.size, const ui.Size(60, 60));
    });
  });

  testWidgets('M and B pick the tools, and the style bar offers strength instead of colors', (tester) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ui.Image image;
    await tester.runAsync(() async => image = await _halves());
    final editor = EditorController(itemId: 1, source: image);
    addTearDown(editor.dispose);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: EditorView(editor: editor, onDone: () async {}, onCancel: () async {}, onCopy: () async {}, onSave: () async => true),
    ));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pump();
    expect(editor.tool, EditTool.mosaic);
    expect(find.text('강도'), findsOneWidget);
    expect(find.text('약하게'), findsOneWidget);
    expect(find.text('강하게'), findsOneWidget);
    expect(find.byTooltip('빨강'), findsNothing, reason: 'no colors');
    expect(find.text('채우기'), findsNothing);
    expect(find.byTooltip('모자이크 (M)'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(editor.tool, EditTool.blur);
    expect(find.byTooltip('흐리게 (B)'), findsOneWidget);

    final center = tester.getCenter(find.byType(EditorCanvas));
    await tester.dragFrom(center - const Offset(30, 20), const Offset(60, 40), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(editor.document.shapes.single.kind, ShapeKind.blur);
    expect(tester.takeException(), isNull);
  });
}
