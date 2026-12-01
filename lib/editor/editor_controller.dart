import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import 'annotation.dart';
import 'edit_document.dart';
import 'edit_render.dart' as render;

/// 편집 도구. [select] 말고는 같은 이름의 도형을 그린다.
enum EditTool {
  select(null),
  rect(ShapeKind.rect),
  ellipse(ShapeKind.ellipse),
  arrow(ShapeKind.arrow),
  line(ShapeKind.line),
  pen(ShapeKind.pen);

  const EditTool(this.shape);
  final ShapeKind? shape;
}

/// 마우스를 올린 곳에서 누르면 일어날 일.
sealed class PointerTarget {
  const PointerTarget();
}

/// 고른 도형의 앵커 [index]를 끈다.
class HandleTarget extends PointerTarget {
  const HandleTarget(this.index);
  final int index;
}

/// 도형을 옮긴다.
class MoveTarget extends PointerTarget {
  const MoveTarget();
}

/// 새 도형을 그린다.
class DrawTarget extends PointerTarget {
  const DrawTarget();
}

class NoTarget extends PointerTarget {
  const NoTarget();
}

enum _DragType { create, move, resize }

class _Drag {
  _Drag(this.type, this.start, {required this.shape, this.index, this.handle = 0, this.under});

  final _DragType type;
  final ui.Offset start;

  /// 끌기 시작할 때의 도형 (새로 그리는 중이면 지금까지의 모양).
  Annotation shape;

  /// 고치는 도형의 순번. 새로 그릴 때는 null.
  final int? index;
  final int handle;

  /// 그리기 도구로 누른 자리에 이미 있던 도형. 끌지 않고 떼면 그것을 고른다.
  final int? under;

  /// 손이 떨린 정도를 넘어 실제로 끌었는가.
  bool moved = false;
}

/// 편집기 한 번의 상태: 원본 이미지, 지금 문서, 고른 도구와 도형, 실행 취소 기록.
///
/// 마우스 입력([pointerDown] 등)의 좌표는 모두 **원본 이미지**의 픽셀이다.
class EditorController extends ChangeNotifier {
  EditorController({
    required this.itemId,
    required this.source,
    EditDocument document = const EditDocument(),
    this._style = const ShapeStyle(),
    this._customColor,
    this.onStyleChanged,
    this.onCustomColorChanged,
  })  : initial = document,
        _document = document;

  /// 실행 취소로 돌아갈 수 있는 최대 단계.
  static const maxHistory = 50;

  final int itemId;

  /// 손대지 않은 원본. 이 컨트롤러가 소유한다.
  final ui.Image source;

  /// 편집기를 열 때의 문서.
  final EditDocument initial;

  /// 색·굵기·채우기를 바꿀 때마다 알린다 (다음에도 같은 모양으로 시작하려고).
  final ValueChanged<ShapeStyle>? onStyleChanged;
  final ValueChanged<ui.Color>? onCustomColorChanged;

  EditDocument _document;
  final List<EditDocument> _undo = [];
  final List<EditDocument> _redo = [];

  EditTool _tool = EditTool.select;
  ShapeStyle _style;
  ui.Color? _customColor;
  int? _selected;
  _Drag? _drag;

