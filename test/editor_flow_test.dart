import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/capture/recognized_text.dart';
import 'package:snapdock/dock/capture_thumb.dart';
import 'package:snapdock/dock/dock_view.dart';
import 'package:snapdock/editor/annotation.dart';
import 'package:snapdock/editor/editor_canvas.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/main.dart';
import 'package:snapdock/player/player_view.dart';
import 'package:snapdock/settings/capture_settings.dart';
import 'package:snapdock/theme/app_theme.dart';
import 'package:snapdock/tray/tray_controller.dart';
import 'package:snapdock/viewer/copied_text_view.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'gif_fixture.dart';
import 'video_playback_test.dart' show FakeVideoPlatform;

class _FakeService extends CaptureService {
  _FakeService(this.png);

  final Uint8List png;
  final copied = <Uint8List>[];
  final copiedFiles = <String>[];

  /// 주면 다음 캡처는 이 GIF 녹화다.
  String? gifPath;

  /// 주면 다음 캡처는 이 MP4 녹화다.
  String? videoPath;

  @override
  Future<CaptureResult?> captureRegion({required CaptureShape shape}) async {
    final recording = gifPath ?? videoPath;
    if (recording == null) {
      return CaptureResult(action: CaptureAction.edit, shape: CaptureShape.rect, png: png, width: 40, height: 20);
    }
    return CaptureResult(
      action: CaptureAction.copy,
      shape: CaptureShape.rect,
      kind: gifPath != null ? CaptureKind.gif : CaptureKind.video,
      png: png,
      width: 4,
      height: 2,
      durationMs: 1500,
      savedPath: recording,
    );
  }

  /// 영상에서 뽑아 달라고 한 장면들 (경로, 위치).
  final framesAsked = <(String, Duration)>[];

  /// false면 장면을 뽑지 못한다.
  bool framesWork = true;

  @override
  Future<VideoFrame?> frameAt(String path, Duration position) async {
    framesAsked.add((path, position));
    return framesWork ? VideoFrame(png: png, width: 640, height: 360) : null;
  }

  /// 그림에서 읽히는 글. null이면 인식이 실패한다.
  String? text;
  final copiedTexts = <String>[];

  @override
  Future<RecognizedText> recognizeText(Uint8List png) async =>
      RecognizedText([RecognizedLine(text ?? (throw StateError('ocr')), const [])]);

  @override
  Future<void> copyText(String text) async => copiedTexts.add(text);

  @override
  Future<void> copyFile(String path) async => copiedFiles.add(path);

  @override
  Future<void> copyImage(Uint8List png) async => copied.add(png);

  @override
  Future<bool> hasPermission() async => true;
}

/// 창 플러그인을 흉내 낸다. 보임 상태와 호출한 이름만 기억한다.
class _FakeWindow {
  bool visible = true;
  final calls = <String>[];

