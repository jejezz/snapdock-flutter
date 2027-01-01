import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../editor/edit_document.dart';
import 'capture_service.dart';
import 'recognized_text.dart';

/// "이 항목을 복사했다"는 알림. 같은 항목을 연달아 복사해도 새 객체라서 다시 알린다.
class CopyNotice {
  CopyNotice(this.itemId);

  final int itemId;
}

/// "글자 복사"의 진행 상태와 결과.
enum TextCopyStatus {
  /// 읽는 중. 오래 걸릴 때만 알린다 (macOS는 처음 쓸 때 인식 모델을 준비하느라 몇 초 걸린다).
  reading,
  copied,
  notFound,

  /// Windows에 한국어 인식 구성 요소가 없다. 다른 언어로 읽은 글자가 있으면 복사는 했다.
  koreanMissing,
  failed,
}

/// 글자 복사의 알림. 같은 결과가 이어져도 새 객체라서 다시 알린다.
class TextCopyNotice {
  TextCopyNotice(this.status, {this.text = ''}) : preview = _shorten(text);

  final TextCopyStatus status;

  /// 복사한 글 전체([TextCopyStatus.copied]일 때). "자세히"가 보여 준다.
  final String text;

  /// [text]의 앞부분. 줄바꿈은 그대로다.
  final String preview;

  /// 화면에 보여 줄 만큼만 둔다. 넘치는 줄은 화면이 자른다.
  static const _maxPreview = 200;

  static String _shorten(String text) =>
      text.runes.length <= _maxPreview ? text : '${String.fromCharCodes(text.runes.take(_maxPreview))}…';

  /// 한 줄로 이은 [preview].
  String get previewLine => oneLine(preview);

  static String oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ');

  /// 보여 주는 시간. 복사한 글은 읽고 "자세히"를 누를 수 있게 더 오래 둔다. null이면 다음 알림이 올 때까지.
  Duration? get duration => switch (status) {
        TextCopyStatus.reading => null,
        TextCopyStatus.copied => const Duration(seconds: 6),
        _ => const Duration(milliseconds: 2500),
      };
}

/// 캡처 목록과 현재 모드를 들고 있다. 독과 홈 화면이 같은 것을 본다.
///
/// 항목의 내용은 [storeDir]에 파일로 두고 목록은 `index.json`에 적어서,
/// 앱을 다시 켜도 독이 그대로 돌아온다.
class CaptureController extends ChangeNotifier {
  CaptureController(this._service, {required this.storeDir});

  /// 보관하는 최대 개수. 넘치면 오래된 것부터 지운다.
  static const maxItems = 30;

  /// 지운 항목의 파일을 바로 지우지 않고 기다리는 시간. 다른 앱이 방금 끌어간 파일을 복사 중일 수 있다.
  static const deleteDelay = Duration(seconds: 15);

  final CaptureService _service;
  final Directory storeDir;

  final List<CaptureItem> _items = [];
  CaptureShape _shape = CaptureShape.rect;
  bool _busy = false;
  bool _permissionDenied = false;
  int _nextId = 1;
  Future<void> _writing = Future.value();

  /// 항목을 열어(편집기·플레이어) 달라는 요청을 받는 곳 (홈 화면).
  ValueChanged<CaptureItem>? onOpenRequested;

  /// 읽은 글 전체를 보여 달라는 요청을 받는 곳 (홈 화면).
  ValueChanged<String>? onTextRequested;

  /// 화면 밖에서 일어난 복사(편집 완료)를 썸네일의 체크로 알린다.
  final copied = ValueNotifier<CopyNotice?>(null);

  /// 이보다 오래 걸리면 "읽는 중"을 알린다.
  static const readingNoticeDelay = Duration(milliseconds: 400);

  /// 글자 복사의 상태. 독과 홈 화면이 보여 준다.
  final textCopied = ValueNotifier<TextCopyNotice?>(null);

  /// 최신 캡처가 앞에 온다.
  List<CaptureItem> get items => List.unmodifiable(_items);
  CaptureShape get shape => _shape;
  bool get busy => _busy;
  bool get permissionDenied => _permissionDenied;

  File get _indexFile => File('${storeDir.path}${Platform.pathSeparator}index.json');

