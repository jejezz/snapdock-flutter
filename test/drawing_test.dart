import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/settings/capture_settings.dart';

const _red = 0xFF0000FF; // RGBA
const _white = 0xFFFFFFFF;
const _redStyle = ShapeStyle(color: ui.Color(0xFFFF0000), fill: FillStyle.solid, width: StrokeSize.thin);

/// 흰 100×60 이미지.
Future<ui.Image> _blank() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 100, 60), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  return recorder.endRecording().toImage(100, 60);
}

Future<int Function(int, int)> _reader(Uint8List png) async {
  final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (x, y) => data.getUint32((y * image.width + x) * 4);
}

Annotation _shape(ShapeKind kind, List<ui.Offset> points, [ShapeStyle style = const ShapeStyle()]) =>
    Annotation(kind: kind, points: points, style: style);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('shapes', () {
    const from = ui.Offset(10, 10), to = ui.Offset(50, 30);

    test('hollow boxes are picked by their outline, filled ones anywhere', () {
      for (final kind in [ShapeKind.rect, ShapeKind.ellipse]) {
        final hollow = _shape(kind, [from, to]);
        expect(hollow.hits(const ui.Offset(30, 10), 3), isTrue, reason: '$kind top edge');
        expect(hollow.hits(const ui.Offset(30, 20), 3), isFalse, reason: '$kind middle');
        expect(hollow.hits(const ui.Offset(70, 20), 3), isFalse);
        final filled = hollow.copyWith(style: const ShapeStyle(fill: FillStyle.translucent));
        expect(filled.hits(const ui.Offset(30, 20), 3), isTrue);
      }
      // 타원의 모서리는 상자 안이라도 타원이 아니다.
      expect(_shape(ShapeKind.ellipse, [from, to], _redStyle).hits(const ui.Offset(11, 11), 0), isFalse);
    });

    test('lines, arrows and pen strokes are picked near the stroke', () {
      final line = _shape(ShapeKind.line, [from, to]);
      expect(line.hits(const ui.Offset(30, 20), 2), isTrue);
      expect(line.hits(const ui.Offset(30, 30), 2), isFalse);
      final pen = _shape(ShapeKind.pen, const [ui.Offset(0, 0), ui.Offset(20, 0), ui.Offset(20, 20)]);
      expect(pen.hits(const ui.Offset(20, 10), 2), isTrue);
      expect(pen.hits(const ui.Offset(5, 15), 2), isFalse);
    });

    test('Shift keeps squares square and lines on 45 degrees', () {
      expect(constrainEnd(ShapeKind.rect, from, const ui.Offset(50, 20)), const ui.Offset(50, 50));
      expect(constrainEnd(ShapeKind.ellipse, from, const ui.Offset(0, -20)), const ui.Offset(-20, -20));
      expect(constrainEnd(ShapeKind.line, from, const ui.Offset(50, 12)), const ui.Offset(50, 10));
      final diagonal = constrainEnd(ShapeKind.arrow, from, const ui.Offset(40, 38));
      expect(diagonal.dx - from.dx, closeTo(diagonal.dy - from.dy, 0.11));
    });

    test('resizing moves the dragged edges and flips past the opposite side', () {
      final rect = _shape(ShapeKind.rect, [from, to]);
      expect(rect.resized(7, const ui.Offset(60, 50)).bounds, const ui.Rect.fromLTRB(10, 10, 60, 50));
      expect(rect.resized(3, const ui.Offset(70, 99)).bounds, const ui.Rect.fromLTRB(50, 10, 70, 30));
      expect(rect.resized(0, const ui.Offset(30, 0), constrain: true).bounds, const ui.Rect.fromLTRB(20, 0, 50, 30));
      final arrow = _shape(ShapeKind.arrow, [from, to]);
      expect(arrow.resized(1, const ui.Offset(0, 0)).points, [from, ui.Offset.zero]);
      final pen = _shape(ShapeKind.pen, const [ui.Offset(0, 0), ui.Offset(5, 10), ui.Offset(10, 0)]);
      expect(pen.resized(7, const ui.Offset(20, 20)).points, const [ui.Offset(0, 0), ui.Offset(10, 20), ui.Offset(20, 0)]);
      // 폭이 0인 펜 선도 0으로 나누지 않는다.
      final flat = _shape(ShapeKind.pen, const [ui.Offset(0, 5), ui.Offset(10, 5)]);
      expect(flat.resized(7, const ui.Offset(20, 40)).points, const [ui.Offset(0, 5), ui.Offset(20, 5)]);
    });

    test('a document with shapes survives JSON, skipping tools it does not know', () {
      final document = EditDocument(
        transform: ImageTransform.identity.rotatedRight(),
        shapes: [
          for (final kind in ShapeKind.values)
            _shape(kind, [from, to], const ShapeStyle(color: ui.Color(0xFF123456), width: StrokeSize.thick, fill: FillStyle.solid)),
        ],
      );
      expect(EditDocument.fromJson(document.toJson()), document);

      final newer = {...document.toJson(), 'shapes': [document.shapes.first.toJson(), {'kind': 'sticker', 'points': [1, 2]}]};
      expect(EditDocument.fromJson(newer).shapes, [document.shapes.first]);
    });
  });

  group('export', () {
    test('every kind of shape leaves its mark', () async {
      final source = await _blank();
      // 번호 스티커와 글자는 점 하나로 놓고, 모자이크·흐리게는 아래 그림이 있어야 해서 따로 시험한다 (marker_test.dart, text_test.dart, mask_test.dart).
      for (final kind in ShapeKind.values.where((k) => k != ShapeKind.number && k != ShapeKind.text && k != ShapeKind.mosaic && k != ShapeKind.blur)) {
        final shape = _shape(kind, const [ui.Offset(10, 30), ui.Offset(90, 30)], _redStyle);
        final box = kind.fillable ? _shape(kind, const [ui.Offset(10, 10), ui.Offset(90, 50)], _redStyle) : shape;
        final pixel = await _reader(await renderPng(source, EditDocument(shapes: [box])));
        expect(pixel(50, 30), _red, reason: kind.name);
        expect(pixel(2, 2), _white, reason: kind.name);
      }
    });

    test('shapes turn and flip together with the image', () async {
      final source = await _blank();
      final shapes = [_shape(ShapeKind.rect, const [ui.Offset(0, 0), ui.Offset(20, 10)], _redStyle)];

      final right = await _reader(await renderPng(source, EditDocument(transform: ImageTransform.identity.rotatedRight(), shapes: shapes)));
      expect(right(55, 5), _red, reason: 'top left goes to top right');
      expect(right(5, 5), _white);

      final flipped =
          await _reader(await renderPng(source, EditDocument(transform: ImageTransform.identity.flippedVertically(), shapes: shapes)));
      expect(flipped(5, 55), _red);
      expect(flipped(5, 5), _white);
    });

    test('screen points map back to the source for every orientation', () {
      const size = ui.Size(100, 60);
      var transform = ImageTransform.identity;
      for (var i = 0; i < 8; i++) {
        transform = i == 4 ? transform.flippedHorizontally() : transform.rotatedRight();
        const p = ui.Offset(13, 7);
        expect(transform.toSource(transform.toOutput(p, size), size), p, reason: '$transform');
      }
    });
  });

  group('editing with the mouse', () {
    Future<EditorController> editor() async => EditorController(itemId: 1, source: await _blank());

    void drag(EditorController e, ui.Offset from, ui.Offset to, {bool shift = false}) {
      e.pointerDown(from, tolerance: 3, handleRadius: 4);
      e.pointerMove(to, slop: 1, constrain: shift);
      e.pointerUp();
    }

    test('dragging draws a shape and selects it, and one undo removes it', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(10, 10), const ui.Offset(40, 30));
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(10, 10, 40, 30));
      expect(e.selectedIndex, 0);
      expect(e.dirty, isTrue);
      e.undo();
      expect(e.document.shapes, isEmpty);
      expect(e.selected, isNull);
      expect(e.dirty, isFalse);
      e.redo();
      expect(e.document.shapes.length, 1);
    });

    test('a click draws nothing but picks the shape under it', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(10, 10), const ui.Offset(40, 30));
      e.setTool(EditTool.ellipse);
      e.pointerDown(const ui.Offset(25, 10), tolerance: 3, handleRadius: 4);
      e.pointerUp();
      expect(e.document.shapes.length, 1);
      expect(e.selectedIndex, 0);
      e.pointerDown(const ui.Offset(90, 50), tolerance: 3, handleRadius: 4);
      e.pointerUp();
      expect(e.selected, isNull);
      expect(e.document.shapes.length, 1);
    });

    test('a drag inside a hollow shape draws a new one', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(0, 0), const ui.Offset(90, 50));
      e.setTool(EditTool.arrow);
      drag(e, const ui.Offset(40, 25), const ui.Offset(60, 35));
      expect(e.document.shapes.map((s) => s.kind), [ShapeKind.rect, ShapeKind.arrow]);
    });

    test('the pen keeps its path and stays unselected', () async {
      final e = await editor()..setTool(EditTool.pen);
      e.pointerDown(const ui.Offset(0, 0), tolerance: 3, handleRadius: 4);
      for (var x = 5.0; x <= 20; x += 5) {
        e.pointerMove(ui.Offset(x, x), slop: 1);
      }
      expect(e.preview.shapes.single.points.length, 5);
      expect(e.document.shapes, isEmpty, reason: 'not committed while dragging');
      e.pointerUp();
      expect(e.document.shapes.single.points.length, 5);
      expect(e.selected, isNull);
    });

    test('moving and resizing the selected shape are single undo steps', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(10, 10), const ui.Offset(30, 30));
      e.setTool(EditTool.select);
      drag(e, const ui.Offset(15, 10), const ui.Offset(20, 15)); // 앵커를 피해 테두리를 잡는다
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(15, 15, 35, 35));
      drag(e, const ui.Offset(35, 35), const ui.Offset(60, 40));
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(15, 15, 60, 40));
      e.undo();
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(15, 15, 35, 35));
      e.undo();
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(10, 10, 30, 30));
    });

    test('drawing stops at the image edge, and a moved shape cannot be lost outside', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(80, 40), const ui.Offset(500, 500));
      expect(e.document.shapes.single.bounds, const ui.Rect.fromLTRB(80, 40, 100, 60));
      drag(e, const ui.Offset(80, 45), const ui.Offset(-900, 45));
      expect(e.document.shapes.single.bounds.center.dx, 0);
    });

    test('style changes apply to the selection and to what comes next', () async {
      final saved = <ShapeStyle>[];
      final e = EditorController(itemId: 1, source: await _blank(), onStyleChanged: saved.add)..setTool(EditTool.rect);
      drag(e, const ui.Offset(10, 10), const ui.Offset(30, 30));
      e.setColor(const ui.Color(0xFF00FF00));
      e.setStrokeSize(StrokeSize.thick);
      expect(e.document.shapes.single.style, const ShapeStyle(color: ui.Color(0xFF00FF00), width: StrokeSize.thick));
      expect(saved.last, e.style);
      e.undo();
      expect(e.document.shapes.single.style.width, StrokeSize.medium);
      expect(e.style.width, StrokeSize.thick);
    });

    test('Escape lets go step by step, Delete removes the selection', () async {
      final e = await editor()..setTool(EditTool.rect);
      drag(e, const ui.Offset(10, 10), const ui.Offset(30, 30));
      expect(e.escape(), isTrue);
      expect(e.selected, isNull);
      expect(e.escape(), isTrue);
      expect(e.tool, EditTool.select);
      expect(e.escape(), isFalse);
      e.pointerDown(const ui.Offset(10, 20), tolerance: 3, handleRadius: 4);
      e.pointerUp();
      e.deleteSelected();
      expect(e.document.shapes, isEmpty);
      e.undo();
      expect(e.document.shapes.length, 1);
    });
  });

  test('the last style and custom color are remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await CaptureSettings.load(_NoService());
    expect(settings.editorStyle, const ShapeStyle());
    expect(settings.editorCustomColor, isNull);
    const style = ShapeStyle(color: ui.Color(0xFF010203), width: StrokeSize.thin, fill: FillStyle.translucent);
    await settings.setEditorStyle(style);
    await settings.setEditorCustomColor(style.color);
    final again = await CaptureSettings.load(_NoService());
    expect(again.editorStyle, style);
    expect(again.editorCustomColor, style.color);
  });
}

class _NoService extends CaptureService {
  @override
  Future<void> configure({required int maxSeconds, String? imageDir, String? videoDir, String? workDir, bool embedMetadata = false}) async {}
}
