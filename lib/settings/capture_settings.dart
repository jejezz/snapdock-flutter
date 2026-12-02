import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../capture/capture_service.dart';
import '../editor/annotation.dart';
import 'launch_at_startup.dart';

/// 캡처 설정: 녹화 길이와 저장 위치. 바뀔 때마다 저장하고 네이티브에도 알린다.
class CaptureSettings extends ChangeNotifier {
  CaptureSettings._(this._prefs, this._service, this._workDir, this._maxSeconds, this._imageDir, this._videoDir);

  static const minSeconds = 3;
  static const maxSecondsLimit = 60;
  static const defaultSeconds = 10;

  static const _kSeconds = 'record_max_seconds';
  static const _kImageDir = 'image_folder';
  static const _kVideoDir = 'video_folder';
  static const _kDockMode = 'dock_mode';
  static const _kDockSize = 'dock_size';
  static const _kDockCollapsed = 'dock_collapsed';
  static const _kHideInTray = 'hide_in_tray';
  static const _kEmbedMetadata = 'embed_metadata';
  static const _kCopyOnDone = 'editor_copy_on_done';
  static const _kEditorStyle = 'editor_style';
  static const _kHighlighterStyle = 'editor_highlighter_style';
  static const _kEditorCustomColor = 'editor_custom_color';

  final SharedPreferences _prefs;
  final CaptureService _service;

  /// 로그인할 때 자동으로 시작하는 설정. 값은 OS가 가지고 있어서 여기에 저장하지 않는다.
  late final LaunchAtStartup launchAtStartup = LaunchAtStartup(_service);

  /// 네이티브가 녹화 파일을 쓰는 작업 폴더. 독이 보관하는 폴더와 같다.
  final String? _workDir;

  int _maxSeconds;
  String? _imageDir;
  String? _videoDir;

  /// 마지막으로 쓴 모드가 독이었는가. 켜면 독으로 시작한다.
  bool get dockMode => _prefs.getBool(_kDockMode) ?? false;

  /// 독 썸네일 크기의 순번(0 작게, 1 보통, 2 크게).
  int get dockSizeIndex => _prefs.getInt(_kDockSize) ?? 1;

  /// 독을 알약 모양으로 접어 두었는가.
  bool get dockCollapsed => _prefs.getBool(_kDockCollapsed) ?? false;

  /// 창을 닫으면 종료하지 않고 트레이로 숨기는가.
  bool get hideInTray => _prefs.getBool(_kHideInTray) ?? false;

  Future<void> setHideInTray(bool value) async {
    await _prefs.setBool(_kHideInTray, value);
    notifyListeners();
  }

  /// 스크린샷 PNG에 앱·시각·OS·캡처 종류를 적어 넣는가. 위치는 넣지 않는다.
  bool get embedMetadata => _prefs.getBool(_kEmbedMetadata) ?? false;

  Future<void> setEmbedMetadata(bool value) async {
    await _prefs.setBool(_kEmbedMetadata, value);
    await apply();
    notifyListeners();
  }

  /// 편집기에서 "완료"를 누르면 결과를 클립보드에도 복사하는가.
  bool get copyOnDone => _prefs.getBool(_kCopyOnDone) ?? true;

  Future<void> setCopyOnDone(bool value) async {
    await _prefs.setBool(_kCopyOnDone, value);
    notifyListeners();
  }

  /// 편집기에서 마지막으로 쓴 색·굵기·채우기.
  ShapeStyle get editorStyle {
    final raw = _prefs.getString(_kEditorStyle);
    if (raw == null) return const ShapeStyle();
    try {
      return ShapeStyle.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return const ShapeStyle();
    }
  }

  Future<void> setEditorStyle(ShapeStyle style) => _prefs.setString(_kEditorStyle, jsonEncode(style.toJson()));

  /// 형광펜은 색이 따로다 (노랑으로 시작).
  ShapeStyle get highlighterStyle {
    final raw = _prefs.getString(_kHighlighterStyle);
    if (raw == null) return ShapeStyle.highlighter;
    try {
      return ShapeStyle.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return ShapeStyle.highlighter;
    }
  }

  Future<void> setHighlighterStyle(ShapeStyle style) => _prefs.setString(_kHighlighterStyle, jsonEncode(style.toJson()));

  /// 편집기에서 직접 고른 색. 없으면 null.
  Color? get editorCustomColor {
    final value = _prefs.getInt(_kEditorCustomColor);
    return value == null ? null : Color(value);
  }

  Future<void> setEditorCustomColor(Color color) => _prefs.setInt(_kEditorCustomColor, color.toARGB32());

  Future<void> setDockCollapsed(bool value) => _prefs.setBool(_kDockCollapsed, value);

  Future<void> setDockMode(bool value) => _prefs.setBool(_kDockMode, value);

  Future<void> setDockSizeIndex(int index) => _prefs.setInt(_kDockSize, index);

  /// 녹화 최대 길이(초).
  int get maxSeconds => _maxSeconds;

  /// 이미지(PNG)와 GIF를 저장할 폴더. null이면 기본 위치.
  String? get imageDir => _imageDir;

  /// 영상(MP4)을 저장할 폴더. null이면 기본 위치.
  String? get videoDir => _videoDir;

  static Future<CaptureSettings> load(CaptureService service, {String? workDir}) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = CaptureSettings._(
      prefs,
      service,
      workDir,
      (prefs.getInt(_kSeconds) ?? defaultSeconds).clamp(minSeconds, maxSecondsLimit),
      _nonEmpty(prefs.getString(_kImageDir)),
      _nonEmpty(prefs.getString(_kVideoDir)),
    );
    await settings.apply();
    return settings;
  }

  static String? _nonEmpty(String? value) => (value == null || value.isEmpty) ? null : value;

  Future<void> setMaxSeconds(int seconds) async {
    final value = seconds.clamp(minSeconds, maxSecondsLimit);
    if (value == _maxSeconds) return;
    _maxSeconds = value;
    await _prefs.setInt(_kSeconds, value);
    await apply();
    notifyListeners();
  }

  /// null을 주면 기본 위치로 되돌린다.
  Future<void> setImageDir(String? dir) async {
    _imageDir = _nonEmpty(dir);
    await _persist(_kImageDir, _imageDir);
    await apply();
    notifyListeners();
  }

  Future<void> setVideoDir(String? dir) async {
    _videoDir = _nonEmpty(dir);
    await _persist(_kVideoDir, _videoDir);
    await apply();
    notifyListeners();
  }

  Future<void> _persist(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }

  /// 현재 값을 네이티브 캡처에 보낸다. 네이티브가 없는 플랫폼에서는 조용히 넘어간다.
  Future<void> apply() async {
    try {
      await _service.configure(maxSeconds: _maxSeconds, imageDir: _imageDir, videoDir: _videoDir, workDir: _workDir, embedMetadata: embedMetadata);
    } on MissingPluginException {
      debugPrint('Snapdock: native capture is not available on this platform yet');
    }
  }
}