  void install(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('window_manager'), (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'show':
          visible = true;
        case 'hide':
          visible = false;
        case 'isVisible':
          return visible;
        case 'isMinimized':
          return false;
        case 'getBounds':
          return {'x': 100.0, 'y': 12.0, 'width': 400.0, 'height': 80.0};
      }
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('dev.leanflutter.plugins/screen_retriever'), (call) async => {
          'id': '1',
          'size': {'width': 1920.0, 'height': 1080.0},
          'visibleSize': {'width': 1920.0, 'height': 1040.0},
          'visiblePosition': {'dx': 0.0, 'dy': 0.0},
          'scaleFactor': 1.0,
        });
    messenger.setMockMethodCallHandler(const MethodChannel('art.zoomon.snapdock/capture'), (call) async => null);
  }
}

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 40, 20), Paint()..color = const Color(0xFF3366CC));
  final image = await recorder.endRecording().toImage(40, 20);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  late Directory dir;
  late _FakeWindow window;
  late _FakeService service;
  late CaptureController captures;
  late CaptureSettings settings;

  /// 파일 읽기·이미지 처리는 진짜 비동기라서, 화면이 바뀔 때까지 번갈아 돌린다.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  /// 알림이 사라지기 전에 멈추는 짧은 대기.
  Future<void> brief(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester tester, {required bool dock}) async {
    dir = Directory.systemTemp.createTempSync('snapdock_flow_test');
    SharedPreferences.setMockInitialValues({'dock_mode': dock});
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    window = _FakeWindow()..install(tester);
    await tester.runAsync(() async {
      service = _FakeService(await _png());
      settings = await CaptureSettings.load(service);
    });
    captures = CaptureController(service, storeDir: dir);
    addTearDown(() {
      dir.deleteSync(recursive: true);
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: HomeScreen(onAbout: () {}, captures: captures, captureSettings: settings),
    ));
  }

  for (final dock in [true, false]) {
    testWidgets('details shows the whole copied text and Esc goes back to the ${dock ? 'dock' : 'window'}', (tester) async {
      await start(tester, dock: dock);
      final text = List.generate(80, (i) => '줄 $i').join('\n');
      captures.textCopied.value = TextCopyNotice(TextCopyStatus.copied, text: text);
      await brief(tester);
      await tester.tap(find.text('자세히'));
      await settle(tester);

      expect(find.byType(CopiedTextView), findsOneWidget);
      expect(find.text(text), findsOneWidget);
      expect(find.byType(DockView), findsNothing);
      expect(captures.items, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(CopiedTextView), findsNothing);
      expect(find.byType(DockView), dock ? findsOneWidget : findsNothing);
      expect(settings.dockMode, dock);
    });
  }

  for (final dock in [true, false]) {
    testWidgets('read text stays with the picture in the ${dock ? 'dock' : 'window'} and can be viewed and copied again', (tester) async {
      await start(tester, dock: dock);
      await tester.runAsync(() async {
        service.text = '안녕\nHello';
        captures.addImage(service.png, width: 40, height: 20);
        await captures.copyText(captures.items.single);
      });
      await settle(tester);
      service
        ..text = null // 이제 다시 읽으면 실패한다
        ..copiedTexts.clear();

      if (!dock) {
        await tester.tap(find.byTooltip('읽은 글씨 복사'));
        await brief(tester);
        expect(service.copiedTexts, ['안녕\nHello']);
      }
      await tester.tap(find.text(dock ? 'T' : '안녕 Hello'));
      await settle(tester);
      expect(find.byType(CopiedTextView), findsOneWidget);
      service.copiedTexts.clear();
      await tester.tap(find.widgetWithText(OutlinedButton, '복사'));
      await brief(tester);
      expect(service.copiedTexts, ['안녕\nHello']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(DockView), dock ? findsOneWidget : findsNothing);
      expect(captures.items.single.text, '안녕\nHello');
    });
  }

  testWidgets('from the dock: edit, rotate, done copies and goes back to the dock', (tester) async {
    await start(tester, dock: true);
    unawaited(captures.capture());
    await settle(tester);

    expect(find.byType(EditorView), findsOneWidget);
    expect(WindowModeHooks.isDock!(), isFalse);
    expect(WindowModeHooks.isTemporaryWindow!(), isTrue);
    expect(settings.dockMode, isTrue, reason: 'the editor visit is not remembered');
    expect(service.copied, isEmpty);

    await tester.tap(find.byTooltip('오른쪽으로 회전'));
    await tester.pump();
    expect(find.text('20 × 40'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    expect(find.byType(EditorView), findsNothing);
    expect(find.byType(DockView), findsOneWidget);
    expect(captures.items.single.width, 20);
    expect(service.copied.length, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });

  testWidgets('from the list: cancel asks first and keeps the original', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);

    await tester.tap(find.byTooltip('좌우 반전'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('변경을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('버리기'));
    await settle(tester);

    expect(find.byType(EditorView), findsNothing);
    expect(find.byType(CaptureThumb), findsOneWidget);
    expect(captures.items.single.isEdited, isFalse);
    expect(service.copied, isEmpty);
    expect(window.calls, isNot(contains('setAlwaysOnTop')));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('from the tray: the window comes up and hides again afterwards', (tester) async {
    await start(tester, dock: false);
    window.visible = false;
    unawaited(captures.capture());
    await settle(tester);
    expect(find.byType(EditorView), findsOneWidget);
    expect(window.visible, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(window.visible, isFalse);
    expect(service.copied.length, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('draw with the mouse: shortcut, drag, restyle, Escape, done', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);
    expect(find.text('굵기'), findsNothing, reason: 'nothing to style with the select tool');

    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(find.text('채우기'), findsOneWidget);

    // 40×20 이미지는 늘리지 않고 캔버스 가운데에 놓인다. 가운데에서 끌면 원본의 가운데부터다.
    final center = tester.getCenter(find.byType(EditorCanvas));
    await tester.dragFrom(center, const Offset(10, 6), kind: PointerDeviceKind.mouse);
    await tester.pump();

    await tester.tap(find.byTooltip('파랑'));
    await tester.tap(find.text('굵게'));
    await tester.pump();

    // Esc 두 번은 선택과 도구를 놓을 뿐 편집기를 닫지 않는다.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(EditorView), findsOneWidget);
    expect(find.text('변경을 버릴까요?'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    final shape = captures.items.single.edit!.shapes.single;
    expect(shape.kind, ShapeKind.rect);
    expect(shape.points, const [Offset(20, 10), Offset(30, 16)]);
    expect(shape.style.width, StrokeSize.thick);
    expect(settings.editorStyle, shape.style);
    expect(service.copied.length, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });

  testWidgets('Add as copy keeps the original as it was and adds the edited result as a new item', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);
    final original = captures.items.single;

    await tester.tap(find.byTooltip('오른쪽으로 회전'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(EditorCanvas)));
    await tester.pump();

    await tester.tap(find.text('사본으로 추가'));
    await settle(tester);

    expect(find.byType(EditorView), findsNothing);
    expect(captures.items.length, 2);
    // 원본은 편집 전 그대로다.
    final kept = captures.items.last;
    expect(kept.id, original.id);
    expect(kept.isEdited, isFalse);
    expect([kept.width, kept.height], [40, 20]);
    expect(kept.path, original.path);
    // 새 항목은 맨 앞에 있고 돌린 크기이며 다시 고칠 정보 없이 결과만 가진다.
    final copy = captures.items.first;
    expect(copy.id, isNot(original.id));
    expect([copy.width, copy.height], [20, 40]);
    expect(copy.isEdited, isFalse);
    expect(File(copy.path).existsSync(), isTrue);
    expect(service.copied.length, 1, reason: 'copied to the clipboard like Done does');
    expect(find.byType(CaptureThumb), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });

  testWidgets('highlighter and number stickers: keys, size labels, placing and done', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);
    final center = tester.getCenter(find.byType(EditorCanvas));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.pump();
    expect(find.text('굵기'), findsOneWidget);
    expect(find.text('채우기'), findsNothing, reason: 'a highlighter has no fill');
    await tester.dragFrom(center - const Offset(15, 0), const Offset(30, 0), kind: PointerDeviceKind.mouse);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('크기'), findsOneWidget);
    expect(find.text('작게'), findsOneWidget);
    expect(find.text('굵게'), findsNothing);
    await tester.tapAt(center + const Offset(-60, 30));
    await tester.pump();
    await tester.tapAt(center + const Offset(60, 30));
    await tester.pump();
    expect(find.byTooltip('번호 (N)'), findsOneWidget);
    expect(find.byTooltip('형광펜 (H)'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    final shapes = captures.items.single.edit!.shapes;
    expect(shapes.map((s) => s.kind), [ShapeKind.highlighter, ShapeKind.number, ShapeKind.number]);
    expect(shapes.where((s) => s.kind == ShapeKind.number).map((s) => s.value), [1, 2]);
    expect(shapes.first.style.color, ShapeStyle.highlighter.color);
    expect(settings.highlighterStyle, ShapeStyle.highlighter);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });

  testWidgets('crop with the mouse, Enter applies, then resize and done', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(find.text('적용'), findsOneWidget);
    final center = tester.getCenter(find.byType(EditorCanvas));
    // 40×20 이미지의 가운데에서 끌어 오른쪽 아래 10×6을 고른다.
    await tester.dragFrom(center, const Offset(10, 6), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(find.text('10 × 6'), findsOneWidget, reason: 'the header shows the result size');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byType(EditorView), findsOneWidget, reason: 'Enter applies the crop, it does not finish');
    expect(find.text('적용'), findsNothing);

    await tester.tap(find.byTooltip('크기 조절'));
    await settle(tester);
    await tester.tap(find.text('200%'));
    await tester.tap(find.text('확인'));
    await settle(tester);
    expect(find.text('20 × 12'), findsOneWidget);

    await tester.tap(find.text('완료'));
    await settle(tester);
    final item = captures.items.single;
    expect([item.width, item.height], [20, 12]);
    expect(item.edit!.crop, const Rect.fromLTWH(20, 10, 10, 6));
    expect(service.copied.length, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });

  testWidgets('the crop buttons cancel and apply', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);
    final center = tester.getCenter(find.byType(EditorCanvas));

    await tester.tap(find.byTooltip('자르기 (C)'));
    await tester.pump();
    await tester.dragFrom(center, const Offset(10, 6), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, '취소'));
    await tester.pump();
    expect(find.text('40 × 20'), findsOneWidget);

    await tester.tap(find.byTooltip('자르기 (C)'));
    await tester.pump();
    await tester.dragFrom(center, const Offset(10, 6), kind: PointerDeviceKind.mouse);
    await tester.pump();
    // 영역을 고른 뒤에도 그림은 제자리라서, 방금 끝난 모서리를 다시 잡을 수 있다.
    expect(tester.getCenter(find.byType(EditorCanvas)), center);
    await tester.dragFrom(center + const Offset(10, 6), const Offset(4, 2), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.tap(find.text('적용'));
    await tester.pump();
    expect(find.text('14 × 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> captureGif(WidgetTester tester) async {
    service.gifPath = '${dir.path}${Platform.pathSeparator}rec.gif';
    File(service.gifPath!).writeAsBytesSync(sampleGif([0, 1, 2], [50, 50, 50]));
    unawaited(captures.capture());
    await settle(tester);
    expect(find.byType(PlayerView), findsNothing, reason: 'a recording does not open by itself');
  }

  testWidgets('a GIF opens in the player from the list and comes back', (tester) async {
    await start(tester, dock: false);
    await captureGif(tester);

    // 두 번 클릭: 첫 번째는 복사, 두 번째가 연다.
    await tester.tap(find.byType(CaptureThumb));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(CaptureThumb));
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);
    expect(find.byType(EditorView), findsNothing);

    await tester.tap(find.text('복사'));
    await tester.pump();
    expect(service.copiedFiles.length, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(PlayerView), findsNothing);
    expect(find.byType(CaptureThumb), findsOneWidget);
    expect(captures.items.single.isEdited, isFalse);
    expect(window.calls, isNot(contains('setAlwaysOnTop')));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a GIF opened from the dock goes back to the dock, and the dock can be called while playing', (tester) async {
    await start(tester, dock: true);
    await captureGif(tester);

    captures.requestOpen(captures.items.single);
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);
    expect(WindowModeHooks.isTemporaryWindow!(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(DockView), findsOneWidget);

    captures.requestOpen(captures.items.single);
    await settle(tester);
    final docking = WindowModeHooks.showAsDock!();
    await settle(tester);
    await docking;
    expect(find.byType(DockView), findsOneWidget);
    expect(settings.dockMode, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a GIF frame becomes a new image in the dock, without leaving the player', (tester) async {
    await start(tester, dock: false);
    await captureGif(tester);
    captures.requestOpen(captures.items.single);
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);

    await tester.tap(find.byTooltip('다음 프레임 (→)'));
    await settle(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.text('이 장면을 이미지로'));
    await brief(tester);

    expect(find.byType(PlayerView), findsOneWidget, reason: 'one can grab several frames in a row');
    expect(find.text('이미지로 추가했어요'), findsOneWidget);
    expect(captures.items.length, 2);
    final added = captures.items.first;
    expect(added.kind, CaptureKind.image);
    expect((added.width, added.height), (4, 2), reason: 'the size of the GIF');
    expect(File(added.path).readAsBytesSync().sublist(1, 4), 'PNG'.codeUnits);
    expect(captures.items.last.kind, CaptureKind.gif, reason: 'the GIF itself is untouched');
    expect(service.framesAsked, isEmpty, reason: 'a GIF needs no native help');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('an MP4 frame is asked from the native side at the paused position, and a failure says so', (tester) async {
    final video = FakeVideoPlatform();
    VideoPlayerPlatform.instance = video;
    addTearDown(video.events.close);
    await start(tester, dock: false);
    final path = service.videoPath = '${dir.path}${Platform.pathSeparator}rec.mp4';
    unawaited(captures.capture());
    await settle(tester);
    captures.requestOpen(captures.items.single);
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);

    await tester.tap(find.text('이 장면을 이미지로'));
    await brief(tester);
    expect(video.calls, contains('pause'), reason: 'the frame is the one it stopped on');
    expect(service.framesAsked.single.$1, path);
    expect(captures.items.length, 2);
    expect((captures.items.first.width, captures.items.first.height), (640, 360), reason: 'the size of the video, not of the window');
    expect(find.text('이미지로 추가했어요'), findsOneWidget);

    service.framesWork = false;
    await tester.tap(find.text('이 장면을 이미지로'));
    await brief(tester);
    expect(captures.items.length, 2);
    expect(find.text('이 장면을 뽑지 못했어요'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('an MP4 opens in the same player, and one the PC cannot play says so', (tester) async {
    final video = FakeVideoPlatform();
    VideoPlayerPlatform.instance = video;
    addTearDown(video.events.close);
    await start(tester, dock: false);
    service.videoPath = '${dir.path}${Platform.pathSeparator}rec.mp4';
    unawaited(captures.capture());
    await settle(tester);
    expect(find.byType(PlayerView), findsNothing);

    captures.requestOpen(captures.items.single);
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);
    expect(find.text('영상'), findsOneWidget);
    expect(find.text('640 × 360 · 0:03'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(tester);
    expect(video.calls, contains('pause'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(PlayerView), findsNothing);
    expect(video.calls, contains('dispose'));

    // 코덱이 없는 PC: 아무 일도 없는 것처럼 보이지 않게 알리고, 다른 항목은 계속 열린다.
    video.failToCreate = true;
    captures.requestOpen(captures.items.single);
    // 알림은 몇 초 뒤에 사라지므로 길게 기다리지 않는다.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(PlayerView), findsNothing);
    expect(find.text('열 수 없습니다. 이 PC에서 재생할 수 없는 파일일 수 있습니다.'), findsOneWidget);
    video.failToCreate = false;
    captures.requestOpen(captures.items.single);
    await settle(tester);
    expect(find.byType(PlayerView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('opening a picture while a GIF plays switches to the editor', (tester) async {
    await start(tester, dock: false);
    await captureGif(tester);
    captures.requestOpen(captures.items.single);
    await settle(tester);
    service.gifPath = null;
    unawaited(captures.capture());
    await settle(tester);
    expect(find.byType(EditorView), findsOneWidget);
    expect(find.byType(PlayerView), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('calling the dock while editing keeps the edit', (tester) async {
    await start(tester, dock: false);
    unawaited(captures.capture());
    await settle(tester);
    await tester.tap(find.byTooltip('오른쪽으로 회전'));
    await tester.pump();

    final docking = WindowModeHooks.showAsDock!();
    await settle(tester);
    await docking;

    expect(find.byType(DockView), findsOneWidget);
    expect(captures.items.single.isEdited, isTrue);
    expect(settings.dockMode, isTrue);
    expect(service.copied, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(CaptureController.deleteDelay);
  });
}
