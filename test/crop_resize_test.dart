import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/editor/resize_dialog.dart';
import 'package:snapdock/l10n/app_localizations.dart';

// RGBA
const _red = 0xFF0000FF, _green = 0x00FF00FF, _blue = 0x0000FFFF, _black = 0x000000FF;

/// 100×60 이미지: 왼쪽 위 빨강, 오른쪽 위 초록, 왼쪽 아래 파랑, 오른쪽 아래 검정.
Future<ui.Image> _quadrants() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  void fill(double x, double y, int color) => canvas.drawRect(
        ui.Rect.fromLTWH(x, y, 50, 30),
        ui.Paint()
          ..color = ui.Color(color)
          ..isAntiAlias = false,
      );
  fill(0, 0, 0xFFFF0000);
  fill(50, 0, 0xFF00FF00);
  fill(0, 30, 0xFF0000FF);
  fill(50, 30, 0xFF000000);
  return recorder.endRecording().toImage(100, 60);
}

Future<({int width, int height, int Function(int, int) at})> _render(EditDocument document) async {
  final png = await renderPng(await _quadrants(), document);
  final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (width: image.width, height: image.height, at: (int x, int y) => data.getUint32((y * image.width + x) * 4));
}

const _source = ui.Size(100, 60);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('export', () {
    test('cropping keeps exactly the chosen pixels', () async {
      final out = await _render(const EditDocument(crop: ui.Rect.fromLTWH(40, 20, 30, 20)));
      expect([out.width, out.height], [30, 20]);
      expect(out.at(0, 0), _red);
      expect(out.at(9, 9), _red);
      expect(out.at(10, 9), _green);
      expect(out.at(9, 10), _blue);
      expect(out.at(29, 19), _black);
    });

    test('resizing scales the picture to the requested size, edges stay opaque', () async {
      final half = await _render(const EditDocument(scaleX: 0.5, scaleY: 0.5));
      expect([half.width, half.height], [50, 30]);
      expect([half.at(0, 0), half.at(49, 0), half.at(0, 29), half.at(49, 29)], [_red, _green, _blue, _black]);

      final double = await _render(const EditDocument(scaleX: 2, scaleY: 3));
      expect([double.width, double.height], [200, 180]);
      expect([double.at(0, 0), double.at(199, 0), double.at(0, 179), double.at(199, 179)], [_red, _green, _blue, _black]);
    });

    test('crop, size and rotation combine', () async {
      final document = EditDocument(
        crop: const ui.Rect.fromLTWH(50, 0, 40, 60), // 초록 위, 검정 아래
        scaleX: 0.5,
        scaleY: 0.5,
        transform: ImageTransform.identity.rotatedRight(),
      );
      final out = await _render(document);
      expect([out.width, out.height], [30, 20]);
      expect(out.at(2, 10), _black, reason: 'bottom turns to the left');
      expect(out.at(27, 10), _green);
    });

    test('shapes shrink with the picture and are cut at the crop edge', () async {
      final document = EditDocument(
        crop: const ui.Rect.fromLTWH(0, 0, 50, 60),
        scaleX: 2,
        scaleY: 2,
        shapes: [
          Annotation(
            kind: ShapeKind.rect,
            points: const [ui.Offset(10, 10), ui.Offset(90, 20)],
            style: const ShapeStyle(color: ui.Color(0xFF000000), fill: FillStyle.solid, width: StrokeSize.thin),
          ),
        ],
      );
      final out = await _render(document);
      expect([out.width, out.height], [100, 120]);
      expect(out.at(99, 30), _black);
      expect(out.at(30, 30), _black);
      expect(out.at(30, 10), _red);
    });
  });

  group('geometry', () {
    test('screen points map back to the source with crop, size and every orientation', () {
      var transform = ImageTransform.identity;
      for (var i = 0; i < 8; i++) {
        transform = i == 4 ? transform.flippedHorizontally() : transform.rotatedRight();
        final d = EditDocument(transform: transform, crop: const ui.Rect.fromLTWH(10, 6, 63, 41), scaleX: 1.7, scaleY: 0.4);
        const p = ui.Offset(23, 17);
        final back = d.toSource(d.toOutput(p, _source), _source);
        expect(back.dx, closeTo(p.dx, 1e-9), reason: '$transform');
        expect(back.dy, closeTo(p.dy, 1e-9), reason: '$transform');
        // 남는 영역의 모서리는 결과의 모서리가 된다.
        final out = d.outputSize(_source);
        for (final corner in [d.crop!.topLeft, d.crop!.bottomRight]) {
          final q = d.toOutput(corner, _source);
          expect(q.dx, anyOf(closeTo(0, 1e-9), closeTo(out.width, 1e-9)));
          expect(q.dy, anyOf(closeTo(0, 1e-9), closeTo(out.height, 1e-9)));
        }
      }
    });

    test('a document with crop and size survives JSON', () {
      const document = EditDocument(crop: ui.Rect.fromLTWH(1, 2, 3, 4), scaleX: 1 / 3, scaleY: 2);
      expect(EditDocument.fromJson(document.toJson()), document);
      expect(document.isEmpty, isFalse);
      expect(const EditDocument(scaleX: 2).isEmpty, isFalse);
    });
  });

  group('controller', () {
    Future<EditorController> editor() async => EditorController(itemId: 1, source: await _quadrants());

    void drag(EditorController e, ui.Offset from, ui.Offset to, {bool shift = false}) {
      e.pointerDown(from, tolerance: 2, handleRadius: 3);
      e.pointerMove(to, slop: 1, constrain: shift);
      e.pointerUp();
    }

    test('choose, adjust and apply a crop; one undo takes it back', () async {
      final e = await editor()..startCrop();
      expect(e.cropDraft, const ui.Rect.fromLTWH(0, 0, 100, 60));
      drag(e, const ui.Offset(10.4, 10.2), const ui.Offset(50.6, 40));
      expect(e.cropDraft, const ui.Rect.fromLTRB(10, 10, 51, 40), reason: 'whole pixels');
      expect(e.outputSize, const ui.Size(41, 30));
      drag(e, const ui.Offset(30, 25), const ui.Offset(900, 25));
      expect(e.cropDraft, const ui.Rect.fromLTRB(59, 10, 100, 40), reason: 'moving stops at the edge');
      drag(e, const ui.Offset(59, 10), const ui.Offset(70, 0));
      expect(e.cropDraft, const ui.Rect.fromLTRB(70, 0, 100, 40));
      expect(e.document.crop, isNull, reason: 'not applied yet');
      expect(e.dirty, isFalse);

      e.applyCrop();
      expect(e.cropping, isFalse);
      expect(e.document.crop, const ui.Rect.fromLTRB(70, 0, 100, 40));
      expect(e.outputSize, const ui.Size(30, 40));
      e.undo();
      expect(e.document.isEmpty, isTrue);
    });

    test('cropping again starts from the last area and can widen back to everything', () async {
      final e = await editor()..startCrop();
      drag(e, const ui.Offset(10, 10), const ui.Offset(50, 40));
      e
        ..applyCrop()
        ..startCrop();
      expect(e.cropDraft, const ui.Rect.fromLTRB(10, 10, 50, 40));
      expect(e.preview.crop, isNull, reason: 'the whole picture is shown while choosing');
      drag(e, const ui.Offset(10, 10), const ui.Offset(0, 0));
      drag(e, const ui.Offset(50, 40), const ui.Offset(100, 60));
      e.applyCrop();
      expect(e.document.crop, isNull);
    });

    test('Shift keeps the area square, Escape cancels the drag first, then the crop', () async {
      final e = await editor()..startCrop();
      drag(e, const ui.Offset(10, 10), const ui.Offset(40, 20), shift: true);
      expect(e.cropDraft!.size, const ui.Size(30, 30));
      e.pointerDown(const ui.Offset(20, 20), tolerance: 2, handleRadius: 3);
      e.pointerMove(const ui.Offset(30, 20), slop: 1);
      expect(e.escape(), isTrue);
      expect(e.cropDraft, const ui.Rect.fromLTWH(10, 10, 30, 30));
      expect(e.escape(), isTrue);
      expect(e.cropping, isFalse);
      expect(e.document.isEmpty, isTrue);
    });

    test('choosing a tool or undoing leaves the crop unapplied', () async {
      final e = await editor()..startCrop();
      drag(e, const ui.Offset(10, 10), const ui.Offset(40, 40));
      e.setTool(EditTool.rect);
      expect(e.cropping, isFalse);
      e.startCrop();
      e.undo();
      expect(e.cropping, isFalse);
      expect(e.document.isEmpty, isTrue);
    });

    test('shapes cut away by the crop cannot be picked, and drawing stays inside', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(60, 5), const ui.Offset(90, 25));
      e.startCrop();
      drag(e, const ui.Offset(100, 60), const ui.Offset(40, 40)); // 오른쪽 아래 앵커
      e
        ..applyCrop()
        ..setTool(EditTool.select);
      e.pointerDown(const ui.Offset(60, 15), tolerance: 2, handleRadius: 3);
      e.pointerUp();
      expect(e.selected, isNull);
      e.setTool(EditTool.line);
      drag(e, const ui.Offset(5, 5), const ui.Offset(90, 55));
      expect(e.document.shapes.last.points.last, const ui.Offset(40, 40));
      expect(e.document.shapes.length, 2, reason: 'hidden shapes are kept');
    });

    test('resizing uses the size seen on screen, also after rotating', () async {
      final e = await editor()..rotateRight();
      expect(e.outputSize, const ui.Size(60, 100));
      expect(e.unscaledSize, const ui.Size(60, 100));
      e.resize(30, 200);
      expect(e.outputSize, const ui.Size(30, 200));
      expect([e.document.scaleX, e.document.scaleY], [2.0, 0.5]);
      expect(e.unscaledSize, const ui.Size(60, 100));
      e.rotateLeft();
      expect(e.outputSize, const ui.Size(200, 30));
      e.resize(100, 60);
      expect(e.document.isResized, isFalse);
      e.resize(0, 999999);
      expect(e.outputSize, const ui.Size(1, EditDocument.maxSide + 0.0));
    });

    test('a crop after a resize keeps the pixel density', () async {
      final e = await editor()..resize(200, 120);
      e.startCrop();
      drag(e, const ui.Offset(0, 0), const ui.Offset(50, 30));
      expect(e.outputSize, const ui.Size(100, 60));
      e.applyCrop();
      expect(e.outputSize, const ui.Size(100, 60));
      expect(e.sourcePerOutput, 0.5);
    });
  });

  testWidgets('the resize dialog keeps proportions, offers percentages and rejects bad input', (tester) async {
    ({int width, int height})? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showResizeDialog(context, current: const Size(400, 200), base: const Size(800, 400)),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.widgetWithText(TextField, label);
    String value(String label) => tester.widget<TextField>(field(label)).controller!.text;

    await tester.enterText(field('너비'), '300');
    await tester.pump();
    expect(value('높이'), '150');

    await tester.tap(find.text('25%'));
    await tester.pump();
    expect([value('너비'), value('높이')], ['200', '100']);

    await tester.tap(find.text('비율 유지'));
    await tester.enterText(field('높이'), '');
    await tester.tap(find.text('확인'));
    await tester.pump();
    expect(find.text('1에서 10000 사이의 숫자를 넣으세요'), findsOneWidget);

    await tester.enterText(field('높이'), '77');
    await tester.pump();
    expect(value('너비'), '200', reason: 'unlocked');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(result, (width: 200, height: 77));
    expect(tester.takeException(), isNull);
  });
}
