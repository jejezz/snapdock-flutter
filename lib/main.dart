// From jejezz/application-release-templates common/ @ conventions-v1.
//
// 새 앱의 시작점. 규약이 요구하는 연결을 한곳에 모았다:
//   창 크기(window_manager) · 추가 라이선스 · 설정 로드 · 라이트/다크 ·
//   언어 해석 · macOS 앱 메뉴 About · 앱 바 [테마 | 언어 | 정보] · 빈 상태.
// 기존 앱에는 통째로 덮어쓰지 말고 필요한 부분만 옮긴다.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'about/about_dialog.dart';
import 'about/app_menu_bar.dart';
import 'about/extra_licenses.dart';
import 'app_identity.dart';
import 'capture/capture_controller.dart';
import 'capture/capture_service.dart';
import 'capture/text_copy_message.dart';
import 'viewer/copied_text_view.dart';
import 'dock/capture_thumb.dart';
import 'dev/demo_hooks.dart';
import 'dev/demo_runner.dart';
import 'dock/dock_view.dart';
import 'dock/dock_window.dart';
import 'editor/edit_document.dart';
import 'editor/edit_render.dart';
import 'editor/editor_controller.dart';
import 'editor/editor_view.dart';
import 'player/gif_playback.dart';
import 'player/playback.dart';
import 'player/player_view.dart';
import 'player/video_playback.dart';
import 'window/app_bar_title.dart';
import 'window/title_bar_style.dart';
import 'window/window_placement.dart';
import 'l10n/app_localizations.dart';
import 'settings/app_settings.dart';
import 'settings/capture_settings.dart';
import 'settings/launch_at_startup.dart';
import 'settings/settings_dialog.dart';
import 'theme/app_icons.dart';
import 'theme/app_theme.dart';
import 'tray/tray_controller.dart';
import 'update/update_scope.dart';
import 'update/update_service.dart';
import 'viewer/viewer_content.dart';
import 'window/single_instance.dart';

final bool _isDesktop =
    Platform.isMacOS || Platform.isWindows || Platform.isLinux;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerExtraLicenses();

  final captureService = CaptureService();
  // 캡처한 파일과 목록(index.json)을 두는 곳. 앱을 다시 켜도 독이 그대로 돌아온다.
  final support = await getApplicationSupportDirectory();
  final storeDir = Directory('${support.path}${Platform.pathSeparator}captures');
  final captureSettings = await CaptureSettings.load(captureService, workDir: storeDir.path);
  final captures = CaptureController(captureService, storeDir: storeDir);
  await captures.load();

  final startHidden = args.contains(LaunchAtStartup.hiddenFlag) && captureSettings.hideInTray && TrayController.isSupported;

  Future<void> Function()? showWindow;
  if (_isDesktop) {
    await windowManager.ensureInitialized();
    await hotKeyManager.unregisterAll();
    showWindow = await _prepareWindow(captureSettings: captureSettings, captures: captures, startHidden: startHidden);
  }

  final settings = await AppSettings.load();
  // 데스크톱이 아니거나 UPDATE_SERVER 가 비어 있으면 null — 업데이트 확인 없음.
  // 독 모드에서 새 버전이 확인되면 알림 다이얼로그가 들어가도록 창을 먼저 펼친다.
  final updates = await UpdateService.create(
    onBeforeAvailableDialog: () async => WindowModeHooks.showAsWindow?.call(),
    // Windows 에서 설치하려고 끝낼 때도 트레이 메뉴의 "종료" 와 같은 빠른 종료를 쓴다. macOS 는 정식 종료를 그대로 쓴다.
    quitApp: Platform.isWindows ? TrayController.quitApp : null,
  );
  // UpdateScope 는 MaterialApp 위에 둔다 — 정보 창이 이것을 읽어 "업데이트 확인" 단추를 붙인다.
  unawaited(runDemoIfRequested(captureService, captures));
  runApp(
    UpdateScope(
      service: updates,
      child: App(settings: settings, updates: updates, captures: captures, captureSettings: captureSettings),
    ),
  );

  if (showWindow != null) {
    final show = showWindow;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(show()));
  }
}