  /// [item]의 원본을 읽어 편집을 시작한다. 이미지가 아니거나 파일을 읽을 수 없으면 null.
  static Future<EditorController?> open(
    CaptureItem item, {
    ShapeStyle style = const ShapeStyle(),
    ui.Color? customColor,
    ValueChanged<ShapeStyle>? onStyleChanged,
    ValueChanged<ui.Color>? onCustomColorChanged,
  }) async {
    if (item.kind != CaptureKind.image) return null;
    try {
      final bytes = await File(item.original?.path ?? item.path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return EditorController(
        itemId: item.id,
        source: frame.image,
        document: item.edit ?? const EditDocument(),
        style: style,
        customColor: customColor,
        onStyleChanged: onStyleChanged,
        onCustomColorChanged: onCustomColorChanged,
      );
    } catch (e) {
      debugPrint('Snapdock: could not open the image for editing: $e');
      return null;
    }
  }

  /// 확정한 문서. 끄는 중인 모양은 아직 들어 있지 않다.
  EditDocument get document => _document;

  /// 화면에 보여 줄 문서: 끄는 중이면 그 모양까지.
  EditDocument get preview {
    final drag = _drag;
    if (drag == null || !drag.moved) return _document;
    final shapes = [..._document.shapes];
    final shape = _dragged ?? drag.shape;
    final index = drag.index;
    if (index == null) {
      shapes.add(shape);
    } else {
      shapes[index] = shape;
    }
    return _document.copyWith(shapes: shapes);
  }

  /// 끄는 중인 도형의 지금 모양.
  Annotation? _dragged;

  EditTool get tool => _tool;

  /// 앞으로 그릴 도형의 색·굵기·채우기.
  ShapeStyle get style => _style;
  ui.Color? get customColor => _customColor;

  int? get selectedIndex => _selected;

  /// 고른 도형 (끄는 중이면 지금 모양).
  Annotation? get selected {
    final index = _selected;
    final shapes = preview.shapes;
    return index == null || index >= shapes.length ? null : shapes[index];
  }

  /// 속성 막대가 보여 줄 대상: 고른 도형이 있으면 그것, 아니면 그리기 도구. 둘 다 없으면 null.
  ShapeKind? get activeKind => selected?.kind ?? _tool.shape;
  ShapeStyle get activeStyle => selected?.style ?? _style;

  ui.Size get sourceSize => ui.Size(source.width.toDouble(), source.height.toDouble());

  /// 결과 이미지의 크기(픽셀).
  ui.Size get outputSize => _document.transform.outputSize(sourceSize);

  bool get dirty => _document != initial;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void rotateLeft() => _transform((t) => t.rotatedLeft());
  void rotateRight() => _transform((t) => t.rotatedRight());
  void flipHorizontally() => _transform((t) => t.flippedHorizontally());
  void flipVertically() => _transform((t) => t.flippedVertically());

  /// 원본 그대로로 되돌린다. 실행 취소로 다시 가져올 수 있다.
  void revert() {
    cancelDrag();
    _selected = null;
    _push(const EditDocument());
    notifyListeners();
  }

  void setTool(EditTool tool) {
    cancelDrag();
    _tool = tool;
    // 그리기 도구를 고르면 앞서 고른 도형은 놓는다.
    if (tool != EditTool.select) _selected = null;
    notifyListeners();
  }

  void setColor(ui.Color color) => _restyle((s) => s.copyWith(color: color));
  void setStrokeSize(StrokeSize width) => _restyle((s) => s.copyWith(width: width));
  void setFill(FillStyle fill) => _restyle((s) => s.copyWith(fill: fill));

  /// 직접 고른 색을 기억하고 바로 쓴다.
  void setCustomColor(ui.Color color) {
    _customColor = color;
    onCustomColorChanged?.call(color);
    setColor(color);
  }

  /// 앞으로 그릴 모양을 바꾸고, 고른 도형이 있으면 그것도 바꾼다.
  void _restyle(ShapeStyle Function(ShapeStyle) change) {
    cancelDrag();
    _style = change(_style);
    onStyleChanged?.call(_style);
    final shape = selected;
    if (shape != null) _replace(_selected!, shape.copyWith(style: change(shape.style)));
    notifyListeners();
  }

  void deleteSelected() {
    cancelDrag();
    final index = _selected;
    if (index == null || index >= _document.shapes.length) return;
    _selected = null;
    _push(_document.copyWith(shapes: [..._document.shapes]..removeAt(index)));
    notifyListeners();
  }

  /// Esc 한 번: 끌기 취소 → 선택 해제 → 선택 도구. 할 일이 없으면 false (편집기를 닫을 차례).
  bool escape() {
    if (_drag != null) {
      cancelDrag();
    } else if (_selected != null) {
      _selected = null;
    } else if (_tool != EditTool.select) {
      _tool = EditTool.select;
    } else {
      return false;
    }
    notifyListeners();
    return true;
  }

  /// [point]를 누르면 무슨 일이 일어나는가. [tolerance]는 도형을 잡는 여유, [handleRadius]는 앵커의 반지름.
  PointerTarget targetAt(ui.Offset point, {required double tolerance, required double handleRadius}) {
    final shape = selected;
    if (shape != null) {
      final handle = _handleAt(shape, point, handleRadius);
      if (handle != null) return HandleTarget(handle);
      if (shape.hits(point, tolerance)) return const MoveTarget();
    }
    if (_tool != EditTool.select) return const DrawTarget();
    return _hitIndex(point, tolerance) == null ? const NoTarget() : const MoveTarget();
  }

  void pointerDown(ui.Offset point, {required double tolerance, required double handleRadius}) {
    if (_drag != null) return;
    final target = targetAt(point, tolerance: tolerance, handleRadius: handleRadius);
    switch (target) {
      case HandleTarget(:final index):
        _drag = _Drag(_DragType.resize, point, shape: selected!, index: _selected, handle: index);
      case MoveTarget():
        // 이미 고른 도형을 누르면 그것을, 아니면 맨 위의 도형을 새로 골라 옮긴다.
        final current = selected;
        if (current == null || !current.hits(point, tolerance)) _selected = _hitIndex(point, tolerance);
        _drag = _Drag(_DragType.move, point, shape: selected!, index: _selected);
      case DrawTarget():
        final start = roundPoint(_clamp(point));
        final kind = _tool.shape!;
        final under = _hitIndex(point, tolerance);
        _selected = null;
        _drag = _Drag(
          _DragType.create,
          start,
          shape: Annotation(kind: kind, points: kind == ShapeKind.pen ? [start] : [start, start], style: _style),
          under: under,
        );
      case NoTarget():
        _selected = null;
    }
    _dragged = null;
    notifyListeners();
  }

  /// [slop]보다 적게 움직이면 아직 누른 것으로 본다. [constrain]은 Shift.
  void pointerMove(ui.Offset point, {required double slop, bool constrain = false}) {
    final drag = _drag;
    if (drag == null) return;
    if (!drag.moved && (point - drag.start).distance <= slop) return;
    drag.moved = true;
    switch (drag.type) {
      case _DragType.create:
        final end = roundPoint(_clamp(point));
        if (drag.shape.kind == ShapeKind.pen) {
          if (end != drag.shape.points.last) drag.shape = drag.shape.copyWith(points: [...drag.shape.points, end]);
          _dragged = drag.shape;
        } else {
          final start = drag.shape.points.first;
          _dragged = drag.shape.copyWith(points: [start, constrain ? constrainEnd(drag.shape.kind, start, end) : end]);
        }
      case _DragType.move:
        // 도형의 가운데가 이미지 밖으로 나가 다시 못 잡는 일이 없게 한다.
        final center = drag.shape.bounds.center;
        final delta = _clamp(center + (point - drag.start)) - center;
        _dragged = drag.shape.moved(roundPoint(delta));
      case _DragType.resize:
        _dragged = drag.shape.resized(drag.handle, roundPoint(_clamp(point)), constrain: constrain);
    }
    notifyListeners();
  }

  void pointerUp() {
    final drag = _drag;
    if (drag == null) return;
    final shape = _dragged ?? drag.shape;
    _drag = null;
    _dragged = null;
    if (!drag.moved) {
      if (drag.type == _DragType.create) _selected = drag.under;
    } else if (drag.type == _DragType.create) {
      _push(_document.copyWith(shapes: [..._document.shapes, shape]));
      // 방금 그린 것은 바로 다듬을 수 있게 고른다. 펜은 이어 그리기를 가로막지 않게 두지 않는다.
      if (shape.kind != ShapeKind.pen) _selected = _document.shapes.length - 1;
    } else {
      _replace(drag.index!, shape);
    }
    notifyListeners();
  }

  /// 끄는 중인 것을 없던 일로 한다.
  void cancelDrag() {
    if (_drag == null) return;
    _drag = null;
    _dragged = null;
    notifyListeners();
  }

  void undo() {
    cancelDrag();
    if (!canUndo) return;
    _redo.add(_document);
    _document = _undo.removeLast();
    _selected = null;
    notifyListeners();
  }

  void redo() {
    cancelDrag();
    if (!canRedo) return;
    _undo.add(_document);
    _document = _redo.removeLast();
    _selected = null;
    notifyListeners();
  }

  int? _hitIndex(ui.Offset point, double tolerance) {
    for (var i = _document.shapes.length - 1; i >= 0; i--) {
      if (_document.shapes[i].hits(point, tolerance)) return i;
    }
    return null;
  }

  static int? _handleAt(Annotation shape, ui.Offset point, double radius) {
    int? best;
    var distance = radius;
    final handles = shape.handles;
    for (var i = 0; i < handles.length; i++) {
      final d = (handles[i] - point).distance;
      if (d <= distance) {
        best = i;
        distance = d;
      }
    }
    return best;
  }

  ui.Offset _clamp(ui.Offset p) =>
      ui.Offset(math.max(0, math.min(p.dx, source.width.toDouble())), math.max(0, math.min(p.dy, source.height.toDouble())));

  void _replace(int index, Annotation shape) => _push(_document.copyWith(shapes: [..._document.shapes]..[index] = shape));

  void _transform(ImageTransform Function(ImageTransform) change) {
    cancelDrag();
    _push(_document.copyWith(transform: change(_document.transform)));
    notifyListeners();
  }

  /// 바뀐 문서를 확정하고 이전 것을 실행 취소 기록에 둔다. 알림은 부른 쪽이 보낸다.
  void _push(EditDocument next) {
    if (next == _document) return;
    _undo.add(_document);
    if (_undo.length > maxHistory) _undo.removeAt(0);
    _redo.clear();
    _document = next;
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
