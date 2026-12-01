import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/editor/editor_canvas.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/editor/editor_viewport.dart';
import 'package:snapdock/l10n/app_localizations.dart';

EditorViewport _viewport({Size box = const Size(800, 600), Size image = const Size(1600, 900), double pixelRatio = 1}) =>
    EditorViewport()..measure(box: box, image: image, pixelRatio: pixelRatio);

/// 캔버스의 [at] 밑에 있는 그림의 점.
Offset _under(EditorViewport v, Offset at) => (at - v.origin) / v.scale;

void main() {
  group('viewport', () {
    test('fit shrinks a big picture to the padded canvas and centers it', () {
      final v = _viewport();
      expect(v.isFit, isTrue);
      expect(v.zoom, closeTo((800 - 32) / 1600, 1e-9));
      expect(v.origin, Offset(16, (600 - 900 * v.scale) / 2));
      expect(v.canPan, isFalse);
    });

    test('fit never enlarges, and 100% means one picture pixel per screen pixel', () {
      final small = _viewport(image: const Size(100, 50), pixelRatio: 2);
      expect(small.zoom, 1);
      expect(small.scale, 0.5);
      final big = _viewport(pixelRatio: 2)..actualSize();
      expect(big.zoom, 1);
      expect(big.scale, 0.5);
      expect(big.isFit, isFalse);
    });

    test('buttons walk the steps and stop at the ends', () {
      final v = _viewport(image: const Size(400, 300));
      expect(v.zoom, 1);
      v.zoomIn();
      expect(v.zoom, 1.5);
      for (var i = 0; i < 20; i++) {
        v.zoomIn();
      }
      expect(v.zoom, EditorViewport.maxZoom);
      expect(v.canZoomIn, isFalse);
      for (var i = 0; i < 20; i++) {
        v.zoomOut();
      }
      expect(v.zoom, EditorViewport.minZoom);
      expect(v.canZoomOut, isFalse);
    });

    test('a huge picture can still be zoomed out as far as fit', () {
      final v = _viewport(image: const Size(20000, 10000))..actualSize();
      for (var i = 0; i < 20; i++) {
        v.zoomOut();
      }
      expect(v.zoom, closeTo(768 / 20000, 1e-9));
    });

    test('zooming keeps the point under the pointer', () {
      final v = _viewport()..actualSize();
      const at = Offset(200, 150);
      final before = _under(v, at);
      v.zoomBy(2, focus: at);
      expect(_under(v, at).dx, closeTo(before.dx, 1e-6));
      expect(_under(v, at).dy, closeTo(before.dy, 1e-6));
    });

    test('panning stops when the edge comes into view, and not at all when everything fits', () {
      final v = _viewport()..actualSize();
      v.panBy(const Offset(10000, 10000));
      expect(v.origin, const Offset(16, 16));
      v.panBy(const Offset(-100000, -100000));
      expect(v.origin, const Offset(800 - 16 - 1600, 600 - 16 - 900));
      // 끝에서 반대로 끌면 바로 따라온다.
      v.panBy(const Offset(10, 0));
      expect(v.origin.dx, 800 - 16 - 1600 + 10);

      v.fit();
      var notified = 0;
      v.addListener(() => notified++);
      v.panBy(const Offset(50, 50));
      expect(notified, 0);
    });

    test('shrinking the picture pulls it back into view', () {
      final v = _viewport()
        ..actualSize()
        ..panBy(const Offset(-5000, -5000));
      v.measure(box: const Size(800, 600), image: const Size(100, 100), pixelRatio: 1);
      expect(v.origin, const Offset(350, 250));
    });
  });

  group('in the editor', () {
    final command = Platform.isMacOS ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;

    Future<EditorController> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late ui.Image image;
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 400, 200), Paint()..color = const Color(0xFFFFFFFF));
        image = await recorder.endRecording().toImage(400, 200);
      });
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

    Future<void> shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(command);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(command);
      await tester.pump();
    }

    testWidgets('shortcuts and the chip zoom in, out and back to fit', (tester) async {
      await open(tester);
      expect(find.text('100%'), findsOneWidget);
      await shortcut(tester, LogicalKeyboardKey.equal);
      expect(find.text('150%'), findsOneWidget);
      await shortcut(tester, LogicalKeyboardKey.minus);
      await shortcut(tester, LogicalKeyboardKey.minus);
      expect(find.text('75%'), findsOneWidget);
      await shortcut(tester, LogicalKeyboardKey.digit1);
      expect(find.text('100%'), findsOneWidget);
      await tester.tap(find.byTooltip('확대 (${Platform.isMacOS ? '⌘' : 'Ctrl+'}+)'));
      await tester.pump();
      expect(find.text('150%'), findsOneWidget);
      await tester.tap(find.text('맞춤'));
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);
      await shortcut(tester, LogicalKeyboardKey.equal);
      await shortcut(tester, LogicalKeyboardKey.digit0);
      expect(find.text('100%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('drawing while zoomed lands where the pointer is', (tester) async {
      final editor = await open(tester);
      await shortcut(tester, LogicalKeyboardKey.equal);
      await shortcut(tester, LogicalKeyboardKey.equal); // 200%
      editor.setTool(EditTool.rect);
      await tester.pump();
      final center = tester.getCenter(find.byType(EditorCanvas));
      await tester.dragFrom(center, const Offset(40, 20), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(editor.document.shapes.single.points, const [Offset(200, 100), Offset(220, 110)]);
    });

    testWidgets('Space or the middle button drags the picture without drawing', (tester) async {
      final editor = await open(tester);
      for (var i = 0; i < 5; i++) {
        await shortcut(tester, LogicalKeyboardKey.equal); // 600%: 2400×1200
      }
      editor.setTool(EditTool.rect);
      await tester.pump();
      final center = tester.getCenter(find.byType(EditorCanvas));

      Future<Offset> pointAtCenter() async {
        await tester.dragFrom(center, const Offset(60, 60), kind: PointerDeviceKind.mouse);
        await tester.pump();
        final start = editor.document.shapes.last.points.first;
        editor.undo();
        await tester.pump();
        return start;
      }

      expect(await pointAtCenter(), const Offset(200, 100));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.dragFrom(center, const Offset(-60, -30), kind: PointerDeviceKind.mouse);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(editor.document.shapes, isEmpty);
      expect(await pointAtCenter(), const Offset(210, 105));

      await tester.dragFrom(center, const Offset(60, 30), kind: PointerDeviceKind.mouse, buttons: kMiddleMouseButton);
      await tester.pump();
      expect(editor.document.shapes, isEmpty);
      expect(await pointAtCenter(), const Offset(200, 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the cursor shows that the picture is being moved', (tester) async {
      await open(tester);
      final center = tester.getCenter(find.byType(EditorCanvas));
      // Windows에는 손 모양 커서가 없다.
      final ready = Platform.isWindows ? SystemMouseCursors.move : SystemMouseCursors.grab;
      final moving = Platform.isWindows ? SystemMouseCursors.move : SystemMouseCursors.grabbing;
      MouseCursor? cursor() => RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse, pointer: 1, buttons: kMiddleMouseButton);
      await mouse.addPointer(location: center);
      await mouse.moveTo(center);
      await tester.pump();
      final idle = cursor();
      expect(idle, isNot(moving));

      // 움직이지 않고 누르기만 해도 바뀐다.
      await mouse.down(center);
      await tester.pump();
      expect(cursor(), moving);
      await mouse.up();
      await tester.pump();
      expect(cursor(), idle);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(cursor(), ready);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(cursor(), idle);
      await mouse.removePointer();
    });

    testWidgets('the wheel scrolls, and with Ctrl it zooms', (tester) async {
      final editor = await open(tester);
      final center = tester.getCenter(find.byType(EditorCanvas));
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(center);
      await tester.sendKeyDownEvent(command);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -1000)));
      await tester.sendKeyUpEvent(command);
      await tester.pump();
      expect(find.text('448%'), findsOneWidget);

      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 112)));
      await tester.pump();
      editor.setTool(EditTool.rect);
      await tester.pump();
      await tester.dragFrom(center, const Offset(45, 45), kind: PointerDeviceKind.mouse);
      await tester.pump();
      // 아래로 112만큼 내렸으니 가운데에는 25픽셀 아래가 와 있다.
      expect(editor.document.shapes.single.points.first.dy, closeTo(125, 0.2));
      expect(tester.takeException(), isNull);
    });
  });
}