/// 다음 프레임이 그려질 때까지 기다린다.
Future<void> _nextFrame() {
  final completer = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) => completer.complete());
  WidgetsBinding.instance.scheduleFrame();
  return completer.future;
}

/// ui-ux.md §5: 최소 크기는 960×600 이하 (1366×768 노트북).
/// Windows는 WindowPlacement가 일반 창의 크기·위치·최대화를 기억한다(window-placement.md).
/// 독 모드에서는 저장하지 않는다 — 독에서 나올 때 일반 창 크기로 돌아와야 하기 때문이다.
/// 배치가 끝나고 첫 프레임이 그려진 뒤에 show() 를 불러야 깜빡이지 않는다 (§5).
Future<Future<void> Function()> _prepareWindow({
  required CaptureSettings captureSettings,
  required CaptureController captures,
  required bool startHidden,
}) async {
  const windowSize = Size(960, 640);
  WindowPlacement? placement;
  if (WindowPlacement.enabled) {
    placement = WindowPlacement(
      await SharedPreferences.getInstance(),
      defaultSize: windowSize,
      isDocked: () =>
          (WindowModeHooks.isDock?.call() ?? captureSettings.dockMode) ||
          (WindowModeHooks.isTemporaryWindow?.call() ?? false),
    );
  }
  final options = WindowOptions(
    size: windowSize,
    minimumSize: const Size(960, 600),
    center: placement == null,
    title: AppIdentity.displayName,
  );
  final placed = Completer<void>();
  await windowManager.waitUntilReadyToShow(options, () async {
    // 마지막에 독으로 끝냈다면 독으로 시작한다 (커서가 있는 모니터의 위쪽 가운데).
    if (captureSettings.dockMode) {
      final size = DockSize.values[captureSettings.dockSizeIndex.clamp(0, DockSize.values.length - 1)];
      await DockWindow.enter(DockWindow.sizeFor(count: captures.items.length, size: size, collapsed: captureSettings.dockCollapsed));
    } else {
      await placement?.placeInitially();
    }
    placed.complete();
  });
  return () async {
    await placed.future;
    placement?.attach();
    // 로그인으로 시작했고 트레이 숨김이 켜져 있으면 창 없이 트레이에서만 시작한다.
    if (startHidden) {
      await windowManager.setSkipTaskbar(true);
      return;
    }
    await _nextFrame();
    await windowManager.show();
    await windowManager.focus();
  };
}

class App extends StatefulWidget {
  const App({super.key, required this.settings, this.updates, required this.captures, required this.captureSettings});

