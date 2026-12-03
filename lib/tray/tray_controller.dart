import 'dart:io';

import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../settings/capture_settings.dart';

/// 트레이 메뉴에 붙는 글자. 언어가 바뀌면 [TrayController.labels]를 갈아 끼운다.
class TrayLabels {
  const TrayLabels({
    required this.tooltip,
    required this.openWindow,
    required this.openDock,
    required this.capture,
    required this.hide,
    required this.quit,
  });

  final String tooltip;
  final String openWindow;
  final String openDock;
  final String capture;
  final String hide;
  final String quit;
}

/// 창을 독 모양이나 일반 창으로 바꾸는 일은 화면(HomeScreen)이 하고, 여기서는 부르기만 한다.
class WindowModeHooks {
  static Future<void> Function()? showAsDock;
  static Future<void> Function()? showAsWindow;

  /// 지금 독 모드인가.
  static bool Function()? isDock;

  /// 독에서 편집하려고 잠깐 일반 창이 된 상태인가. 이때의 창 위치는 기억하지 않는다.
  static bool Function()? isTemporaryWindow;
}

/// 트레이 아이콘, 닫을 때 숨기기, 숨은 상태에서의 독 전환을 맡는다.
class TrayController with TrayListener, WindowListener {
  TrayController({required this.settings, required this.labels, required this.onCapture});

  final CaptureSettings settings;
  final void Function() onCapture;
  TrayLabels labels;

  bool _active = false;

  static bool get isSupported => Platform.isWindows || Platform.isMacOS;

  /// 설정에 맞게 트레이 아이콘과 닫기 가로채기를 켜거나 끈다.
  Future<void> sync() async {
    if (!isSupported) return;
    final want = settings.hideInTray;
    if (want && !_active) {
      _active = true;
      trayManager.addListener(this);
      windowManager.addListener(this);
      await windowManager.setPreventClose(true);
      if (Platform.isWindows) {
        // macOS 템플릿과 같은 뷰파인더 모양. Windows는 색을 입혀 주지 않으므로 작업 표시줄 밝기에 맞는 쪽을 고른다.
        await trayManager.setIcon(
          await _windowsTaskbarIsLight() ? 'assets/icon/tray_icon_light.ico' : 'assets/icon/tray_icon.ico',
        );
      } else {
        // 단색 템플릿 이미지: 메뉴바의 라이트/다크에 맞춰 macOS가 색을 입힌다.
        await trayManager.setIcon('assets/icon/tray_icon_mac.png', isTemplate: true);
      }
    } else if (!want && _active) {
      _active = false;
      trayManager.removeListener(this);
      windowManager.removeListener(this);
      await windowManager.setPreventClose(false);
      await trayManager.destroy();
      return;
    }
    if (_active) await trayManager.setToolTip(labels.tooltip);
  }

  /// 작업 표시줄(시스템) 테마가 밝은가. 앱 테마(AppsUseLightTheme)와 따로 정해지는 값이다. 읽지 못하면 어두운 쪽(Windows 기본).
  static Future<bool> _windowsTaskbarIsLight() async {
    try {
      final r = await Process.run('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
        '/v',
        'SystemUsesLightTheme',
      ]);
      return RegExp(r'SystemUsesLightTheme\s+REG_DWORD\s+0x0*1\b').hasMatch(r.stdout as String);
    } catch (_) {
      return false;
    }
  }

  Future<void> hideWindow() async {
    await windowManager.setSkipTaskbar(true);
    await windowManager.hide();
  }

  Future<void> showWindow() async {
    await windowManager.setSkipTaskbar(false);
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> openAsDock() async {
    await WindowModeHooks.showAsDock?.call();
    await showWindow();
  }

  Future<void> openAsWindow() async {
    await WindowModeHooks.showAsWindow?.call();
    await showWindow();
  }

  /// 단축키용: 숨어 있으면 독으로 꺼내고, 보이면 독과 창을 번갈아 바꾼다.
  Future<void> toggleDock() async {
    if (!await windowManager.isVisible()) return openAsDock();
    if (WindowModeHooks.isDock?.call() ?? false) return openAsWindow();
    return openAsDock();
  }

  @override
  void onWindowClose() => hideWindow();

  @override
  void onTrayIconMouseDown() async {
    if (await windowManager.isVisible()) {
      await hideWindow();
    } else {
      await showWindow();
    }
  }

  @override
  void onTrayIconRightMouseDown() async {
    await trayManager.setContextMenu(
      Menu(items: [
        MenuItem(key: 'window', label: labels.openWindow),
        MenuItem(key: 'dock', label: labels.openDock),
        MenuItem(key: 'capture', label: labels.capture),
        MenuItem(key: 'hide', label: labels.hide),
        MenuItem.separator(),
        MenuItem(key: 'quit', label: labels.quit),
      ]),
    );
    await trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'window':
        await openAsWindow();
      case 'dock':
        await openAsDock();
      case 'capture':
        onCapture();
      case 'hide':
        await hideWindow();
      case 'quit':
        await quitApp();
    }
  }

  /// 앱을 끝낸다 (트레이 메뉴의 "종료", 업데이트 설치).
  ///
  /// Windows: windowManager.destroy() 로 엔진이 스스로 내려가게 두면 창이 멈춘 채 9–13초 남는다 (daylight-broom 측정).
  /// 트레이 아이콘을 먼저 걷고(안 그러면 유령 아이콘이 남는다) 프로세스를 바로 끝낸다. 전역 단축키는 프로세스가
  /// 끝나면 OS 가 풀어 준다. macOS 는 지금까지처럼 창을 닫아 끝낸다.
  static Future<void> quitApp() async {
    if (Platform.isWindows) {
      try {
        await trayManager.destroy();
      } finally {
        exit(0);
      }
    }
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }
}
