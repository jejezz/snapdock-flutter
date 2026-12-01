import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/dock/capture_thumb.dart';
import 'package:snapdock/dock/dock_view.dart';
import 'package:snapdock/editor/editor_view.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/main.dart';
import 'package:snapdock/settings/capture_settings.dart';
import 'package:snapdock/theme/app_theme.dart';
import 'package:snapdock/tray/tray_controller.dart';

class _FakeService extends CaptureService {
  _FakeService(this.png);

  final Uint8List png;
  final copied = <Uint8List>[];

  @override
  Future<CaptureResult?> captureRegion({required CaptureShape shape}) async =>
      CaptureResult(action: CaptureAction.edit, shape: CaptureShape.rect, png: png, width: 40, height: 20);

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