  final AppSettings settings;
  final CaptureController captures;
  final CaptureSettings captureSettings;
  final UpdateService? updates;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  CaptureController get _captures => widget.captures;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_syncTitleBar);
    DockWindow.onExited = _syncTitleBar;
    _syncTitleBar();
    widget.updates?.startAutomaticCheck(_navigatorKey);
    if (_isDesktop) {
      _registerCaptureHotkey();
      _tray = TrayController(
        settings: widget.captureSettings,
        labels: _trayLabels(),
        onCapture: _captures.capture,
      );
      widget.captureSettings.addListener(_syncTray);
      widget.settings.addListener(_syncTray);
      _registerDockHotkey();
      SingleInstance.listen();
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncTray());
    }
  }

  TrayController? _tray;

  TrayLabels _trayLabels() {
    final context = _navigatorKey.currentContext;
    final l10n = context == null ? lookupAppLocalizations(const Locale('en')) : AppLocalizations.of(context);
    return TrayLabels(
      tooltip: AppIdentity.displayName,
      openWindow: l10n.trayOpenWindow,
      openDock: l10n.trayOpenDock,
      capture: l10n.trayCapture,
      hide: l10n.trayHide,
      quit: l10n.trayQuit,
    );
  }

  void _syncTray() {
    final tray = _tray;
    if (tray == null) return;
    tray.labels = _trayLabels();
    tray.sync();
  }

  /// 전역 단축키 ⌥⇧D. 트레이에 숨어 있어도 독으로 꺼내고, 보이면 독과 창을 번갈아 바꾼다.
  Future<void> _registerDockHotkey() async {
    final hotKey = HotKey(
      key: PhysicalKeyboardKey.keyD,
      modifiers: [HotKeyModifier.alt, HotKeyModifier.shift],
      scope: HotKeyScope.system,
    );
    await _registerWithRetry(hotKey, () => _tray?.toggleDock());
  }

  /// 다른 프로세스(업데이트 직후의 옛 인스턴스 등)가 잠깐 단축키를 쥐고 있으면 등록이 실패한다.
  /// 조용히 죽지 않도록 몇 번 다시 시도하고, 끝내 안 되면 로그를 남긴다.
  Future<void> _registerWithRetry(HotKey hotKey, VoidCallback onDown) async {
    const attempts = 10;
    for (var i = 1; i <= attempts; i++) {
      try {
        await hotKeyManager.register(hotKey, keyDownHandler: (_) => onDown());
        return;
      } catch (e) {
        debugPrint('단축키 등록 실패 ($i/$attempts): ${hotKey.physicalKey.debugName} — $e');
        if (i == attempts) return;
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
      }
    }
  }

  /// 전역 단축키 ⌥⇧S. 다른 앱을 쓰는 중에도 캡처를 시작한다.
  Future<void> _registerCaptureHotkey() async {
    final hotKey = HotKey(
      key: PhysicalKeyboardKey.keyS,
      modifiers: [HotKeyModifier.alt, HotKeyModifier.shift],
      scope: HotKeyScope.system,
    );
    await _registerWithRetry(hotKey, _captures.capture);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncTitleBar);
    DockWindow.onExited = null;
    widget.settings.removeListener(_syncTray);
    widget.captureSettings.removeListener(_syncTray);
    WidgetsBinding.instance.removeObserver(this);
    _captures.dispose();
    super.dispose();
  }

  // 앱에서 다크를 골라도 OS가 라이트면 제목 표시줄은 밝게 남는다 (theming.md §4).
  @override
  void didChangePlatformBrightness() => _syncTitleBar();

  /// 제목 표시줄의 밝기(theming.md §4)와 색(title-bar.md)을 앱 테마에 맞춘다.
  void _syncTitleBar() {
    if (!_isDesktop || Platform.isLinux) return;
    final brightness = switch (widget.settings.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    windowManager.setBrightness(brightness);
    // 틀 없는 독 창에는 제목 표시줄이 없다. 독에서 나올 때 다시 불린다.
    if (DockWindow.docked ?? widget.captureSettings.dockMode) return;
    final palette = widget.settings.palette;
    applyTitleBarStyle(
      brightness == Brightness.dark ? AppTheme.dark(palette: palette) : AppTheme.light(palette: palette),
    );
  }

  void _showAbout() {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    final l10n = AppLocalizations.of(context);
    showAppAboutDialog(
      context,
      tagline: l10n.aboutTagline,
      description: l10n.aboutDescription,
      onCheckForUpdates: widget.updates == null
          ? null
          : () => widget.updates!.checkManually(context),
    );
  }

  void _checkForUpdates() {
    final context = _navigatorKey.currentContext;
    if (context != null) widget.updates?.checkManually(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      settings: widget.settings,
      child: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => MaterialApp(
          navigatorKey: _navigatorKey,
          title: AppIdentity.displayName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(palette: widget.settings.palette, dense: _isDesktop),
          darkTheme: AppTheme.dark(palette: widget.settings.palette, dense: _isDesktop),
          themeMode: widget.settings.themeMode,
          locale: widget.settings.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: AppSettings.resolveLocale,
          // 글자 크기는 MediaQuery.textScaler로 적용한다 (fonts.md §6).
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(widget.settings.textScale)),
            child: AppMenuBar(
              onAbout: _showAbout,
              onCheckForUpdates: widget.updates == null ? null : _checkForUpdates,
              child: child!,
            ),
          ),
          home: HomeScreen(onAbout: _showAbout, captures: _captures, captureSettings: widget.captureSettings),
        ),
      ),
    );
  }
}