  /// 저장해 둔 목록을 읽는다. 파일이 사라진 항목은 건너뛴다.
  Future<void> load() async {
    try {
      if (!await _indexFile.exists()) return;
      final json = jsonDecode(await _indexFile.readAsString()) as Map<String, Object?>;
      _nextId = json['nextId'] as int? ?? 1;
      final loaded = <CaptureItem>[];
      for (final raw in (json['items'] as List<Object?>? ?? const [])) {
        try {
          final item = CaptureItem.fromJson((raw! as Map).cast<String, Object?>());
          if (!File(item.path).existsSync() || !File(item.previewPath).existsSync()) continue;
          // 원본이 사라진 편집 항목은 지금 결과를 원본으로 삼는다.
          final original = item.original;
          loaded.add(original == null || File(original.path).existsSync() ? item : _withoutEdit(item, item.path, item.width, item.height, text: item.text));
        } catch (_) {
          // 깨진 항목은 건너뛴다.
        }
      }
      _items
        ..clear()
        ..addAll(loaded);
      notifyListeners();
    } catch (e) {
      debugPrint('Snapdock: could not read the capture index: $e');
    }
  }

  void setShape(CaptureShape shape) {
    if (_shape == shape) return;
    _shape = shape;
    notifyListeners();
  }

  Future<void> refreshPermission() async {
    final ok = await _service.hasPermission();
    if (_permissionDenied == !ok) return;
    _permissionDenied = !ok;
    notifyListeners();
  }

  Future<void> requestPermission() async {
    await _service.requestPermission();
    await refreshPermission();
  }

  Future<void> openSaveFolder(SaveFolder folder) => _service.openSaveFolder(folder);

  Future<void> openPermissionSettings() => _service.openPermissionSettings();

  /// 단축키나 단추에서 부른다. 이미 선택 중이면 무시한다.
  Future<void> capture() async {
    if (_busy) {
      // 녹화 중에 단축키를 한 번 더 누르면 일찍 끝낸다. 선택 중이면 네이티브가 무시한다.
      await _service.stopRecording();
      return;
    }
    _busy = true;
    notifyListeners();
    CaptureItem? toEdit;
    CaptureResult? toRead;
    try {
      final result = await _service.captureRegion(shape: _shape);
      if (_permissionDenied) _permissionDenied = false;
      if (result == null) return;
      // 화면 전체는 일회성 동작이라 다음 모드로 기억하지 않는다.
      if (result.shape != CaptureShape.screen) _shape = result.shape;
      if (result.action == CaptureAction.text) {
        toRead = result;
        return;
      }
      final item = _add(result);
      if (result.action == CaptureAction.edit && item.kind == CaptureKind.image) toEdit = item;
    } on CapturePermissionDenied {
      _permissionDenied = true;
      // 처음이면 시스템 권한 창이 뜬다. 이미 거부했다면 아무 일도 없으니 배너가 설정으로 안내한다.
      await _service.requestPermission();
    } on MissingPluginException {
      // 이 플랫폼의 네이티브 캡처가 아직 없다 (Windows 구현 전).
      debugPrint('Snapdock: native capture is not available on this platform yet');
    } finally {
      _busy = false;
      notifyListeners();
      if (toRead != null) unawaited(_captureText(toRead));
    }
    if (toEdit != null) requestOpen(toEdit);
  }

  /// 글자를 읽어 복사하고, 찾았으면 그림과 글을 한 항목으로 남긴다. 다시 볼 때 또 읽지 않아도 된다.
  Future<void> _captureText(CaptureResult result) async {
    final text = await copyTextFrom(result.png);
    if (text == null) return;
    _add(result, text: text);
    notifyListeners();
  }

  CaptureItem _add(CaptureResult result, {String? text}) {
    final id = _nextId++;
    storeDir.createSync(recursive: true);
    final String path;
    final String previewPath;
    if (result.kind == CaptureKind.image) {
      path = '${storeDir.path}${Platform.pathSeparator}$id.png';
      File(path).writeAsBytesSync(result.png);
      previewPath = path;
    } else {
      // 영상·GIF 파일은 네이티브가 작업 폴더(= storeDir)에 이미 써 두었다. PNG는 대표 프레임이다.
      path = result.savedPath!;
      previewPath = '${storeDir.path}${Platform.pathSeparator}$id.thumb.png';
      File(previewPath).writeAsBytesSync(result.png);
    }
    final item = CaptureItem(
        id: id,
        kind: result.kind,
        path: path,
        previewPath: previewPath,
        width: result.width,
        height: result.height,
        shape: result.shape,
        createdAt: DateTime.now(),
        duration: result.durationMs == null ? null : Duration(milliseconds: result.durationMs!),
        savedPath: result.kind == CaptureKind.image ? result.savedPath : null,
        text: text,
    );
    _items.insert(0, item);
    while (_items.length > maxItems) {
      _discard(_items.removeLast());
    }
    _persist();
    return item;
  }

