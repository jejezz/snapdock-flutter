import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_canvas.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/l10n/app_localizations.dart';

Future<ui.Image> _blank([double w = 200, double h = 100]) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  return recorder.endRecording().toImage(w.round(), h.round());
}

Annotation _text(String text, {ui.Offset at = const ui.Offset(20, 20), ShapeStyle style = const ShapeStyle(), int turns = 0, bool mirrored = false}) =>
    Annotation(kind: ShapeKind.text, points: [at], style: style, text: text, turns: turns, mirrored: mirrored);

Future<int Function(int, int)> _pixels(ui.Image source, EditDocument document) async {
  final png = await renderPng(source, document);
  final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
  final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (x, y) => data.getUint32((y * image.width + x) * 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('text shape', () {
    test('its box grows with the text and the size step, and is padded only with a background', () {
      final one = _text('가');
      final longer = _text('가나다라');
      final two = _text('가\n나');
      expect(longer.textSize.width, greaterThan(one.textSize.width));
      expect(two.textSize.height, greaterThan(one.textSize.height));
      final big = _text('가', style: const ShapeStyle(width: StrokeSize.thick));
      expect(big.textSize.height, greaterThan(one.textSize.height));
      final boxed = _text('가', style: const ShapeStyle(fill: FillStyle.solid));
      expect(boxed.textSize.width, greaterThan(one.textSize.width));
      expect(_text('').textSize.height, greaterThan(0), reason: 'an empty box still has one line');
    });

    test('is picked anywhere in its box, has no anchors, and moves as a whole', () {
      final t = _text('hello');
      final size = t.textSize;
      expect(t.hits(const ui.Offset(20, 20) + ui.Offset(size.width / 2, size.height / 2), 0), isTrue);
      expect(t.hits(const ui.Offset(10, 10), 0), isFalse);
      expect(t.hits(const ui.Offset(10, 10), 12), isTrue, reason: 'with room to spare');
      expect(t.handles, isEmpty);
      expect(t.resized(0, const ui.Offset(0, 0)), same(t));
      expect(t.moved(const ui.Offset(5, 6)).points.single, const ui.Offset(25, 26));
      expect(t.moved(const ui.Offset(5, 6)).text, 'hello');
      expect(t.bounds, ui.Rect.fromLTWH(20, 20, size.width, size.height));
    });

    test('colors: plain text takes the color, a solid background takes a readable one', () {
      final plain = _text('a', style: const ShapeStyle(color: ui.Color(0xFF0000FF)));
      expect(plain.textColor, const ui.Color(0xFF0000FF));
      expect(plain.boxColor, isNull);
      final onDark = _text('a', style: const ShapeStyle(color: ui.Color(0xFF0000FF), fill: FillStyle.solid));
      expect(onDark.boxColor, const ui.Color(0xFF0000FF));
      expect(onDark.textColor, const ui.Color(0xFFFFFFFF));
      final onLight = _text('a', style: const ShapeStyle(color: ui.Color(0xFFF2D335), fill: FillStyle.solid));
      expect(onLight.textColor, const ui.Color(0xFF000000));
      final tint = _text('a', style: const ShapeStyle(color: ui.Color(0xFF0000FF), fill: FillStyle.translucent));
      expect(tint.boxColor!.a, closeTo(ShapeStyle.translucentAlpha, 0.01));
      expect(tint.textColor, const ui.Color(0xFF0000FF));
    });

    test('keeps its text, size step and orientation through JSON', () {
      final document = EditDocument(
        shapes: [_text('안녕\n세상', style: const ShapeStyle(width: StrokeSize.thick, fill: FillStyle.solid), turns: 3, mirrored: true)],
      );
      final back = EditDocument.fromJson(document.toJson());
      expect(back, document);
      expect(back.shapes.single.text, '안녕\n세상');
      expect([back.shapes.single.turns, back.shapes.single.mirrored], [3, true]);
    });

    test('a solid background is drawn where the box is, and upright text stays upright when the picture was turned', () async {
      final style = const ShapeStyle(color: ui.Color(0xFF0000FF), fill: FillStyle.solid);
      final box = _text('가', style: style, at: const ui.Offset(30, 20));
      final size = box.textSize;
      final at = await _pixels(await _blank(), EditDocument(shapes: [box]));
      expect(at(30 + 2, 20 + 2), 0x0000FFFF, reason: 'inside the box, in the padding');
      expect(at(30 + (size.width / 2).floor(), 20 + size.height.floor() - 2), 0x0000FFFF, reason: 'the bottom edge, away from the rounded corners');
      expect(at(30 + size.width.ceil() + 3, 40), 0xFFFFFFFF, reason: 'outside the box');
      expect(at(10, 10), 0xFFFFFFFF);

      // 놓을 때 이미지가 오른쪽으로 돌려져 있었다면(turns: 1) 글자는 그 화면에서 똑바로 보인다. 300×300 그림을 돌리면
      // 원본의 (100,200)은 화면의 (300-200, 100)=(100,100)이 되고, 상자는 거기서 오른쪽·아래로 size만큼 펼쳐진다.
      final turned = EditDocument(transform: ImageTransform.identity.rotatedRight(), shapes: [
        _text('가', style: style, at: const ui.Offset(100, 200), turns: 1),
      ]);
      final rotated = await _pixels(await _blank(300, 300), turned);
      expect(rotated(100 + 2, 100 + 2), 0x0000FFFF, reason: 'top left of the box');
      expect(rotated(100 + (size.width / 2).floor(), 100 + size.height.floor() - 2), 0x0000FFFF, reason: 'the bottom edge: the box is upright');
      expect(rotated(100 + size.width.ceil() - 2, 100 + (size.height / 2).floor()), 0x0000FFFF, reason: 'the right edge');
      expect(rotated(100 + 2, 100 + size.height.ceil() + 4), 0xFFFFFFFF, reason: 'below the box');
      expect(rotated(100 - 4, 100 + 2), 0xFFFFFFFF, reason: 'left of the box');
    });
  });

  group('text editing', () {
    Future<EditorController> editor() async => EditorController(itemId: 1, source: await _blank());

    void click(EditorController e, ui.Offset at) {
      e.pointerDown(at, tolerance: 3, handleRadius: 4);
      e.pointerUp();
    }

    test('a click with the text tool opens a box, and committing places the text and selects it', () async {
      final e = await editor()..setTool(EditTool.text);
      click(e, const ui.Offset(40, 30));
      expect(e.editingText, isTrue);
      expect(e.textEdit!.anchor, const ui.Offset(40, 30));
      expect(e.document.shapes, isEmpty);
      e.setText('안녕하세요');
      e.commitText();
      expect(e.editingText, isFalse);
      expect(e.document.shapes.single.text, '안녕하세요');
      expect(e.document.shapes.single.points.single, const ui.Offset(40, 30));
      expect(e.selectedIndex, 0);
      e.undo();
      expect(e.document.shapes, isEmpty);
    });

    test('empty text is not placed, trailing blank lines are trimmed, nothing happens when not typing', () async {
      final e = await editor()..setTool(EditTool.text);
      e.commitText();
      click(e, const ui.Offset(40, 30));
      e.setText('  \n');
      e.commitText();
      expect(e.document.shapes, isEmpty);
      expect(e.dirty, isFalse);
      click(e, const ui.Offset(40, 30));
      e.setText('끝\n\n  ');
      e.commitText();
      expect(e.document.shapes.single.text, '끝');
    });

    test('a click elsewhere, another tool, undo and the end of editing all put the typed text down first', () async {
      final e = await editor()..setTool(EditTool.text);
      click(e, const ui.Offset(20, 20));
      e.setText('첫째');
      click(e, const ui.Offset(120, 60));
      expect(e.document.shapes.single.text, '첫째');
      expect(e.editingText, isFalse, reason: 'that click only ends the typing');
      expect(e.selected, isNull, reason: 'no box is left around the text');
      click(e, const ui.Offset(120, 60));
      expect(e.textEdit!.anchor, const ui.Offset(120, 60), reason: 'the next click opens the next box');
      e.setText('둘째');
      e.setTool(EditTool.rect);
      expect(e.document.shapes.map((s) => s.text), ['첫째', '둘째']);

      e.setTool(EditTool.text);
      click(e, const ui.Offset(20, 80));
      e.setText('셋째');
      e.rotateRight();
      expect(e.document.shapes.length, 3);
      click(e, const ui.Offset(5, 5));
      e.setText('넷째');
      expect(await e.commit(CaptureController(CaptureService(), storeDir: Directory.systemTemp)), isNull, reason: 'the item is gone, but the typed text was put down');
      expect(e.document.shapes.length, 4);
    });

    test('Escape puts the text down, and only then does the usual ladder start', () async {
      final e = await editor()..setTool(EditTool.text);
      click(e, const ui.Offset(20, 20));
      e.setText('끝내기');
      expect(e.escape(), isTrue);
      expect(e.document.shapes.single.text, '끝내기');
      expect(e.editingText, isFalse);
      expect(e.escape(), isTrue, reason: 'next: let go of the selection');
      expect(e.selected, isNull);
    });

    test('a click on a text with the text tool, or a second click with the select tool, edits it; a drag moves it', () async {
      final e = await editor()..setTool(EditTool.text);
      click(e, const ui.Offset(20, 20));
      e.setText('고칠 글자');
      e.commitText();
      final inside = const ui.Offset(24, 24);

      // 글자 도구: 한 번 누르면 바로 고친다. 새 글자를 만들지 않는다.
      click(e, inside);
      expect(e.editingText, isTrue);
      expect(e.textEdit!.index, 0);
      expect(e.textEdit!.text, '고칠 글자');
      expect(e.hiddenShape, 0, reason: 'the box shows it, so the picture does not');
      e.setText('고친 글자');
      e.commitText();
      expect(e.document.shapes.single.text, '고친 글자');

      // 선택 도구: 첫 번째는 고르기, 두 번째가 고치기.
      e.setTool(EditTool.select);
      e.escape();
      expect(e.selected, isNull);
      click(e, inside);
      expect(e.selectedIndex, 0);
      expect(e.editingText, isFalse);
      click(e, inside);
      expect(e.editingText, isTrue);
      e.commitText();

      // 끌면 옮긴다.
      e.pointerDown(inside, tolerance: 3, handleRadius: 4);
      e.pointerMove(inside + const ui.Offset(30, 10), slop: 1);
      e.pointerUp();
      expect(e.editingText, isFalse);
      expect(e.document.shapes.single.points.single, const ui.Offset(50, 30));
      expect(e.document.shapes.single.text, '고친 글자');
    });

    test('emptying an existing text deletes it, and one undo brings it back', () async {
      final e = await editor()..setTool(EditTool.text);
      click(e, const ui.Offset(20, 20));
      e.setText('지울 글자');
      e.commitText();
      click(e, const ui.Offset(24, 24));
      e.setText('');
      e.commitText();
      expect(e.document.shapes, isEmpty);
      e.undo();
      expect(e.document.shapes.single.text, '지울 글자');
    });

    test('a text put down on a turned picture is upright for the person who put it down', () async {
      final e = await editor()
        ..rotateRight()
        ..setTool(EditTool.text);
      click(e, const ui.Offset(30, 20));
      e.setText('돌린 뒤');
      e.commitText();
      final shape = e.document.shapes.single;
      expect([shape.turns, shape.mirrored], [1, false]);
      e.rotateLeft();
      expect(e.document.shapes.single.turns, 1, reason: 'the text keeps what it was put down with and turns along with the picture');
    });

    test('the text style is the ordinary one: color and size step, background from fill', () async {
      final e = await editor()..setTool(EditTool.text);
      e.setStrokeSize(StrokeSize.thick);
      e.setFill(FillStyle.solid);
      e.setColor(const ui.Color(0xFF123456));
      click(e, const ui.Offset(20, 20));
      e.setText('스타일');
      e.commitText();
      expect(e.document.shapes.single.style, const ShapeStyle(color: ui.Color(0xFF123456), width: StrokeSize.thick, fill: FillStyle.solid));
      // 놓은 글자를 고른 채 바꾸면 그 글자가 바뀐다.
      e.setFill(FillStyle.none);
      expect(e.document.shapes.single.style.fill, FillStyle.none);
    });
  });

  group('in the editor', () {
    Future<EditorController> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late ui.Image image;
      await tester.runAsync(() async => image = await _blank(400, 200));
      final editor = EditorController(itemId: 1, source: image);
      addTearDown(editor.dispose);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: EditorView(editor: editor, onDone: () async {}, onCancel: () async {}, onCopy: () async {}, onSave: () async => true),
      ));
      await tester.pump();
      return editor;
    }

    testWidgets('T opens the text tool, a click opens a real text field, typing does not trigger shortcuts', (tester) async {
      final editor = await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pump();
      expect(editor.tool, EditTool.text);
      expect(find.text('크기'), findsOneWidget);
      expect(find.text('배경'), findsOneWidget);
      expect(find.byTooltip('텍스트 (T)'), findsOneWidget);

      final center = tester.getCenter(find.byType(EditorCanvas));
      await tester.tapAt(center);
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(editor.editingText, isTrue);

      // 글자 키는 단축키가 아니라 입력이다.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      expect(editor.tool, EditTool.text, reason: 'the letter shortcuts are off while typing');
      expect(editor.document.shapes, isEmpty);

      await tester.enterText(find.byType(TextField), '여러 줄\n글자');
      await tester.pump();
      expect(editor.textEdit!.text, '여러 줄\n글자');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(editor.document.shapes.single.text, '여러 줄\n글자');

      // 입력이 끝나면 단축키가 다시 듣는다.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(editor.tool, EditTool.rect);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the box sits where the text will land, with the same size and background', (tester) async {
      final editor = await open(tester);
      editor.setTool(EditTool.text);
      editor.setStrokeSize(StrokeSize.thick);
      editor.setFill(FillStyle.solid);
      await tester.pump();
      final center = tester.getCenter(find.byType(EditorCanvas));
      await tester.tapAt(center);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '가나다');
      await tester.pump();

      // 400×200 그림은 늘리지 않고 가운데에 놓인다. 칸의 글자 크기는 원본 글자 크기와 같다(1:1).
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.style!.fontSize, StrokeSize.thick.fontSize);
      final canvas = tester.getRect(find.byType(EditorCanvas));
      final imageTopLeft = canvas.topLeft + Offset((canvas.width - 400) / 2, (canvas.height - 200) / 2);
      // 배경을 채우면 글자는 상자 안쪽 여백만큼 들어가 있다.
      final padding = Offset(StrokeSize.thick.fontSize * 0.3, StrokeSize.thick.fontSize * 0.15);
      final at = tester.getTopLeft(find.byType(TextField));
      expect((at - imageTopLeft - editor.textEdit!.anchor - padding).distance, lessThan(1.5));

      // 색을 고르려고 단추를 누르면 쓰던 글자가 먼저 놓이고, 그 글자의 색이 바뀐다.
      await tester.tap(find.byTooltip('파랑'));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(editor.document.shapes.single.style.color, const Color(0xFF378ADD));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dashed box shows where to type, goes away on a click elsewhere and comes back on the text', (tester) async {
      final editor = await open(tester);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: tester.widget(find.byType(MaterialApp))));
      await tester.pump();

      /// 화면에 점선의 파란색이 몇 픽셀 있는가 ([area] 안).
      Future<int> blue(Rect area) async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        return (await tester.runAsync(() async {
          final image = await boundary.toImage();
          final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          var count = 0;
          for (var y = area.top.round(); y < area.bottom.round(); y++) {
            for (var x = area.left.round(); x < area.right.round(); x++) {
              final at = (y * image.width + x) * 4;
              if (data.getUint8(at) < 100 && data.getUint8(at + 2) > 200) count++;
            }
          }
          image.dispose();
          return count;
        }))!;
      }

      editor.setTool(EditTool.text);
      await tester.pump();
      final center = tester.getCenter(find.byType(EditorCanvas));
      final picture = Rect.fromCenter(center: center, width: 380, height: 180);
      expect(await blue(picture), 0);

      // 배경 없이 빈 칸이어도 쓸 자리가 보인다.
      await tester.tapAt(center);
      await tester.pump();
      final empty = tester.getSize(find.byType(TextField));
      expect(empty.width, greaterThanOrEqualTo(editor.textEdit!.annotation.style.width.fontSize * 4));
      expect(await blue(picture), greaterThan(50));

      await tester.enterText(find.byType(TextField), '글자');
      await tester.pump();
      expect(await blue(picture), greaterThan(50));

      // 그림의 다른 곳을 누르면 글자만 남는다. 새 칸은 열리지 않는다.
      await tester.tapAt(center - const Offset(150, 60));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(editor.document.shapes.single.text, '글자');
      expect(await blue(picture), 0);

      // 글자를 다시 누르면 칸과 점선이 돌아온다.
      await tester.tapAt(center + const Offset(8, 8));
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(await blue(picture), greaterThan(50));

      // 선택 도구로 고르기만 해도 점선이 보인다.
      editor.setTool(EditTool.select);
      editor.escape();
      await tester.pump();
      await tester.tapAt(center + const Offset(8, 8));
      await tester.pump();
      expect(editor.editingText, isFalse);
      expect(await blue(picture), greaterThan(50));
    });

    testWidgets('copying or finishing while typing puts the text down first', (tester) async {
      final editor = await open(tester);
      editor.setTool(EditTool.text);
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byType(EditorCanvas)));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '복사 전');
      await tester.tap(find.text('복사'));
      await tester.pump();
      expect(editor.document.shapes.single.text, '복사 전');
      expect(editor.dirty, isTrue);
    });
  });
}
