import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/editor/edit_document.dart';
import 'package:snapdock/editor/edit_render.dart';
import 'package:snapdock/editor/editor_controller.dart';

class _FakeService extends CaptureService {
  _FakeService(this.results);

  final List<CaptureResult> results;
  final copied = <Uint8List>[];

  @override
  Future<CaptureResult?> captureRegion({required CaptureShape shape}) async => results.removeAt(0);

  @override
  Future<void> copyImage(Uint8List png) async => copied.add(png);

  @override
  Future<bool> hasPermission() async => true;
}

// 3×2 이미지. 칸마다 다른 색이라 어디로 갔는지 알 수 있다. 마지막 칸은 투명하다.
const _width = 3, _height = 2;
const _colors = [0xFF0000FF, 0x00FF00FF, 0x0000FFFF, 0xFFFF00FF, 0x00FFFFFF, 0x00000000]; // RGBA

Future<Uint8List> _samplePng() async {
  final bytes = ByteData(_width * _height * 4);
  for (var i = 0; i < _colors.length; i++) {
    bytes.setUint32(i * 4, _colors[i]);
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes.buffer.asUint8List());
  final descriptor = ui.ImageDescriptor.raw(buffer, width: _width, height: _height, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final image = (await codec.getNextFrame()).image;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

Future<ui.Image> _decode(Uint8List png) async => (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;

/// 줄마다 RGBA 값의 목록.
Future<List<List<int>>> _pixels(Uint8List png) async {
  final image = await _decode(png);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return [
    for (var y = 0; y < image.height; y++) [for (var x = 0; x < image.width; x++) data.getUint32((y * image.width + x) * 4)],
  ];
}

CaptureResult _result(Uint8List png, {CaptureAction action = CaptureAction.copy}) =>
    CaptureResult(action: action, shape: CaptureShape.rect, png: png, width: _width, height: _height);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final [a, b, c, d, e, f] = _colors;

  group('rendering', () {
    Future<List<List<int>>> render(ImageTransform transform) async =>
        _pixels(await renderPng(await _decode(await _samplePng()), EditDocument(transform: transform)));

    const identity = ImageTransform.identity;

    test('the original is reproduced pixel for pixel, transparency included', () async {
      expect(await render(identity), [
        [a, b, c],
        [d, e, f],
      ]);
    });

    test('rotating and flipping move pixels where they appear on screen', () async {
      expect(await render(identity.rotatedRight()), [
        [d, a],
        [e, b],
        [f, c],
      ]);
      expect(await render(identity.rotatedLeft()), [
        [c, f],
        [b, e],
        [a, d],
      ]);
      expect(await render(identity.flippedHorizontally()), [
        [c, b, a],
        [f, e, d],
      ]);
      expect(await render(identity.flippedVertically()), [
        [d, e, f],
        [a, b, c],
      ]);
    });

    test('a flip after a rotation applies to what is on screen', () async {
      expect(await render(identity.rotatedRight().flippedHorizontally()), [
        [a, d],
        [b, e],
        [c, f],
      ]);
      expect(await render(identity.rotatedRight().flippedVertically()), [
        [f, c],
        [e, b],
        [d, a],
      ]);
    });
  });

  test('turning back to where it started is the identity', () {
    var t = ImageTransform.identity;
    for (var i = 0; i < 4; i++) {
      t = t.rotatedRight();
    }
    expect(t, ImageTransform.identity);
    expect(t.flippedHorizontally().flippedHorizontally(), ImageTransform.identity);
    expect(t.rotatedLeft().flippedVertically().flippedVertically().rotatedRight(), ImageTransform.identity);
  });

  group('controller', () {
    late Directory dir;
    final controllers = <CaptureController>[];
    setUp(() => dir = Directory.systemTemp.createTempSync('snapdock_edit_test'));
    tearDown(() async {
      // Windows는 쓰는 중인 파일이 있으면 폴더를 지우지 못한다.
      for (final c in controllers) {
        await c.flush();
      }
      controllers.clear();
      dir.deleteSync(recursive: true);
    });

    CaptureController open(_FakeService service) {
      final controller = CaptureController(service, storeDir: dir);
      controllers.add(controller);
      return controller;
    }

    Future<(CaptureController, _FakeService)> withOneCapture() async {
      final service = _FakeService([_result(await _samplePng())]);
      final controller = open(service);
      await controller.capture();
      return (controller, service);
    }

    test('the edit button asks for the editor and copies nothing', () async {
      final service = _FakeService([_result(await _samplePng(), action: CaptureAction.edit)]);
      final controller = open(service);
      final requested = <int>[];
      controller.onOpenRequested = (item) {
        expect(controller.busy, isFalse);
        requested.add(item.id);
      };
      await controller.capture();
      expect(requested, [1]);
      expect(service.copied, isEmpty);
    });

    test('committing keeps the original, writes a new file and survives a restart', () async {
      final (controller, _) = await withOneCapture();
      final before = controller.items.single;
      final editor = (await EditorController.open(before))!;
      editor.rotateRight();

      final after = (await editor.commit(controller))!;
      expect(after.id, before.id);
      expect([after.width, after.height], [_height, _width]);
      expect(after.path, isNot(before.path));
      expect(after.original!.path, before.path);
      expect(File(before.path).existsSync(), isTrue);
      expect((await _pixels(File(after.path).readAsBytesSync())).first, [d, a]);
      await controller.flush();

      final restarted = open(_FakeService([]));
      await restarted.load();
      final loaded = restarted.items.single;
      expect(loaded.edit, editor.document);
      expect(loaded.original!.width, _width);

      // 다시 열면 원본에서 시작해 같은 문서를 보여 준다. 변형이 두 번 쌓이지 않는다.
      final again = (await EditorController.open(loaded))!;
      expect(again.source.width, _width);
      expect(again.dirty, isFalse);
      again.rotateRight();
      final twice = (await again.commit(restarted))!;
      expect(twice.path, isNot(loaded.path));
      expect([twice.width, twice.height], [_width, _height]);
      expect(twice.original!.path, before.path);
    });

    test('reverting brings the original back', () async {
      final (controller, _) = await withOneCapture();
      final before = controller.items.single;
      final editor = (await EditorController.open(before))!..rotateLeft();
      await editor.commit(controller);

      final reverted = controller.revertEdit(before.id)!;
      expect(reverted.path, before.path);
      expect(reverted.isEdited, isFalse);
      expect([reverted.width, reverted.height], [_width, _height]);

      // 되돌린 뒤 다시 편집해도 옛 파일 이름을 다시 쓰지 않는다.
      final next = (await EditorController.open(reverted))!..rotateLeft();
      expect((await next.commit(controller))!.path, endsWith('1.v2.png'));
    });

    test('undo, redo and revert inside the editor', () async {
      final (controller, _) = await withOneCapture();
      final editor = (await EditorController.open(controller.items.single))!;
      editor
        ..rotateRight()
        ..flipHorizontally();
      final both = editor.document;
      editor.undo();
      expect(editor.document.transform, ImageTransform.identity.rotatedRight());
      editor.redo();
      expect(editor.document, both);
      editor.revert();
      expect(editor.document.isEmpty, isTrue);
      expect(editor.dirty, isFalse);
      editor.undo();
      expect(editor.document, both);
    });

    test('an untouched or removed item is left alone', () async {
      final (controller, _) = await withOneCapture();
      final item = controller.items.single;
      final untouched = (await EditorController.open(item))!;
      expect(await untouched.commit(controller), same(item));

      final editor = (await EditorController.open(item))!..rotateRight();
      controller.remove(item);
      expect(await editor.commit(controller), isNull);
      expect(controller.items, isEmpty);
    });

    test('adding an image puts a new item in front and leaves the others alone', () async {
      final (controller, _) = await withOneCapture();
      final before = controller.items.single;
      var notified = 0;
      controller.addListener(() => notified++);
      final added = controller.addImage(Uint8List.fromList([9, 9, 9]), width: 7, height: 5);
      expect(controller.items.map((i) => i.id), [added.id, before.id]);
      expect([added.width, added.height], [7, 5]);
      expect(File(added.path).readAsBytesSync(), [9, 9, 9]);
      expect(controller.items.last, same(before));
      expect(notified, 1);
      await controller.flush();
      final restarted = CaptureController(_FakeService([]), storeDir: dir);
      controllers.add(restarted);
      await restarted.load();
      expect(restarted.items.length, 2);
    });

    test('removing an edited item through a stale reference still removes it', () async {
      final (controller, _) = await withOneCapture();
      final stale = controller.items.single;
      final editor = (await EditorController.open(stale))!..rotateRight();
      await editor.commit(controller);
      controller.remove(stale);
      expect(controller.items, isEmpty);
    });
  });
}
