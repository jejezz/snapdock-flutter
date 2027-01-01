import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/capture/recognized_text.dart';
import 'package:snapdock/editor/edit_document.dart';

class _FakeService extends CaptureService {
  _FakeService(this.results);

  final List<CaptureResult?> results;
  final copied = <Uint8List>[];
  final copiedFiles = <String>[];

  @override
  Future<CaptureResult?> captureRegion({required CaptureShape shape}) async => results.removeAt(0);

  @override
  Future<void> copyImage(Uint8List png) async => copied.add(png);

  @override
  Future<void> copyFile(String path) async => copiedFiles.add(path);

  /// null이면 인식이 실패한다.
  RecognizedText? recognized = const RecognizedText([]);
  final copiedTexts = <String>[];

  @override
  Future<RecognizedText> recognizeText(Uint8List png) async => recognized ?? (throw StateError('ocr'));

  @override
  Future<void> copyText(String text) async => copiedTexts.add(text);

  @override
  Future<bool> hasPermission() async => true;
}

class _SlowService extends _FakeService {
  _SlowService(super.results);

  @override
  Future<RecognizedText> recognizeText(Uint8List png) async {
    await Future<void>.delayed(CaptureController.readingNoticeDelay * 1.5);
    return super.recognizeText(png);
  }
}