/// 편집기나 플레이어를 한 번 연 것. 닫을 때 돌아갈 곳을 함께 기억한다.
class _ViewSession {
  const _ViewSession(this.content, {required this.fromDock, required this.fromHidden, required this.fromMinimized, this.dockPosition});

  final ViewerContent content;
  final bool fromDock;

  /// 트레이에 숨어 있었다.
  final bool fromHidden;
  final bool fromMinimized;

  /// 독이 있던 자리 ([DockWindow.savePosition]).
  final Offset? dockPosition;

  _ViewSession withContent(ViewerContent next) => _ViewSession(
        next,
        fromDock: fromDock,
        fromHidden: fromHidden,
        fromMinimized: fromMinimized,
        dockPosition: dockPosition,
      );
}

/// 홈 화면. 캡처 목록, 독, 편집기, 플레이어 가운데 하나를 같은 창에 보여 준다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onAbout, required this.captures, required this.captureSettings});

  final VoidCallback onAbout;
  final CaptureController captures;
  final CaptureSettings captureSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late bool _dock = widget.captureSettings.dockMode;
  late bool _collapsed = widget.captureSettings.dockCollapsed;
  late DockSize _dockSize = DockSize.values[widget.captureSettings.dockSizeIndex.clamp(0, DockSize.values.length - 1)];
  int _lastCount = 0;

  /// 편집기나 플레이어를 열어 놓았으면 그 내용. 이때 [_dock]은 늘 false다.
  _ViewSession? _session;

  /// 열거나 닫는 중. 겹쳐 부르는 것을 무시한다.
  bool _viewBusy = false;

  CaptureController get _captures => widget.captures;

  @override
  void initState() {
    super.initState();
    _lastCount = _captures.items.length;
    _captures.addListener(_onCapturesChanged);
    _captures.textCopied.addListener(_onTextCopied);
    _captures.onOpenRequested = (item) => unawaited(_open(item));
    _captures.onTextRequested = _showText;
    if (kDebugMode) {
      DemoHooks.cycleDockSize = _cycleDockSize;
      DemoHooks.toggleCollapsed = _toggleCollapsed;
    }
    WindowModeHooks.isDock = () => _dock;
    WindowModeHooks.isTemporaryWindow = () => _session?.fromDock ?? false;
    WindowModeHooks.showAsDock = () async {
      if (!_dock) await _enterDock();
    };
    WindowModeHooks.showAsWindow = () async {
      if (_dock) await _exitDock();
    };
    if (_isDesktop) _captures.refreshPermission();
  }

  @override
  void dispose() {
    _captures.removeListener(_onCapturesChanged);
    _captures.textCopied.removeListener(_onTextCopied);
    _captures.onOpenRequested = null;
    _captures.onTextRequested = null;
    _session?.content.dispose();
    DemoHooks.cycleDockSize = null;
    DemoHooks.toggleCollapsed = null;
    WindowModeHooks.isDock = null;
    WindowModeHooks.isTemporaryWindow = null;
    WindowModeHooks.showAsDock = null;
    WindowModeHooks.showAsWindow = null;
    super.dispose();
  }

  /// 글자 복사 결과를 알린다. 독일 때는 독이 직접 보여 준다.
  void _onTextCopied() {
    final notice = _captures.textCopied.value;
    if (notice == null || _dock && _session == null || !mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: TextCopySummary(notice: notice),
        action: notice.text.isEmpty
            ? null
            : SnackBarAction(label: AppLocalizations.of(context).textDetails, onPressed: () => _showText(notice.text)),
        persist: false, // 단추가 있어도 시간이 지나면 사라진다
        // 읽는 중 안내는 결과가 나와 바뀔 때까지 둔다.
        duration: notice.duration ?? const Duration(minutes: 1),
      ));
  }

  void _onCapturesChanged() {
    final count = _captures.items.length;
    if (_dock && !_collapsed && count != _lastCount) {
      DockWindow.resize(DockWindow.sizeFor(count: count, size: _dockSize));
    }
    _lastCount = count;
  }

  bool _transitioning = false;

  Size get _dockWindowSize => DockWindow.sizeFor(count: _captures.items.length, size: _dockSize, collapsed: _collapsed);

  /// 창 모양을 바꾸는 동안 Windows에서는 창을 투명하게 둔다. 안 그러면 중간 모습(독 크기 창에 펼친 화면,
  /// 큰 창에 독 화면)이 그대로 보여 깜박인다. 숨기면(hide/show) 다시 보일 때 옛 자리·옛 화면이 한 프레임
  /// 비치므로, 보이는 채로 투명하게 해서 새 화면이 그려진 뒤에 불투명하게 되돌린다.
  ///
  /// [change]는 창과 화면을 함께 바꾼다. 작아질 때는 화면을 먼저(독 화면은 큰 창에서도 안전), 커질 때는
  /// 창을 먼저 키운다 — 독 크기 창에 앱 바가 먼저 그려지면 가로 오버플로가 난다.
  Future<void> _transition(Future<void> Function() change, {bool focus = false}) async {
    if (_transitioning) return;
    _transitioning = true;
    final hide = Platform.isWindows;
    try {
      if (hide) await windowManager.setOpacity(0);
      if (!mounted) return;
      await change();
      if (hide) {
        // 투명한 창은 보이는 창이라 Flutter가 계속 그린다. 새 크기로 두 프레임이 그려지고 DWM이 합성할
        // 시간을 준 뒤에 불투명하게 되돌린다.
        for (var i = 0; i < 2; i++) {
          WidgetsBinding.instance.scheduleFrame();
          await WidgetsBinding.instance.endOfFrame
              .timeout(const Duration(milliseconds: 400), onTimeout: () {});
        }
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    } finally {
      // 숨은 채로 남으면 앱을 쓸 수 없으니 어떤 경우에도 다시 보여 준다.
      if (hide) await windowManager.setOpacity(1);
      if (focus) await windowManager.focus();
      _transitioning = false;
    }
  }

  Future<void> _enterDock({DockAnchor anchor = DockAnchor.topCenter}) async {
    // 편집이나 재생 중에 독을 부르면 편집한 것을 반영하고 독으로 간다.
    if (_session != null) return _close(apply: true, toDock: true);
    if (_dock) return;
    await _transition(() async {
      widget.captureSettings.setDockMode(true);
      setState(() => _dock = true);
      await DockWindow.enter(_dockWindowSize, anchor: anchor);
    });
  }

  Future<void> _exitDock() async {
    if (!_dock) return;
    await _transition(() async {
      widget.captureSettings.setDockMode(false);
      await DockWindow.exit();
      if (mounted) setState(() => _dock = false);
    }, focus: Platform.isWindows);
  }

  /// 항목에 맞는 것을 읽어 온다: 사진은 편집기, GIF와 영상은 플레이어. 열 수 없으면 null.
  Future<ViewerContent?> _load(CaptureItem item) {
    final settings = widget.captureSettings;
    return switch (item.kind) {
      CaptureKind.image => EditorController.open(
          item,
          style: settings.editorStyle,
          customColor: settings.editorCustomColor,
          highlighterStyle: settings.highlighterStyle,
          onStyleChanged: settings.setEditorStyle,
          onHighlighterStyleChanged: settings.setHighlighterStyle,
          onCustomColorChanged: settings.setEditorCustomColor,
        ),
      CaptureKind.gif => GifPlayback.open(item),
      CaptureKind.video => VideoPlayback.open(item),
    };
  }

  /// 편집기나 플레이어를 연다. 독이나 트레이에서 왔다면 창을 일반 크기로 바꾸고, 닫을 때 되돌린다.
  /// 잠깐 바뀐 모드는 설정에 저장하지 않는다.
  Future<void> _open(CaptureItem item) async {
    if (_session?.content.itemId == item.id) return;
    await _openContent(() => _load(item));
  }

  /// 방금 복사한 글 전체를 보여 준다. 여닫는 방식은 [_open]과 같다.
  Future<void> _showText(String text) => _openContent(() async => CopiedTextContent(text));

  Future<void> _openContent(Future<ViewerContent?> Function() load) async {
    if (_viewBusy || _transitioning) return;
    _viewBusy = true;
    try {
      // 그림을 먼저 읽어 두어야 빈 화면이 비치지 않는다.
      final content = await load();
      if (content == null) {
        // 독은 창이 작아서 알림을 띄울 자리가 없다.
        if (mounted && !_dock) {
          ScaffoldMessenger.maybeOf(context)
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).playerOpenFailed)));
        }
        return;
      }
      if (!mounted) return content.dispose();

      final current = _session;
      if (current != null) {
        // 다른 항목을 열면 지금 것을 반영하고 바꾼다. 돌아갈 곳은 그대로다.
        await current.content.commit(_captures);
        if (!mounted) return content.dispose();
        setState(() => _session = current.withContent(content));
        _disposeLater(current.content);
        await windowManager.setSkipTaskbar(false);
        await windowManager.show();
        await windowManager.focus();
        return;
      }

      final minimized = await windowManager.isMinimized();
      final hidden = !await windowManager.isVisible();
      final fromDock = _dock;
      final session = _ViewSession(
        content,
        fromDock: fromDock,
        fromHidden: hidden,
        fromMinimized: minimized,
        dockPosition: fromDock ? await DockWindow.savePosition() : null,
      );
      Future<void> change() async {
        if (fromDock) await DockWindow.exit();
        if (!mounted) return;
        setState(() {
          _dock = false;
          _session = session;
        });
        if (hidden) await windowManager.setSkipTaskbar(false);
        if (minimized) await windowManager.restore();
        await windowManager.show();
      }

      if (fromDock || hidden || minimized) {
        await _transition(change, focus: true);
      } else {
        await change();
        await windowManager.focus();
      }
      if (_session != session) content.dispose();
    } finally {
      _viewBusy = false;
    }
  }

  /// 편집기·플레이어를 닫고 들어오기 전 상태로 돌아간다. [toDock]이면 어디서 왔든 독으로 간다.
  Future<void> _close({required bool apply, bool toDock = false, bool copy = false}) async {
    final session = _session;
    if (session == null || _viewBusy || _transitioning) return;
    _viewBusy = true;
    try {
      final content = session.content;
      CaptureItem? item;
      if (apply) item = await content.commit(_captures);
      if (copy) {
        if (item != null) {
          await _captures.copy(item);
        } else if (content is EditorController) {
          await _captures.copyPng(await content.renderPng());
        }
      }
      if (!mounted) return;

      final dock = toDock || session.fromDock;
      Future<void> change() async {
        if (!toDock && session.fromHidden) {
          // 먼저 숨기고 보이지 않는 동안 모양을 되돌린다.
          await windowManager.hide();
          await windowManager.setSkipTaskbar(true);
        } else if (!toDock && session.fromMinimized) {
          await windowManager.minimize();
        }
        if (!mounted) return;
        setState(() {
          _session = null;
          _dock = dock;
        });
        if (!dock) return;
        await DockWindow.enter(_dockWindowSize);
        final position = session.dockPosition;
        if (position != null) await DockWindow.restorePosition(position, _dockWindowSize);
      }

      if (toDock) widget.captureSettings.setDockMode(true);
      if (dock) {
        await _transition(change);
      } else {
        await change();
      }
      final copiedId = copy ? item?.id : null;
      // 돌아간 화면의 썸네일이 생긴 다음에 체크를 띄운다.
      if (copiedId != null) WidgetsBinding.instance.addPostFrameCallback((_) => _captures.announceCopied(copiedId));
      _disposeLater(content);
    } finally {
      _viewBusy = false;
    }
  }

  /// 재생 중인 GIF·영상의 지금 장면을 새 이미지 항목으로 독에 더한다. 뽑지 못하면 false.
  Future<bool> _addFrame(Playback playback) async {
    final frame = await playback.currentFrame(_captures);
    if (frame == null || !mounted) return false;
    _captures.addImage(frame.png, width: frame.width, height: frame.height);
    return true;
  }

  /// 편집한 결과를 새 항목으로 더하고 닫는다. 원본 항목은 편집 전 그대로 남고, 설정에 따라 클립보드에도 복사한다.
  Future<void> _addCopy() async {
    final session = _session;
    final editor = session?.content;
    if (session == null || editor is! EditorController || _viewBusy || _transitioning) return;
    editor.commitText();
    editor.applyCrop();
    final png = await editor.renderPng();
    final size = editor.outputSize;
    final copy = _captures.addImage(
      png,
      width: size.width.round(),
      height: size.height.round(),
      shape: _captures.itemById(editor.itemId)?.shape ?? CaptureShape.rect,
    );
    final copyToClipboard = widget.captureSettings.copyOnDone;
    if (copyToClipboard) await _captures.copyPng(png);
    await _close(apply: false);
    // 돌아간 화면에 새 썸네일이 생긴 다음에 체크를 띄운다.
    if (copyToClipboard) WidgetsBinding.instance.addPostFrameCallback((_) => _captures.announceCopied(copy.id));
  }

  /// 화면에서 완전히 내려간 다음 프레임에 이미지를 놓아준다.
  void _disposeLater(ViewerContent content) {
    WidgetsBinding.instance.addPostFrameCallback((_) => content.dispose());
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 독을 알약으로 접거나 다시 펼친다.
  void _toggleCollapsed() {
    setState(() => _collapsed = !_collapsed);
    widget.captureSettings.setDockCollapsed(_collapsed);
    DockWindow.resize(
      DockWindow.sizeFor(count: _captures.items.length, size: _dockSize, collapsed: _collapsed),
    );
  }

  void _cycleDockSize() {
    setState(() => _dockSize = _dockSize.next);
    widget.captureSettings.setDockSizeIndex(_dockSize.index);
    DockWindow.resize(
      DockWindow.sizeFor(count: _captures.items.length, size: _dockSize, collapsed: _collapsed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session != null) {
      return switch (session.content) {
        final EditorController editor => EditorView(
            key: ObjectKey(editor),
            editor: editor,
            onDone: () => _close(apply: true, copy: widget.captureSettings.copyOnDone),
            onCancel: () => _close(apply: false),
            onCopy: () async => _captures.copyPng(await editor.renderPng()),
            onSave: () async => await _captures.savePng(await editor.renderPng()) != null,
            onAddCopy: _addCopy,
            onRecognize: () async => _captures.recognizeText(await renderPng(editor.source, const EditDocument())),
          ),
        final Playback playback => PlayerView(
            key: ObjectKey(playback),
            playback: playback,
            onClose: () => _close(apply: false),
            onCopy: () => _captures.copy(playback.item),
            onSave: () async => await _captures.save(playback.item) != null,
            onFrameToImage: () => _addFrame(playback),
          ),
        final CopiedTextContent copied => CopiedTextView(
            key: ObjectKey(copied),
            text: copied.text,
            onCopy: () => _captures.copyPlainText(copied.text),
            onClose: () => _close(apply: false),
          ),
        final other => throw StateError('unknown viewer content: $other'),
      };
    }
    if (_dock) {
      return DockView(
        controller: _captures,
        size: _dockSize,
        onSizeChanged: _cycleDockSize,
        onExpand: _exitDock,
        collapsed: _collapsed,
        onToggleCollapsed: _toggleCollapsed,
      );
    }
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitle(),
        actions: [
          IconButton(
            tooltip: l10n.dockShrinkTooltip,
            icon: const AppIcon(AppIcons.shrink),
            onPressed: _enterDock,
          ),
          PopupMenuButton<SaveFolder>(
            tooltip: l10n.openFolderTooltip,
            icon: const AppIcon(AppIcons.folderOpen),
            onSelected: _captures.openSaveFolder,
            itemBuilder: (_) => [
              PopupMenuItem(value: SaveFolder.pictures, child: Text(l10n.openPicturesFolder)),
              PopupMenuItem(value: SaveFolder.movies, child: Text(l10n.openMoviesFolder)),
            ],
          ),
          IconButton(
            tooltip: l10n.settingsTooltip,
            icon: const AppIcon(AppIcons.settings),
            onPressed: () => showCaptureSettingsDialog(context, widget.captureSettings),
          ),
          IconButton(
            tooltip: l10n.aboutTooltip,
            icon: const AppIcon(AppIcons.info),
            onPressed: widget.onAbout,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: ListenableBuilder(
        listenable: _captures,
        builder: (context, _) => Column(
          children: [
            if (_captures.permissionDenied)
              _PermissionBanner(controller: _captures),
            Expanded(
              child: _captures.items.isEmpty
                  ? _EmptyState(controller: _captures, onShrink: _enterDock)
                  : _CaptureGrid(controller: _captures),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            AppIcon(AppIcons.permission, color: scheme.onErrorContainer),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.capturePermissionTitle,
                    style: TextStyle(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l10n.capturePermissionBody,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: controller.openPermissionSettings,
              child: Text(l10n.capturePermissionOpen),
            ),
          ],
        ),
      ),
    );
  }
}

/// 모양(사각형/원형)을 고르고 캡처를 시작하는 줄. 목록이 비어 있어도 있어도 같은 모양이다.
class _CaptureBar extends StatelessWidget {
  const _CaptureBar({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SegmentedButton<CaptureShape>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: CaptureShape.rect,
              icon: const AppIcon(AppIcons.shapeRect),
              tooltip: l10n.shapeRect,
            ),
            ButtonSegment(
              value: CaptureShape.circle,
              icon: const AppIcon(AppIcons.shapeEllipse),
              tooltip: l10n.shapeCircle,
            ),
            ButtonSegment(
              value: CaptureShape.window,
              icon: const AppIcon(AppIcons.shapeWindow),
              tooltip: l10n.shapeWindow,
            ),
          ],
          selected: {
            controller.shape == CaptureShape.screen
                ? CaptureShape.rect
                : controller.shape,
          },
          onSelectionChanged: (s) => controller.setShape(s.first),
        ),
        const SizedBox(width: AppSpacing.md),
        FilledButton(
          onPressed: controller.busy ? null : controller.capture,
          child: Text(l10n.homeEmptyAction),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          l10n.captureHotkeyHint(captureShortcutLabel),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.controller, required this.onShrink});

  final CaptureController controller;

  /// 독 모드로 줄인다.
  final VoidCallback onShrink;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AppIdentity.iconAsset, width: 48, height: 48),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.homeEmptyTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          _CaptureBar(controller: controller),
          const SizedBox(height: AppSpacing.xxl),
          _DockIntro(onShrink: onShrink),
        ],
      ),
    );
  }
}