  /// 메모리의 PNG를 새 항목으로 맨 앞에 넣는다 (편집 결과를 사본으로 남길 때). 원본 항목은 건드리지 않는다.
  CaptureItem addImage(Uint8List png, {required int width, required int height, CaptureShape shape = CaptureShape.rect}) {
    final item = _add(CaptureResult(action: CaptureAction.copy, shape: shape, png: png, width: width, height: height));
    notifyListeners();
    return item;
  }

  CaptureItem? itemById(int id) => _items.where((i) => i.id == id).firstOrNull;

  void requestOpen(CaptureItem item) => onOpenRequested?.call(item);

  void requestText(String text) => onTextRequested?.call(text);

  void announceCopied(int id) => copied.value = CopyNotice(id);

  /// 편집 결과 [png]를 항목의 내용으로 삼는다. 원본은 남겨 두어 다시 고치거나 되돌릴 수 있다.
  /// 사용자 폴더에 저장했던 파일은 건드리지 않는다. 항목이 이미 없으면 null.
  CaptureItem? applyEdit(int id, EditDocument document, Uint8List png, {required int width, required int height}) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return null;
    final old = _items[index];
    final revision = old.revision + 1;
    storeDir.createSync(recursive: true);
    final path = '${storeDir.path}${Platform.pathSeparator}$id.v$revision.png';
    File(path).writeAsBytesSync(png);
    final original = old.original ?? OriginalImage(path: old.path, width: old.width, height: old.height);
    final next = CaptureItem(
      id: id,
      kind: old.kind,
      path: path,
      previewPath: path,
      width: width,
      height: height,
      shape: old.shape,
      createdAt: old.createdAt,
      original: original,
      edit: document,
      revision: revision,
    );
    _items[index] = next;
    if (old.path != original.path) _deleteLater({old.path});
    _persist();
    notifyListeners();
    return next;
  }

  /// 편집을 버리고 원본으로 되돌린다. 항목이 이미 없으면 null.
  CaptureItem? revertEdit(int id) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return null;
    final old = _items[index];
    final original = old.original;
    if (original == null) return old;
    final next = _withoutEdit(old, original.path, original.width, original.height);
    _items[index] = next;
    _deleteLater({old.path});
    _persist();
    notifyListeners();
    return next;
  }

  static CaptureItem _withoutEdit(CaptureItem item, String path, int width, int height, {String? text}) => CaptureItem(
        id: item.id,
        kind: item.kind,
        path: path,
        previewPath: path,
        width: width,
        height: height,
        shape: item.shape,
        createdAt: item.createdAt,
        revision: item.revision,
        text: text,
      );

  /// 디버그 빌드 전용: README 데모에서 방금 캡처한 것처럼 PNG 한 장을 목록에 올린다.
  void addDemoImage(Uint8List png, {required int width, required int height, CaptureShape shape = CaptureShape.rect}) {
    assert(kDebugMode, 'addDemoImage is for debug builds');
    _add(CaptureResult(action: CaptureAction.copy, shape: shape, png: png, width: width, height: height));
    notifyListeners();
  }

  /// 항목을 만들지 않고 메모리의 PNG를 바로 복사·저장한다 (편집기).
  Future<void> copyPng(Uint8List png) => _service.copyImage(png);

  Future<String?> savePng(Uint8List png) => _service.saveImage(png);

  /// 영상 파일의 [position] 장면을 원본 크기로 뽑는다. 뽑지 못하면 null.
  Future<VideoFrame?> videoFrame(String path, Duration position) => _service.frameAt(path, position);

  /// [png]의 글자를 읽어 클립보드에 넣고 결과를 [textCopied]로 알린다. 글자가 없으면 클립보드는 그대로 둔다.
  /// 온전히 읽었으면 그 글을 돌려준다. 한국어 구성 요소가 없어 일부만 읽었을 수 있으면 null이다.
  Future<String?> copyTextFrom(Uint8List png) async {
    TextCopyStatus outcome;
    var copied = '';
    final slow = Timer(readingNoticeDelay, () => textCopied.value = TextCopyNotice(TextCopyStatus.reading));
    try {
      final recognized = await _service.recognizeText(png);
      final text = recognized.text;
      if (text.isNotEmpty) await _service.copyText(text);
      copied = text;
      outcome = recognized.koreanMissing
          ? TextCopyStatus.koreanMissing
          : text.isEmpty
              ? TextCopyStatus.notFound
              : TextCopyStatus.copied;
    } catch (e) {
      debugPrint('Snapdock: could not recognize text: $e');
      outcome = TextCopyStatus.failed;
    } finally {
      slow.cancel();
    }
    final complete = outcome == TextCopyStatus.copied;
    textCopied.value = TextCopyNotice(outcome, text: complete ? copied : '');
    return complete ? copied : null;
  }

  /// [png]의 글자와 위치를 읽는다 (편집기의 찾기).
  Future<RecognizedText> recognizeText(Uint8List png) => _service.recognizeText(png);

  /// 이미지 항목의 글자를 복사한다. 처음이면 읽어서 항목에 적어 두고, 다음부터는 적어 둔 글을 쓴다.
  Future<void> copyText(CaptureItem item) async {
    final known = item.text;
    if (known != null) {
      await copyPlainText(known);
      textCopied.value = TextCopyNotice(TextCopyStatus.copied, text: known);
      return;
    }
    final text = await copyTextFrom(await File(item.path).readAsBytes());
    if (text == null) return;
    // 읽는 동안 지웠거나 편집했으면 적지 않는다.
    final index = _items.indexWhere((i) => i.id == item.id && i.path == item.path);
    if (index < 0) return;
    _items[index] = _items[index].withText(text);
    _persist();
    notifyListeners();
  }

  Future<void> copyPlainText(String text) => _service.copyText(text);

  Future<void> copy(CaptureItem item) async {
    if (item.kind == CaptureKind.image) {
      await _service.copyImage(await File(item.path).readAsBytes());
    } else {
      await _service.copyFile(item.path);
    }
  }

  /// 사용자 폴더(사진/동영상)로 저장하고 그 경로를 돌려준다.
  Future<String?> save(CaptureItem item) async {
    if (item.kind == CaptureKind.image) {
      return _service.saveImage(await File(item.path).readAsBytes());
    }
    return _service.saveFile(item.path);
  }

  void remove(CaptureItem item) {
    // 편집하면 항목 객체가 바뀌므로 번호로 찾는다.
    final index = _items.indexWhere((i) => i.id == item.id);
    if (index < 0) return;
    _discard(_items.removeAt(index));
    _persist();
    notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.toList().forEach(_discard);
    _items.clear();
    _persist();
    notifyListeners();
  }

  void _discard(CaptureItem item) => _deleteLater({item.path, item.previewPath, ?item.original?.path});

  /// 파일을 잠시 뒤에 지운다 (방금 끌어간 파일을 다른 앱이 복사 중일 수 있다).
  void _deleteLater(Set<String> paths) {
    Timer(deleteDelay, () {
      for (final p in paths) {
        try {
          final file = File(p);
          if (file.existsSync() && file.parent.path == storeDir.path) file.deleteSync();
        } catch (_) {
          // 이미 없거나 쓸 수 없으면 넘어간다.
        }
      }
    });
  }

  /// 목록을 `index.json`에 쓴다. 쓰기는 차례대로 한다.
  void _persist() {
    final snapshot = jsonEncode({
      'version': 1,
      'nextId': _nextId,
      'items': [for (final i in _items) i.toJson()],
    });
    _writing = _writing.then((_) async {
      try {
        await storeDir.create(recursive: true);
        final tmp = File('${_indexFile.path}.tmp');
        await tmp.writeAsString(snapshot);
        await tmp.rename(_indexFile.path);
      } catch (e) {
        debugPrint('Snapdock: could not write the capture index: $e');
      }
    });
  }

  /// 테스트에서 쓰기가 끝나길 기다린다.
  @visibleForTesting
  Future<void> flush() => _writing;
}