CaptureResult _image([int byte = 1]) => CaptureResult(
      action: CaptureAction.copy,
      shape: CaptureShape.rect,
      png: Uint8List.fromList([byte, 2, 3]),
      width: 30,
      height: 20,
    );

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('snapdock_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a capture is written to the store and listed newest first', () async {
    final controller = CaptureController(_FakeService([_image(1), _image(2)]), storeDir: dir);
    await controller.capture();
    await controller.capture();

    expect(controller.items.length, 2);
    expect(controller.items.first.id, 2);
    expect(File(controller.items.first.path).readAsBytesSync().first, 2);
    expect(controller.items.first.previewPath, controller.items.first.path);
  });

  test('items survive a restart', () async {
    final first = CaptureController(_FakeService([_image()]), storeDir: dir);
    await first.capture();
    await first.flush();

    final second = CaptureController(_FakeService([_image(9)]), storeDir: dir);
    await second.load();
    expect(second.items.length, 1);
    expect(second.items.single.width, 30);

    await second.capture();
    expect(second.items.first.id, 2, reason: 'ids keep counting after a restart');
  });

  test('items whose files are gone are dropped on load', () async {
    final first = CaptureController(_FakeService([_image()]), storeDir: dir);
    await first.capture();
    await first.flush();
    File(first.items.single.path).deleteSync();

    final second = CaptureController(_FakeService([]), storeDir: dir);
    await second.load();
    expect(second.items, isEmpty);
  });

  test('the oldest items are discarded beyond the limit', () async {
    final controller = CaptureController(
      _FakeService([for (var i = 0; i < CaptureController.maxItems + 3; i++) _image()]),
      storeDir: dir,
    );
    for (var i = 0; i < CaptureController.maxItems + 3; i++) {
      await controller.capture();
    }
    expect(controller.items.length, CaptureController.maxItems);
    expect(controller.items.last.id, 4);
  });

  test('copying an image sends its bytes; a recording sends its file', () async {
    final service = _FakeService([
      _image(5),
      CaptureResult(
        action: CaptureAction.copy,
        shape: CaptureShape.rect,
        kind: CaptureKind.video,
        png: Uint8List.fromList([7]),
        width: 10,
        height: 10,
        durationMs: 3000,
        savedPath: '${Directory.systemTemp.path}/does-not-matter.mp4',
      ),
    ]);
    final controller = CaptureController(service, storeDir: dir);
    await controller.capture();
    await controller.capture();

    await controller.copy(controller.items.last);
    expect(service.copied.single.first, 5);
    await controller.copy(controller.items.first);
    expect(service.copiedFiles.single, endsWith('does-not-matter.mp4'));
    expect(controller.items.first.duration, const Duration(seconds: 3));
  });

  test('removing an item takes it out of the saved list', () async {
    final first = CaptureController(_FakeService([_image(), _image()]), storeDir: dir);
    await first.capture();
    await first.capture();
    first.remove(first.items.first);
    await first.flush();

    final second = CaptureController(_FakeService([]), storeDir: dir);
    await second.load();
    expect(second.items.length, 1);
  });

  test('clearing empties the list and the saved list', () async {
    final first = CaptureController(_FakeService([_image(), _image(), _image()]), storeDir: dir);
    await first.capture();
    await first.capture();
    await first.capture();
    expect(first.items.length, 3);

    var notified = 0;
    first.addListener(() => notified++);
    first.clear();
    await first.flush();
    expect(first.items, isEmpty);
    expect(notified, 1);

    final second = CaptureController(_FakeService([]), storeDir: dir);
    await second.load();
    expect(second.items, isEmpty);
  });

  group('copy text', () {
    CaptureResult textCapture() => CaptureResult(
          action: CaptureAction.text,
          shape: CaptureShape.rect,
          png: Uint8List.fromList([1]),
          width: 30,
          height: 20,
        );

    Future<(CaptureController, _FakeService)> run(RecognizedText? recognized) async {
      final service = _FakeService([textCapture()])..recognized = recognized;
      final controller = CaptureController(service, storeDir: dir);
      await controller.capture();
      await pumpEventQueue();
      return (controller, service);
    }

    test('copies the lines and keeps the picture with its text', () async {
      final (controller, service) = await run(const RecognizedText([RecognizedLine('안녕 Hello', []), RecognizedLine('둘째 줄 ', [])]));
      expect(service.copiedTexts, ['안녕 Hello\n둘째 줄']);
      expect(controller.textCopied.value!.status, TextCopyStatus.copied);
      expect(controller.textCopied.value!.preview, '안녕 Hello\n둘째 줄');
      expect(controller.items.single.text, '안녕 Hello\n둘째 줄');
      expect(service.copied, isEmpty);

      await controller.flush();
      final restarted = CaptureController(_FakeService([]), storeDir: dir);
      await restarted.load();
      expect(restarted.items.single.text, '안녕 Hello\n둘째 줄');
      expect(controller.busy, isFalse);
    });

    test('keeps the clipboard when there is no text', () async {
      final (controller, service) = await run(const RecognizedText([]));
      expect(service.copiedTexts, isEmpty);
      expect(controller.textCopied.value!.status, TextCopyStatus.notFound);
      expect(controller.items, isEmpty);
    });

    test('points to the missing Korean component but still copies what was read', () async {
      final (controller, service) = await run(const RecognizedText([RecognizedLine('abc', [])], koreanMissing: true));
      expect(service.copiedTexts, ['abc']);
      expect(controller.textCopied.value!.status, TextCopyStatus.koreanMissing);
    });

    test('says it is reading only when it takes long', () async {
      final service = _SlowService([textCapture()]);
      final controller = CaptureController(service, storeDir: dir);
      final seen = <TextCopyStatus>[];
      controller.textCopied.addListener(() => seen.add(controller.textCopied.value!.status));
      await controller.copyTextFrom(Uint8List(1));
      expect(seen, [TextCopyStatus.reading, TextCopyStatus.notFound]);
    });

    test('reports a failure', () async {
      final (controller, service) = await run(null);
      expect(service.copiedTexts, isEmpty);
      expect(controller.textCopied.value!.status, TextCopyStatus.failed);
    });

    test('reads the text of an existing image item', () async {
      final service = _FakeService([_image()])..recognized = const RecognizedText([RecognizedLine('x', [])]);
      final controller = CaptureController(service, storeDir: dir);
      await controller.capture();
      await controller.copyText(controller.items.single);
      expect(service.copiedTexts, ['x']);
      expect(controller.items.single.text, 'x');

      // 두 번째부터는 다시 읽지 않는다.
      service.recognized = null;
      await controller.copyText(controller.items.single);
      expect(service.copiedTexts, ['x', 'x']);
      expect(controller.textCopied.value!.status, TextCopyStatus.copied);

      // 그림을 편집하면 글이 맞지 않을 수 있어 비운다.
      controller.applyEdit(1, const EditDocument(), Uint8List(1), width: 1, height: 1);
      expect(controller.items.single.text, isNull);
    });
  });

  test('recognized text is parsed from the native map', () {
    final parsed = RecognizedText.fromMap({
      'lines': [
        {
          'text': 'a b',
          'words': [
            {'text': 'a', 'x': 1, 'y': 2.5, 'width': 3.0, 'height': 4.0},
          ],
        },
      ],
    });
    expect(parsed.text, 'a b');
    expect(parsed.lines.single.words.single.rect, const Rect.fromLTWH(1, 2.5, 3, 4));
    expect(parsed.koreanMissing, isFalse);
  });
}