/// 캡처가 없을 때 독 모드를 소개한다. 독 모드가 이 앱에서 가장 쓸모 있는 쓰임이다.
class _DockIntro extends StatelessWidget {
  const _DockIntro({required this.onShrink});

  final VoidCallback onShrink;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.homeDockIntro,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: onShrink,
                icon: const AppIcon(AppIcons.shrink),
                label: Text(l10n.dockShrinkTooltip),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 목록을 비우기 전에 한 번 묻는다. 지워지는 것은 독의 항목뿐이고 사용자 폴더에 저장한 파일은 그대로다.
Future<void> _confirmClearAll(BuildContext context, CaptureController controller) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.clearAllTitle),
      content: Text(l10n.clearAllBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.commonCancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.clearAllConfirm),
        ),
      ],
    ),
  );
  if (confirmed == true) controller.clear();
}

class _CaptureGrid extends StatelessWidget {
  const _CaptureGrid({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              _CaptureBar(controller: controller),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _confirmClearAll(context, controller),
                icon: const AppIcon(AppIcons.clearAll),
                label: Text(AppLocalizations.of(context).clearAllButton),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final item in controller.items)
                    CaptureEntrance(
                      key: ValueKey(item.id),
                      item: item,
                      child: CaptureThumb(
                        controller: controller,
                        item: item,
                        width: 180,
                        showOpenButton: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
