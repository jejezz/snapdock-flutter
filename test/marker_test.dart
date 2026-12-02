
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/settings/capture_settings.dart';

const _white = 0xFFFFFFFF, _black = 0x000000FF;

/// 위쪽 절반은 흰색, 아래쪽 절반은 검정인 200×100 이미지.
Future<ui.Image> _halves() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 200, 50), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  canvas.drawRect(const ui.Rect.fromLTWH(0, 50, 200, 50), ui.Paint()..color = const ui.Color(0xFF000000));
  return recorder.endRecording().toImage(200, 100);
}

Future<int Function(int, int)> _pixels(ui.Image source, EditDocument document) async {
  final png = await renderPng(source, document);
  final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (x, y) => data.getUint32((y * image.width + x) * 4);
}

Annotation _highlight(List<ui.Offset> points, [ShapeStyle style = ShapeStyle.highlighter]) =>
    Annotation(kind: ShapeKind.highlighter, points: points, style: style);

Annotation _number(ui.Offset at, int value, [ShapeStyle style = const ShapeStyle()]) =>
    Annotation(kind: ShapeKind.number, points: [at], style: style, value: value);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('highlighter', () {
    test('tints the background and leaves what is under it showing', () async {
      final at = await _pixels(
        await _halves(),
        EditDocument(shapes: [
          _highlight(const [ui.Offset(20, 25), ui.Offset(180, 25)], const ShapeStyle(color: ui.Color(0xFFFFFF00), width: StrokeSize.thin)),
          _highlight(const [ui.Offset(20, 75), ui.Offset(180, 75)], const ShapeStyle(color: ui.Color(0xFFFFFF00), width: StrokeSize.thin)),
        ]),
      );
      expect(at(100, 25), 0xFFFF00FF, reason: 'white turns yellow');
      expect(at(100, 75), _black, reason: 'black stays black: the text stays readable');
      expect(at(100, 10), _white, reason: 'only the band is tinted');
    });

    test('is four times as thick as the same step of any other line, with flat ends', () async {
      const style = ShapeStyle(color: ui.Color(0xFFFFFF00), width: StrokeSize.medium);
      final h = _highlight(const [ui.Offset(40, 25), ui.Offset(160, 25)], style);
      expect(h.strokeWidth, 16);
      final at = await _pixels(await _halves(), EditDocument(shapes: [h]));
      expect(at(100, 18), 0xFFFF00FF);
      expect(at(100, 32), 0xFFFF00FF);
      expect(at(100, 14), _white);
      expect(at(100, 36), _white);
      expect(at(38, 25), _white, reason: 'the ends are cut flat, not rounded out');
      expect(at(162, 25), _white);
    });

    test('is picked by its thick band', () {
      final h = _highlight(const [ui.Offset(40, 25), ui.Offset(160, 25)]);
      expect(h.hits(const ui.Offset(100, 31), 0), isTrue);
      expect(h.hits(const ui.Offset(100, 40), 0), isFalse);
      expect(h.handles, h.points, reason: 'two end anchors like a line');
    });
  });

  group('number sticker', () {
    test('draws a filled circle of the chosen size with a white rim', () async {
      const style = ShapeStyle(color: ui.Color(0xFF0000FF), width: StrokeSize.thick);
      final at = await _pixels(await _halves(), EditDocument(shapes: [_number(const ui.Offset(100, 50), 7, style)]));
      expect(at(100 - 25, 50), 0x0000FFFF, reason: 'inside the 60 px circle, clear of the digit');
      expect(at(100 + 25, 50), 0x0000FFFF);
      expect(at(100 - 31, 50), _white, reason: 'the white rim, on a row whose background is black');
      expect(at(100 - 40, 50), _black, reason: 'outside is untouched');
      expect(at(100 - 40, 10), _white);
    });

    test('the digit is drawn in a color that can be read on the circle', () async {
      final light = _number(const ui.Offset(0, 0), 1, const ShapeStyle(color: ui.Color(0xFFF2D335)));
      final dark = _number(const ui.Offset(0, 0), 1, const ShapeStyle(color: ui.Color(0xFF0000FF)));
      expect(light.style.color.computeLuminance(), greaterThan(0.55));
      expect(dark.style.color.computeLuminance(), lessThan(0.55));
    });

    test('hits its circle, has no anchors, and keeps its number through JSON', () {
      final sticker = _number(const ui.Offset(100, 50), 12);
      expect(sticker.diameter, 40);
      expect(sticker.bounds, ui.Rect.fromCircle(center: const ui.Offset(100, 50), radius: 20));
      expect(sticker.hits(const ui.Offset(100, 50), 0), isTrue);
      expect(sticker.hits(const ui.Offset(118, 50), 0), isTrue);
      expect(sticker.hits(const ui.Offset(130, 50), 0), isFalse);
      expect(sticker.handles, isEmpty);
      expect(sticker.resized(0, const ui.Offset(0, 0)), same(sticker));
      expect(sticker.moved(const ui.Offset(5, 5)).value, 12);

      final document = EditDocument(shapes: [sticker, _highlight(const [ui.Offset(1, 2), ui.Offset(3, 4)])]);
      expect(EditDocument.fromJson(document.toJson()), document);
      expect(EditDocument.fromJson(document.toJson()).shapes.first.value, 12);
    });
  });

  group('editing', () {
    Future<EditorController> editor({ValueChanged<ShapeStyle>? onStyle, ValueChanged<ShapeStyle>? onHighlighter}) async =>
        EditorController(itemId: 1, source: await _halves(), onStyleChanged: onStyle, onHighlighterStyleChanged: onHighlighter);

    void click(EditorController e, ui.Offset at) {
      e.pointerDown(at, tolerance: 3, handleRadius: 4);
      e.pointerUp();
    }

    test('a click places a sticker, and each one after takes the next number', () async {
      final e = await editor()..setTool(EditTool.number);
      expect(e.nextNumber, 1);
      click(e, const ui.Offset(30, 30));
      click(e, const ui.Offset(100, 30));
      click(e, const ui.Offset(170, 30));
      expect(e.document.shapes.map((s) => s.value), [1, 2, 3]);
      expect(e.nextNumber, 4);
      expect(e.selected!.value, 3, reason: 'the newest one is selected so it can be adjusted');
      e.undo();
      expect(e.nextNumber, 3);
    });

    test('deleting numbers continues after the biggest one that is left', () async {
      final e = await editor()..setTool(EditTool.number);
      click(e, const ui.Offset(30, 30));
      click(e, const ui.Offset(100, 30));
      click(e, const ui.Offset(170, 30));
      e.setTool(EditTool.select);
      e.pointerDown(const ui.Offset(100, 30), tolerance: 3, handleRadius: 4);
      e.pointerUp();
      e.deleteSelected();
      expect(e.document.shapes.map((s) => s.value), [1, 3]);
      e.setTool(EditTool.number);
      expect(e.nextNumber, 4);
      e.setTool(EditTool.select);
      for (final at in [const ui.Offset(30, 30), const ui.Offset(170, 30)]) {
        e.pointerDown(at, tolerance: 3, handleRadius: 4);
        e.pointerUp();
        e.deleteSelected();
      }
      e.setTool(EditTool.number);
      expect(e.nextNumber, 1);
    });

    test('holding the button lets you choose the spot, and the sticker shows while you do', () async {
      final e = await editor()..setTool(EditTool.number);
      e.pointerDown(const ui.Offset(30, 30), tolerance: 3, handleRadius: 4);
      expect(e.preview.shapes.single.value, 1, reason: 'shown from the first moment');
      expect(e.document.shapes, isEmpty);
      e.pointerMove(const ui.Offset(120, 60), slop: 1);
      expect(e.preview.shapes.single.points.single, const ui.Offset(120, 60));
      e.pointerUp();
      expect(e.document.shapes.single.points.single, const ui.Offset(120, 60));
      expect(e.document.shapes.length, 1);
    });

    test('pressing on a sticker with the number tool picks it up instead of adding another', () async {
      final e = await editor()..setTool(EditTool.number);
      click(e, const ui.Offset(100, 30));
      e.pointerDown(const ui.Offset(100, 30), tolerance: 3, handleRadius: 4);
      e.pointerMove(const ui.Offset(140, 60), slop: 1);
      e.pointerUp();
      expect(e.document.shapes.length, 1);
      expect(e.document.shapes.single.points.single, const ui.Offset(140, 60));
      // 스티커가 아닌 곳을 누르면 새로 놓는다.
      click(e, const ui.Offset(30, 80));
      expect(e.document.shapes.length, 2);
    });

    test('the highlighter keeps its own style, starting yellow, and the other tools are not touched', () async {
      final line = <ShapeStyle>[], marker = <ShapeStyle>[];
      final e = await editor(onStyle: line.add, onHighlighter: marker.add)..setTool(EditTool.highlighter);
      expect(e.activeStyle, ShapeStyle.highlighter);
      expect(e.activeStyle.color, const ui.Color(0xFFF2D335));
      e.setColor(const ui.Color(0xFF00FF00));
      e.setStrokeSize(StrokeSize.thick);
      expect(marker.last, const ShapeStyle(color: ui.Color(0xFF00FF00), width: StrokeSize.thick));
      expect(line, isEmpty);
      expect(e.style, const ShapeStyle());

      e.setTool(EditTool.rect);
      expect(e.activeStyle, const ShapeStyle());
      e.setColor(const ui.Color(0xFF123456));
      expect(line.single.color, const ui.Color(0xFF123456));
      expect(e.highlighterStyle.color, const ui.Color(0xFF00FF00));

      // 그리면 그 도구의 모양으로 그려진다.
      e.setTool(EditTool.highlighter);
      e.pointerDown(const ui.Offset(20, 20), tolerance: 3, handleRadius: 4);
      e.pointerMove(const ui.Offset(120, 20), slop: 1);
      e.pointerUp();
      expect(e.document.shapes.single.style, e.highlighterStyle);
    });

    test('restyling a selected highlighter changes the highlighter style only', () async {
      final line = <ShapeStyle>[], marker = <ShapeStyle>[];
      final e = await editor(onStyle: line.add, onHighlighter: marker.add)..setTool(EditTool.highlighter);
      e.pointerDown(const ui.Offset(20, 20), tolerance: 3, handleRadius: 4);
      e.pointerMove(const ui.Offset(120, 20), slop: 1);
      e.pointerUp();
      e.setTool(EditTool.select);
      e.pointerDown(const ui.Offset(70, 20), tolerance: 3, handleRadius: 4);
      e.pointerUp();
      e.setColor(const ui.Color(0xFFFF8800));
      expect(e.document.shapes.single.style.color, const ui.Color(0xFFFF8800));
      expect(marker.last.color, const ui.Color(0xFFFF8800));
      expect(line, isEmpty);
    });

    test('a number sticker uses the ordinary style, and size comes from the width step', () async {
      final e = await editor()..setTool(EditTool.number);
      e.setStrokeSize(StrokeSize.thick);
      click(e, const ui.Offset(60, 40));
      expect(e.document.shapes.single.diameter, 60);
      expect(e.document.shapes.single.style.color, ShapeStyle.defaultColor);
    });
  });

  test('the highlighter style is remembered between sessions', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await CaptureSettings.load(_NoService());
    expect(settings.highlighterStyle, ShapeStyle.highlighter);
    const style = ShapeStyle(color: ui.Color(0xFF00FFAA), width: StrokeSize.thick);
    await settings.setHighlighterStyle(style);
    expect((await CaptureSettings.load(_NoService())).highlighterStyle, style);
    expect((await CaptureSettings.load(_NoService())).editorStyle, const ShapeStyle());
  });
}

class _NoService extends CaptureService {
  @override
  Future<void> configure({required int maxSeconds, String? imageDir, String? videoDir, String? workDir, bool embedMetadata = false}) async {}
}
