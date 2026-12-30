import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../viewer/viewer_content.dart';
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
  pen(ShapeKind.pen),
  highlighter(ShapeKind.highlighter),
  number(ShapeKind.number),
  text(ShapeKind.text),
  mosaic(ShapeKind.mosaic),
  blur(ShapeKind.blur);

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

/// 입력 칸에서 쓰고 있는 글자 하나. 새 글자이거나(`index`가 null) 이미 놓은 글자를 고치는 중이다.
class TextEdit {
  TextEdit({required this.anchor, required this.style, required this.turns, required this.mirrored, this.index, this.text = ''});

  /// 글자 상자의 왼쪽 위(원본 좌표).
  final ui.Offset anchor;
  final ShapeStyle style;
  final int turns;
  final bool mirrored;

  /// 고치는 글자의 순번. 새 글자면 null.
  final int? index;

  /// 지금 입력 칸에 쓰여 있는 글. 칸이 글자를 칠 때마다 알려 준다.
  String text;

  /// 입력 칸이 그리고 크기를 재는 데 쓰는 지금 모양.
  Annotation get annotation =>
      Annotation(kind: ShapeKind.text, points: [anchor], style: style, text: text, turns: turns, mirrored: mirrored);
}

enum _DragType { create, move, resize }

class _Drag {
  _Drag(this.type, this.start, {required this.shape, this.index, this.handle = 0, this.under, this.wasSelected = false});

  final _DragType type;
  final ui.Offset start;

  /// 끌기 시작할 때의 도형 (새로 그리는 중이면 지금까지의 모양).
  Annotation shape;

  /// 고치는 도형의 순번. 새로 그릴 때는 null.
  final int? index;
  final int handle;

  /// 그리기 도구로 누른 자리에 이미 있던 도형. 끌지 않고 떼면 그것을 고른다.
  final int? under;

  /// 누르기 전에 이미 골라 둔 도형을 눌렀는가. 고른 글자를 한 번 더 누르면 고치기가 시작된다.
  final bool wasSelected;

  /// 손이 떨린 정도를 넘어 실제로 끌었는가.
  bool moved = false;

  /// 끄는 동안 화면에 보여 줄 모양이 있는가. 번호 스티커는 누르는 순간부터 보인다.
  bool get showsDraft => moved || (type == _DragType.create && shape.kind == ShapeKind.number);
}

class _CropDrag {
  _CropDrag(this.target, this.start, this.base);

  final PointerTarget target;
  final ui.Offset start;

  /// 끌기 시작할 때의 영역.
  final ui.Rect base;
  bool moved = false;
}

/// 편집기 한 번의 상태: 원본 이미지, 지금 문서, 고른 도구와 도형, 실행 취소 기록.
///
/// 마우스 입력([pointerDown] 등)의 좌표는 모두 **원본 이미지**의 픽셀이다.
class EditorController extends ChangeNotifier implements ViewerContent {
  EditorController({
    required this.itemId,
    required this.source,
    EditDocument document = const EditDocument(),
    this._style = const ShapeStyle(),
    this._customColor,
    this._highlighterStyle = ShapeStyle.highlighter,
    this.onStyleChanged,
    this.onHighlighterStyleChanged,
    this.onCustomColorChanged,
  })  : initial = document,
        _document = document;

  /// 실행 취소로 돌아갈 수 있는 최대 단계.
  static const maxHistory = 50;

  @override
  final int itemId;

  /// 손대지 않은 원본. 이 컨트롤러가 소유한다.
  final ui.Image source;

  /// 편집기를 열 때의 문서.
  final EditDocument initial;

  /// 색·굵기·채우기를 바꿀 때마다 알린다 (다음에도 같은 모양으로 시작하려고).
  final ValueChanged<ShapeStyle>? onStyleChanged;
  final ValueChanged<ShapeStyle>? onHighlighterStyleChanged;
  final ValueChanged<ui.Color>? onCustomColorChanged;

  EditDocument _document;
  final List<EditDocument> _undo = [];
  final List<EditDocument> _redo = [];

  EditTool _tool = EditTool.select;
  ShapeStyle _style;
  ShapeStyle _highlighterStyle;

  /// 모자이크·흐리게의 강도. 펜의 굵기와 섞이지 않게 따로 두고, 저장하지 않는다.
  ShapeStyle _maskStyle = const ShapeStyle();
  ui.Color? _customColor;
  int? _selected;
  _Drag? _drag;
  TextEdit? _text;

  /// 자르기 화면에서 고르는 중인 영역(원본 좌표). null이면 자르기 중이 아니다.
  ui.Rect? _crop;
  _CropDrag? _cropDrag;

