import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/recognized_text.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_controller.dart';
import 'package:snapdock/editor/editor_find.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/theme/app_icons.dart';

/// 낱말마다 폭 40, 간격 10, 높이 20. 줄은 40씩 내려간다.
RecognizedText _text(List<String> lines) => RecognizedText([
      for (final (row, line) in lines.indexed)
        RecognizedLine(line, [
          for (final (i, word) in line.split(' ').indexed) RecognizedWord(word, Rect.fromLTWH(10 + i * 50, 10 + row * 40, 40, 20)),
        ]),
    ]);

Future<ui.Image> _white() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 300, 100), Paint()..color = Colors.white);
  return recorder.endRecording().toImage(300, 100);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('findText', () {
    test('ignores case and finds every place', () {
      expect(findText(_text(['Save the file', 'press save']), 'SAVE'), [
        const Rect.fromLTWH(10, 10, 40, 20),
        const Rect.fromLTWH(60, 50, 40, 20),
      ]);
    });

    test('part of a word marks the whole word', () {
      expect(findText(_text(['화면 설정에서']), '설정'), [const Rect.fromLTWH(60, 10, 40, 20)]);
    });

    test('ignores spacing, joins the words it spans, and stays on one line', () {
      final text = _text(['글자 복사 단추', '복 사']);
      expect(findText(text, '글자복사'), [const Rect.fromLTWH(10, 10, 90, 20)]);
      expect(findText(text, '복사'), [const Rect.fromLTWH(60, 10, 40, 20), const Rect.fromLTWH(10, 50, 90, 20)]);
      expect(findText(text, '단추복'), isEmpty);
    });

    test('one word counts once, and an empty query finds nothing', () {
      expect(findText(_text(['aaaa b']), 'a').length, 1);
      expect(findText(_text(['a']), '  '), isEmpty);
    });
  });

  test('reads once, tries again after a failure, and leaves out what was cropped away', () async {
    var reads = 0;
    final find = EditorFind(() async {
      if (++reads == 1) throw StateError('ocr');
      return _text(['a b']);
    });
    await find.open();
    expect(find.status, FindStatus.failed);
    find.close();
    await find.open();
    find.close();
    await find.open();
    expect(reads, 2);
    find.setQuery('a');
    expect(find.matches(const Rect.fromLTWH(0, 0, 300, 100)).length, 1);
    expect(find.matches(const Rect.fromLTWH(30, 0, 270, 100)), [const Rect.fromLTRB(30, 10, 50, 30)]);
    expect(find.matches(const Rect.fromLTWH(60, 0, 200, 100)), isEmpty);
    find.close();
    expect(find.matches(const Rect.fromLTWH(0, 0, 300, 100)), isEmpty);
  });

  group('markAll', () {
    const areas = [Rect.fromLTWH(10, 10, 40, 50), Rect.fromLTWH(100, 10, 40, 20)];

    test('adds them all as one step and not twice', () async {
      final e = EditorController(itemId: 1, source: await _white());
      for (final kind in [ShapeKind.highlighter, ShapeKind.rect, ShapeKind.mosaic]) {
        e.markAll(kind, areas);
        e.markAll(kind, areas);
      }
      expect(e.document.shapes.map((s) => s.kind.name), ['highlighter', 'highlighter', 'rect', 'rect', 'mosaic', 'mosaic']);
      e.undo();
      expect(e.document.shapes.length, 4);
      expect(e.document.shapes.last.kind, ShapeKind.rect);
    });

    test('the highlighter is as tall as the text, whatever the step', () async {
      final e = EditorController(itemId: 1, source: await _white())..markAll(ShapeKind.highlighter, areas);
      expect(e.document.shapes.map((s) => s.strokeWidth), [54, 24]);
      final png = await renderPng(e.source, e.document);
      final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      int blue(int x, int y) => data.getUint8((y * image.width + x) * 4 + 2);
      expect(blue(30, 10), lessThan(100));
      expect(blue(30, 60), lessThan(100));
      expect(blue(30, 70), 255);
      expect(blue(75, 20), 255);
    });

    test('the height survives JSON and moving, and a new step replaces it', () async {
      final e = EditorController(itemId: 1, source: await _white())..markAll(ShapeKind.highlighter, areas);
      expect(EditDocument.fromJson(e.document.toJson()), e.document);
      final shape = e.document.shapes.first;
      expect(shape.moved(const Offset(1, 1)).strokeWidth, 54);
      expect(shape.copyWith(style: shape.style.copyWith(color: Colors.red)).strokeWidth, 54);
      expect(shape.copyWith(style: shape.style.copyWith(width: StrokeSize.thin)).strokeWidth, 8);
    });
  });

  testWidgets('find, mark everything, and close', (tester) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ui.Image image;
    await tester.runAsync(() async => image = await _white());
    final editor = EditorController(itemId: 1, source: image);
    addTearDown(editor.dispose);
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: EditorView(
        editor: editor,
        onDone: () async => closed++,
        onCancel: () async => closed++,
        onCopy: () async {},
        onSave: () async => true,
        onRecognize: () async => _text(['rom ram', 'rom']),
      ),
    ));
    await tester.pump();

    final mod = Platform.isMacOS ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(mod);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    // 칸에 쓰는 동안 글자 키와 Enter는 도구나 완료로 가지 않는다.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(editor.tool, EditTool.select);
    expect(closed, 0);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('맞는 곳이 없어요'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ROM');
    await tester.pump();
    expect(find.text('2곳'), findsOneWidget);
    expect(editor.dirty, isFalse, reason: 'the markers are not part of the picture');

    await tester.tap(find.widgetWithText(OutlinedButton, '모자이크'));
    await tester.pump();
    expect(editor.document.shapes.map((s) => s.kind), [ShapeKind.mosaic, ShapeKind.mosaic]);

    // 단추를 누른 뒤에는 단축키가 다시 듣고, Esc는 편집기보다 찾기를 먼저 닫는다.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(editor.tool, EditTool.rect);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(closed, 0);
    expect(find.byWidgetPredicate((w) => w is AppIcon && w.icon == AppIcons.search), findsOneWidget);
  });
}
