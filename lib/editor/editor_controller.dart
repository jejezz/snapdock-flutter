import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import 'edit_document.dart';
import 'edit_render.dart' as render;

/// 편집기 한 번의 상태: 원본 이미지, 지금 문서, 실행 취소 기록.
class EditorController extends ChangeNotifier {
  EditorController({required this.itemId, required this.source, EditDocument document = const EditDocument()})
      : initial = document,
        _document = document;

  /// 실행 취소로 돌아갈 수 있는 최대 단계.
  static const maxHistory = 50;

  final int itemId;

  /// 손대지 않은 원본. 이 컨트롤러가 소유한다.
  final ui.Image source;

  /// 편집기를 열 때의 문서.
  final EditDocument initial;

  EditDocument _document;
  final List<EditDocument> _undo = [];
  final List<EditDocument> _redo = [];

  /// [item]의 원본을 읽어 편집을 시작한다. 이미지가 아니거나 파일을 읽을 수 없으면 null.
  static Future<EditorController?> open(CaptureItem item) async {
    if (item.kind != CaptureKind.image) return null;
    try {
      final bytes = await File(item.original?.path ?? item.path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return EditorController(itemId: item.id, source: frame.image, document: item.edit ?? const EditDocument());
    } catch (e) {
      debugPrint('Snapdock: could not open the image for editing: $e');
      return null;
    }
  }

  EditDocument get document => _document;

  /// 결과 이미지의 크기(픽셀).
  ui.Size get outputSize => _document.transform.outputSize(ui.Size(source.width.toDouble(), source.height.toDouble()));

  bool get dirty => _document != initial;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void rotateLeft() => _transform((t) => t.rotatedLeft());
  void rotateRight() => _transform((t) => t.rotatedRight());
  void flipHorizontally() => _transform((t) => t.flippedHorizontally());
  void flipVertically() => _transform((t) => t.flippedVertically());

  /// 원본 그대로로 되돌린다. 실행 취소로 다시 가져올 수 있다.
  void revert() => _push(const EditDocument());

  void undo() {
    if (!canUndo) return;
    _redo.add(_document);
    _document = _undo.removeLast();
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    _undo.add(_document);
    _document = _redo.removeLast();
    notifyListeners();
  }

  void _transform(ImageTransform Function(ImageTransform) change) =>
      _push(_document.copyWith(transform: change(_document.transform)));

  void _push(EditDocument next) {
    if (next == _document) return;
    _undo.add(_document);
    if (_undo.length > maxHistory) _undo.removeAt(0);
    _redo.clear();
    _document = next;
    notifyListeners();
  }

  /// 지금 보이는 결과의 PNG. 파일을 거치지 않는다.
  Future<Uint8List> renderPng() => render.renderPng(source, _document);

  /// 지금 문서를 항목에 반영하고 바뀐 항목을 돌려준다. 그사이 항목이 지워졌으면 null.
  Future<CaptureItem?> commit(CaptureController captures) async {
    if (!dirty) return captures.itemById(itemId);
    final document = _document;
    final size = outputSize;
    if (document.isEmpty) return captures.revertEdit(itemId);
    final png = await render.renderPng(source, document);
    return captures.applyEdit(itemId, document, png, width: size.width.round(), height: size.height.round());
  }

  @override
  void dispose() {
    source.dispose();
    super.dispose();
  }
}