  /// [item]의 원본을 읽어 편집을 시작한다. 이미지가 아니거나 파일을 읽을 수 없으면 null.
  static Future<EditorController?> open(
    CaptureItem item, {
    ShapeStyle style = const ShapeStyle(),
    ui.Color? customColor,
    ShapeStyle highlighterStyle = ShapeStyle.highlighter,
    ValueChanged<ShapeStyle>? onStyleChanged,
    ValueChanged<ShapeStyle>? onHighlighterStyleChanged,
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
        highlighterStyle: highlighterStyle,
        onStyleChanged: onStyleChanged,
        onHighlighterStyleChanged: onHighlighterStyleChanged,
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
    // 자르는 동안은 전체를 보여 주어야 영역을 다시 넓힐 수 있다.
    if (_crop != null) return _document.uncropped();
    final drag = _drag;
    if (drag == null || !drag.showsDraft) return _document;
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

  /// 앞으로 그릴 도형의 색·굵기·채우기 (형광펜은 따로 [highlighterStyle]).
  ShapeStyle get style => _style;
  ShapeStyle get highlighterStyle => _highlighterStyle;

  /// [kind]를 그릴 때 쓰는 모양.
  ShapeStyle styleFor(ShapeKind? kind) => switch (kind) {
        ShapeKind.highlighter => _highlighterStyle,
        ShapeKind.mosaic || ShapeKind.blur => _maskStyle,
        _ => _style,
      };

  /// 다음에 놓을 번호 스티커의 번호: 지금 있는 가장 큰 번호의 다음.
  int get nextNumber => 1 + _document.shapes.fold<int>(0, (top, s) => s.value != null && s.value! > top ? s.value! : top);
  ui.Color? get customColor => _customColor;

  int? get selectedIndex => _selected;

  /// 고른 도형 (끄는 중이면 지금 모양).
  Annotation? get selected {
    final index = _selected;
    if (_crop != null) return null;
    final shapes = preview.shapes;
    return index == null || index >= shapes.length ? null : shapes[index];
  }

  /// 속성 막대가 보여 줄 대상: 고른 도형이 있으면 그것, 아니면 그리기 도구. 둘 다 없거나 자르는 중이면 null.
  ShapeKind? get activeKind => cropping ? null : selected?.kind ?? _tool.shape;
  ShapeStyle get activeStyle => selected?.style ?? styleFor(_tool.shape);

  ui.Size get sourceSize => ui.Size(source.width.toDouble(), source.height.toDouble());

  /// 결과 이미지의 크기(픽셀). 자르는 중이면 지금 고른 영역을 적용했을 때의 크기.
  ui.Size get outputSize => (cropping ? _document.withCrop(_crop) : _document).outputSize(sourceSize);

  /// 크기 조절을 하지 않았을 때의 크기 (크기 조절의 100%).
  ui.Size get unscaledSize => _document.withScale(1, 1).outputSize(sourceSize);

  bool get cropping => _crop != null;
  ui.Rect? get cropDraft => _crop;

  /// 입력 칸에서 글자를 쓰는 중이면 그 내용.
  TextEdit? get textEdit => _text;
  bool get editingText => _text != null;

  /// 입력 칸이 대신 보여 주는 글자의 순번 (그림에서는 그리지 않는다).
  int? get hiddenShape => _text?.index;

  /// 도구 막대에서 쓰는 "글자 크기" 단계를 쓰는 도형인가. 번호 스티커와 글자는 굵기가 아니라 크기를 고른다.
  static bool sizesByStep(ShapeKind? kind) => kind == ShapeKind.number || kind == ShapeKind.text;

  /// 새 글자를 [point]에 놓고 입력을 시작한다. 이미지가 돌아가 있어도 지금 화면에서 똑바로 보인다.
  void startText(ui.Offset point) {
    commitText();
    cancelDrag();
    final transform = _document.transform;
    _selected = null;
    _text = TextEdit(
      anchor: roundPoint(_clamp(point)),
      style: styleFor(ShapeKind.text),
      turns: transform.quarterTurns,
      mirrored: transform.flipped,
    );
    notifyListeners();
  }

  /// 이미 놓은 글자 [index]를 고친다.
  void editText(int index) {
    commitText();
    if (index >= _document.shapes.length || _document.shapes[index].kind != ShapeKind.text) return;
    final shape = _document.shapes[index];
    _selected = index;
    _text = TextEdit(
      anchor: shape.points.first,
      style: shape.style,
      turns: shape.turns,
      mirrored: shape.mirrored,
      index: index,
      text: shape.text ?? '',
    );
    notifyListeners();
  }

  /// 입력 칸이 쓰여 있는 글을 알려 준다. 칸이 직접 그리므로 화면을 다시 그리지 않는다.
  void setText(String text) => _text?.text = text;

  /// 쓰던 글자를 문서에 넣는다. 새 글자는 놓고, 고치던 글자는 바꾸며, 비어 있으면 놓지 않고(고치던 것이면 지운다).
  /// 이미 입력 중이 아니면 아무 일도 없다.
  void commitText() {
    final edit = _text;
    if (edit == null) return;
    _text = null;
    final text = edit.text.replaceAll(RegExp(r'\s+$'), '');
    final index = edit.index;
    if (index == null) {
      if (text.isNotEmpty) {
        _push(_document.copyWith(shapes: [..._document.shapes, edit.annotation.copyWith(text: text)]));
        _selected = _document.shapes.length - 1;
      }
    } else if (index < _document.shapes.length) {
      if (text.isEmpty) {
        _selected = null;
        _push(_document.copyWith(shapes: [..._document.shapes]..removeAt(index)));
      } else {
        _replace(index, _document.shapes[index].copyWith(text: text));
      }
    }
    notifyListeners();
  }
  /// 도형이나 자르기 영역을 끄는 중인가.
  bool get dragging => _drag != null || _cropDrag != null;

  /// 결과 픽셀 하나가 원본의 몇 픽셀인가 (화면의 거리를 원본 좌표로 옮길 때).
  double get sourcePerOutput {
    final shown = preview;
    return 2 / (shown.scaleX + shown.scaleY);
  }

  void startCrop() {
    commitText();
    if (cropping) return;
    cancelDrag();
    _selected = null;
    _crop = _document.cropRect(sourceSize);
    notifyListeners();
  }

  void cancelCrop() {
    if (!cropping) return;
    _crop = null;
    _cropDrag = null;
    notifyListeners();
  }

  /// 고른 영역으로 자른다. 전체를 골랐으면 자르기를 없앤다.
  void applyCrop() {
    final crop = _crop;
    if (crop == null) return;
    _crop = null;
    _cropDrag = null;
    _push(_document.withCrop(crop == ui.Offset.zero & sourceSize ? null : crop));
    notifyListeners();
  }

  /// 결과를 [width]×[height] 픽셀로 만든다 (화면에 보이는 방향 기준).
  void resize(int width, int height) {
    commitText();
    cancelCrop();
    cancelDrag();
    final turned = _document.transform.quarterTurns.isOdd;
    int side(int v) => v.clamp(1, EditDocument.maxSide);
    final crop = _document.cropRect(sourceSize);
    final x = side(turned ? height : width) / crop.width, y = side(turned ? width : height) / crop.height;
    _push(_document.withScale(x, y));
    notifyListeners();
  }

  bool get dirty => _document != initial;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void rotateLeft() => _transform((t) => t.rotatedLeft());
  void rotateRight() => _transform((t) => t.rotatedRight());
  void flipHorizontally() => _transform((t) => t.flippedHorizontally());
  void flipVertically() => _transform((t) => t.flippedVertically());

  /// 원본 그대로로 되돌린다. 실행 취소로 다시 가져올 수 있다.
  void revert() {
    commitText();
    cancelCrop();
    cancelDrag();
    _selected = null;
    _push(const EditDocument());
    notifyListeners();
  }

  void setTool(EditTool tool) {
    commitText();
    cancelCrop();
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

  /// 앞으로 그릴 모양을 바꾸고, 고른 도형이 있으면 그것도 바꾼다. 형광펜은 따로 기억한다.
  void _restyle(ShapeStyle Function(ShapeStyle) change) {
    cancelDrag();
    final shape = selected;
    final kind = shape?.kind ?? _tool.shape;
    if (kind == ShapeKind.highlighter) {
      _highlighterStyle = change(_highlighterStyle);
      onHighlighterStyleChanged?.call(_highlighterStyle);
    } else if (kind == ShapeKind.mosaic || kind == ShapeKind.blur) {
      _maskStyle = change(_maskStyle);
    } else {
      _style = change(_style);
      onStyleChanged?.call(_style);
    }
    if (shape != null) _replace(_selected!, shape.copyWith(style: change(shape.style)));
    notifyListeners();
  }

  /// 원본의 [areas]마다 [kind](형광펜, 사각형, 모자이크)를 하나씩 넣는다. 모양은 그 도구의 지금 설정을 따른다.
  /// 실행 취소 한 번으로 모두 없어지고, 똑같은 것이 이미 있으면 겹쳐 넣지 않는다.
  void markAll(ShapeKind kind, List<ui.Rect> areas) {
    commitText();
    cancelCrop();
    cancelDrag();
    final style = styleFor(kind);
    // 테두리가 글자에 닿지 않게 선 굵기만큼 더 벌린다.
    final margin = kind == ShapeKind.rect ? 2 + style.width.pixels / 2 : 2.0;
    final added = <Annotation>[];
    for (final area in areas) {
      final r = area.inflate(margin).intersect(ui.Offset.zero & sourceSize);
      final shape = kind == ShapeKind.highlighter
          ? Annotation(
              kind: kind,
              points: [roundPoint(r.centerLeft), roundPoint(r.centerRight)],
              style: style,
              thickness: r.height.roundToDouble(),
            )
          : Annotation(kind: kind, points: [roundPoint(r.topLeft), roundPoint(r.bottomRight)], style: style);
      if (!_document.shapes.contains(shape)) added.add(shape);
    }
    _selected = null;
    if (added.isNotEmpty) _push(_document.copyWith(shapes: [..._document.shapes, ...added]));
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

  /// Esc 한 번: 끌기 취소 → 자르기 취소 → 선택 해제 → 선택 도구. 할 일이 없으면 false (편집기를 닫을 차례).
  bool escape() {
    if (editingText) {
      commitText();
    } else if (dragging) {
      cancelDrag();
    } else if (cropping) {
      cancelCrop();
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
    final crop = _crop;
    if (crop != null) {
      final handle = _handleAt(_box(crop), point, handleRadius);
      if (handle != null) return HandleTarget(handle);
      // 전체를 고른 상태에서는 안쪽을 끌어 새 영역을 만든다.
      return crop.contains(point) && crop != ui.Offset.zero & sourceSize ? const MoveTarget() : const DrawTarget();
    }
    final shape = selected;
    if (shape != null) {
      final handle = _handleAt(shape, point, handleRadius);
      if (handle != null) return HandleTarget(handle);
      if (shape.hits(point, tolerance)) return const MoveTarget();
    }
    if (_tool == EditTool.number || _tool == EditTool.text) {
      // 이미 놓은 번호·글자를 누르면 새로 놓지 않고 그것을 잡는다 (글자는 누르기만 하면 고친다).
      final index = _hitIndex(point, tolerance);
      if (index != null && _document.shapes[index].kind == _tool.shape) return const MoveTarget();
    }
    if (_tool != EditTool.select) return const DrawTarget();
    return _hitIndex(point, tolerance) == null ? const NoTarget() : const MoveTarget();
  }

  void pointerDown(ui.Offset point, {required double tolerance, required double handleRadius}) {
    // 다른 곳을 누르면 쓰던 글자를 먼저 놓는다.
    final wasEditing = editingText;
    commitText();
    if (dragging) return;
    final target = targetAt(point, tolerance: tolerance, handleRadius: handleRadius);
    if (cropping) {
      _cropDrag = _CropDrag(target, _pixel(point), _crop!);
      notifyListeners();
      return;
    }
    switch (target) {
      case HandleTarget(:final index):
        _drag = _Drag(_DragType.resize, point, shape: selected!, index: _selected, handle: index);
      case MoveTarget():
        // 이미 고른 도형을 누르면 그것을, 아니면 맨 위의 도형을 새로 골라 옮긴다.
        final current = selected;
        final wasSelected = current != null && current.hits(point, tolerance);
        if (!wasSelected) _selected = _hitIndex(point, tolerance);
        _drag = _Drag(_DragType.move, point, shape: selected!, index: _selected, wasSelected: wasSelected);
      case DrawTarget():
        final start = roundPoint(_clamp(point));
        final kind = _tool.shape!;
        if (kind == ShapeKind.text) {
          // 글자는 끌어서 그리지 않고, 누른 자리에 입력 칸을 연다.
          // 쓰던 중이었다면 이번 누르기는 입력을 끝내기만 한다. 새 칸은 다음 누르기에 연다.
          if (!wasEditing) return startText(point);
          _selected = null;
          notifyListeners();
          return;
        }
        final under = _hitIndex(point, tolerance);
        _selected = null;
        _drag = _Drag(
          _DragType.create,
          start,
          shape: Annotation(
            kind: kind,
            points: kind == ShapeKind.pen || kind == ShapeKind.number ? [start] : [start, start],
            style: styleFor(kind),
            value: kind == ShapeKind.number ? nextNumber : null,
          ),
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
    if (_cropDrag != null) return _moveCrop(point, slop: slop, constrain: constrain);
    final drag = _drag;
    if (drag == null) return;
    if (!drag.moved && (point - drag.start).distance <= slop) return;
    drag.moved = true;
    switch (drag.type) {
      case _DragType.create:
        final end = roundPoint(_clamp(point));
        if (drag.shape.kind == ShapeKind.number) {
          // 누른 채 끌면 놓을 자리를 고른다.
          _dragged = drag.shape.copyWith(points: [end]);
        } else if (drag.shape.kind == ShapeKind.pen) {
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

  void _moveCrop(ui.Offset point, {required double slop, required bool constrain}) {
    final drag = _cropDrag!;
    if (!drag.moved && (point - drag.start).distance <= slop) return;
    drag.moved = true;
    final to = _pixel(point);
    final base = drag.base;
    switch (drag.target) {
      case HandleTarget(:final index):
        _setCrop(_box(base).resized(index, to, constrain: constrain).bounds);
      case MoveTarget():
        final d = to - drag.start;
        _crop = base.shift(ui.Offset(
          d.dx.clamp(-base.left, source.width - base.right),
          d.dy.clamp(-base.top, source.height - base.bottom),
        ));
      case DrawTarget():
        _setCrop(ui.Rect.fromPoints(drag.start, constrain ? constrainEnd(ShapeKind.rect, drag.start, to) : to));
      case NoTarget():
        break;
    }
    notifyListeners();
  }

  /// 이미지 안의 정수 영역으로 맞춘다. 너비나 높이가 없으면 바꾸지 않는다.
  void _setCrop(ui.Rect rect) {
    final next = rect.intersect(ui.Offset.zero & sourceSize);
    if (next.width >= 1 && next.height >= 1) _crop = next;
  }

  /// 이미지 안의 픽셀 경계.
  ui.Offset _pixel(ui.Offset p) {
    final c = ui.Offset(p.dx.clamp(0, source.width.toDouble()), p.dy.clamp(0, source.height.toDouble()));
    return ui.Offset(c.dx.roundToDouble(), c.dy.roundToDouble());
  }

  /// 자르기 영역도 도형의 상자처럼 앵커를 잡고 늘인다.
  static Annotation _box(ui.Rect r) => Annotation(kind: ShapeKind.rect, points: [r.topLeft, r.bottomRight]);

  void pointerUp() {
    if (_cropDrag != null) {
      _cropDrag = null;
      notifyListeners();
      return;
    }
    final drag = _drag;
    if (drag == null) return;
    final shape = _dragged ?? drag.shape;
    _drag = null;
    _dragged = null;
    // 번호 스티커는 끌지 않고 눌러도 놓인다.
    final places = drag.type == _DragType.create && shape.kind == ShapeKind.number;
    // 글자를 움직이지 않고 누르면 고치기가 시작된다 (고른 글자를 한 번 더 누를 때, 글자 도구로 누를 때).
    final edits = drag.type == _DragType.move &&
        !drag.moved &&
        shape.kind == ShapeKind.text &&
        (drag.wasSelected || _tool == EditTool.text);
    if (edits) {
      editText(drag.index!);
      return;
    }
    if (!drag.moved && !places) {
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
    final crop = _cropDrag;
    if (crop != null) {
      _crop = crop.base;
      _cropDrag = null;
      notifyListeners();
    }
    if (_drag == null) return;
    _drag = null;
    _dragged = null;
    notifyListeners();
  }

  void undo() {
    commitText();
    cancelDrag();
    // 자르는 중의 실행 취소는 자르기를 그만두는 것이다.
    if (cropping) return cancelCrop();
    if (!canUndo) return;
    _redo.add(_document);
    _document = _undo.removeLast();
    _selected = null;
    notifyListeners();
  }

  void redo() {
    commitText();
    cancelDrag();
    cancelCrop();
    if (!canRedo) return;
    _undo.add(_document);
    _document = _redo.removeLast();
    _selected = null;
    notifyListeners();
  }

  int? _hitIndex(ui.Offset point, double tolerance) {
    // 잘라 낸 곳에 있어 보이지 않는 도형은 잡지 않는다.
    if (!_document.cropRect(sourceSize).inflate(tolerance).contains(point)) return null;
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

  /// 남아 있는 영역 안의 점.
  ui.Offset _clamp(ui.Offset p) {
    final r = _document.cropRect(sourceSize);
    return ui.Offset(math.max(r.left, math.min(p.dx, r.right)), math.max(r.top, math.min(p.dy, r.bottom)));
  }

  void _replace(int index, Annotation shape) => _push(_document.copyWith(shapes: [..._document.shapes]..[index] = shape));

  void _transform(ImageTransform Function(ImageTransform) change) {
    commitText();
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
  @override
  Future<CaptureItem?> commit(CaptureController captures) async {
    commitText();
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
