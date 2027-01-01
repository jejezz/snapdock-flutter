import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'annotation.dart';
import 'edit_document.dart';
import 'edit_render.dart';
import 'editor_controller.dart';
import 'editor_viewport.dart';

/// 결과를 보여 주고, 마우스로 도형을 그리고 고치게 한다. 배율과 위치는 [viewport]가 정한다.
///
/// 휠은 옮기기(Shift는 가로), Ctrl(⌘)+휠과 두 손가락 벌리기는 확대·축소,
/// 가운데 단추 끌기와 Space+끌기는 옮기기.
class EditorCanvas extends StatefulWidget {
  const EditorCanvas({super.key, required this.editor, required this.viewport, this.matches = const [], this.typing = false});

  final EditorController editor;
  final EditorViewport viewport;

  /// 찾은 글자의 자리(원본 좌표). 화면에만 보이고 결과에는 들어가지 않는다.
  final List<Rect> matches;

  /// 찾기 칸에 쓰는 중이라 Space가 띄어쓰기인가.
  final bool typing;

  /// 화면에서의 크기(논리 픽셀): 도형을 잡는 여유, 앵커를 잡는 반지름, 끌기로 보는 거리.
  static const tolerance = 6.0;
  static const handleRadius = 9.0;
  static const slop = 3.0;

  @override
  State<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<EditorCanvas> {
  /// 휠 한 칸(약 100)에 바뀌는 배율의 정도.
  static const _wheelZoom = 0.0015;

  MouseCursor _cursor = SystemMouseCursors.basic;
  int? _pointer;

  /// 그림을 끌어 옮기는 중인 포인터.
  int? _panPointer;
  bool _space = false;

  /// 두 손가락 벌리기의 직전 배율.
  double _pinch = 1;

  EditorController get editor => widget.editor;
  EditorViewport get viewport => widget.viewport;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Space를 누르고 있는 동안에는 손 모양으로 바꾼다. 키를 가로채지는 않는다.
  bool _onKey(KeyEvent event) {
    // 글자를 쓰는 중의 Space는 띄어쓰기다.
    if (!editor.editingText && !widget.typing && event.logicalKey == LogicalKeyboardKey.space && event is! KeyRepeatEvent) {
      final down = event is KeyDownEvent;
      if (down != _space) setState(() => _space = down);
    }
    return false;
  }

  /// 그림을 옮길 수 있을 때(Space)와 옮기는 중의 커서. 아니면 null.
  MouseCursor? get _panCursor {
    if (_panPointer == null && !_space) return null;
    // Windows에는 손 모양(grab, grabbing) 커서가 없어 Flutter가 화살표로 바꾼다. 네 방향 화살표를 쓴다.
    if (Platform.isWindows) return SystemMouseCursors.move;
    return _panPointer != null ? SystemMouseCursors.grabbing : SystemMouseCursors.grab;
  }

  /// 이미지가 화면의 어디에 얼마 크기로 놓이는가.
  ({double scale, Offset origin}) _layout(Size box) {
    viewport.measure(
      box: box,
      // 보여 주는 그림의 크기. 자르는 중의 editor.outputSize는 적용했을 때의 크기라 쓰면 안 된다.
      image: editor.preview.outputSize(editor.sourceSize),
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    return (scale: viewport.scale, origin: viewport.origin);
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final keys = HardwareKeyboard.instance;
      if (Platform.isMacOS ? keys.isMetaPressed : keys.isControlPressed) {
        viewport.zoomBy(math.exp(-event.scrollDelta.dy * _wheelZoom), focus: event.localPosition);
        return;
      }
      var delta = event.scrollDelta;
      // 가로 휠이 없는 마우스는 Shift로 가로를 옮긴다.
      if (keys.isShiftPressed && delta.dx == 0) delta = Offset(delta.dy, 0);
      viewport.panBy(-delta);
    });
  }

  Offset _toSource(Offset local, ({double scale, Offset origin}) layout) =>
      editor.preview.toSource((local - layout.origin) / layout.scale, editor.sourceSize);

  /// 화면의 거리 [pixels]가 원본에서 몇 픽셀인가.
  double _distance(double pixels, ({double scale, Offset origin}) layout) => pixels / layout.scale * editor.sourcePerOutput;

  void _hover(Offset local, ({double scale, Offset origin}) layout) {
    final target = editor.targetAt(
      _toSource(local, layout),
      tolerance: _distance(EditorCanvas.tolerance, layout),
      handleRadius: _distance(EditorCanvas.handleRadius, layout),
    );
    final cursor = switch (target) {
      HandleTarget(:final index) => _resizeCursor(index),
      MoveTarget() => SystemMouseCursors.move,
      DrawTarget() => SystemMouseCursors.precise,
      NoTarget() => SystemMouseCursors.basic,
    };
    if (cursor != _cursor) setState(() => _cursor = cursor);
  }

  /// 앵커가 화면에서 도형의 어느 쪽에 있는지에 맞춘 커서 (회전하면 방향도 바뀐다).
  MouseCursor _resizeCursor(int index) {
    final shape = editor.selected;
    final bounds = editor.cropDraft ?? (shape == null || shape.kind.isSegment ? null : shape.bounds);
    if (bounds == null) return SystemMouseCursors.precise;
    final document = editor.preview;
    final from = document.toOutput(bounds.center, editor.sourceSize);
    final (dx, dy) = boxHandles[index];
    final to = document.toOutput(bounds.center + Offset(dx * 100.0, dy * 100.0), editor.sourceSize);
    final d = to - from;
    if (d.dx.abs() < 0.5) return SystemMouseCursors.resizeUpDown;
    if (d.dy.abs() < 0.5) return SystemMouseCursors.resizeLeftRight;
    return d.dx * d.dy > 0 ? SystemMouseCursors.resizeUpLeftDownRight : SystemMouseCursors.resizeUpRightDownLeft;
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: viewport, builder: (context, _) => _buildCanvas(context));

  Widget _buildCanvas(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: LayoutBuilder(
        builder: (context, box) {
          final layout = _layout(box.biggest);
          final crop = editor.cropDraft;
          final canvas = MouseRegion(
            cursor: _panCursor ?? _cursor,
            onHover: (event) => _hover(event.localPosition, layout),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerSignal: _onSignal,
              // 트랙패드: 두 손가락으로 옮기고 벌려서 확대한다.
              onPointerPanZoomStart: (_) => _pinch = 1,
              onPointerPanZoomUpdate: (event) {
                viewport.panBy(event.localPanDelta);
                if (event.scale != _pinch && event.scale > 0) {
                  viewport.zoomBy(event.scale / _pinch, focus: event.localPosition);
                  _pinch = event.scale;
                }
              },
              onPointerDown: (event) {
                if (_pointer != null || _panPointer != null) return;
                if (event.buttons == kMiddleMouseButton || (event.buttons == kPrimaryButton && _space)) {
                  setState(() => _panPointer = event.pointer);
                  return;
                }
                if (event.buttons != kPrimaryButton) return;
                _pointer = event.pointer;
                editor.pointerDown(
                  _toSource(event.localPosition, layout),
                  tolerance: _distance(EditorCanvas.tolerance, layout),
                  handleRadius: _distance(EditorCanvas.handleRadius, layout),
                );
              },
              onPointerMove: (event) {
                if (event.pointer == _panPointer) return viewport.panBy(event.localDelta);
                if (event.pointer != _pointer) return;
                editor.pointerMove(
                  _toSource(event.localPosition, layout),
                  slop: _distance(EditorCanvas.slop, layout),
                  constrain: HardwareKeyboard.instance.isShiftPressed,
                );
              },
              onPointerUp: (event) {
                if (event.pointer == _panPointer) return setState(() => _panPointer = null);
                if (event.pointer != _pointer) return;
                _pointer = null;
                editor.pointerUp();
                _hover(event.localPosition, layout);
              },
              onPointerCancel: (event) {
                if (event.pointer == _panPointer) return setState(() => _panPointer = null);
                if (event.pointer != _pointer) return;
                _pointer = null;
                editor.cancelDrag();
              },
              child: CustomPaint(
                size: box.biggest,
                painter: _DocumentPainter(
                  source: editor.source,
                  document: editor.preview,
                  selected: editor.selected,
                  hidden: editor.hiddenShape,
                  matches: crop == null ? widget.matches : const [],
                  crop: crop,
                  cropSize: editor.outputSize,
                  badgeStyle: (Theme.of(context).textTheme.bodySmall ?? const TextStyle()).copyWith(color: Colors.white),
                  scale: layout.scale,
                  // 200% 이상에서는 번지지 않게 픽셀을 그대로 키운다.
                  crisp: viewport.zoom >= 2,
                  origin: layout.origin,
                  checkerLight: scheme.surface,
                  checkerDark: scheme.outlineVariant,
                ),
              ),
            ),
          );
          return Stack(
            children: [
              // 확대한 그림이 도구 막대 위로 넘치지 않게 자른다.
              Positioned.fill(child: ClipRect(child: canvas)),
              // 끄는 동안에는 막대를 치워 영역을 가리지 않게 한다.
              if (crop != null && !editor.dragging) _cropBar(crop, layout, box.biggest),
              if (editor.textEdit != null) _textOverlay(editor.textEdit!, layout, box.biggest),
              Positioned(right: AppSpacing.md, bottom: AppSpacing.md, child: _ZoomChip(viewport: viewport)),
            ],
          );
        },
      ),
    );
  }

  /// 글자를 쓰는 입력 칸. 그림에서 글자가 놓일 자리에 같은 모양(크기, 색, 배경)으로 얹는다.
  Widget _textOverlay(TextEdit edit, ({double scale, Offset origin}) layout, Size box) {
    final document = editor.preview;
    final corners = [for (final p in edit.annotation.outline) document.toOutput(p, editor.sourceSize)];
    final top = corners.reduce((a, b) => Offset(math.min(a.dx, b.dx), math.min(a.dy, b.dy)));
    final at = layout.origin + top * layout.scale;
    // 원본 픽셀 하나가 화면에서 몇 픽셀인가.
    final fontScale = layout.scale / editor.sourcePerOutput;
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: _TextOverlay(
        key: ObjectKey(edit),
        edit: edit,
        fontScale: fontScale,
        maxWidth: math.max(120, box.width - at.dx - AppSpacing.md),
        onChanged: editor.setText,
        onCommit: editor.commitText,
      ),
    );
  }

  /// 자르기 영역 아래의 `취소 | 적용`. 아래에 자리가 없으면 위, 위에도 없으면 영역 안쪽 아래에 둔다.
  Widget _cropBar(Rect crop, ({double scale, Offset origin}) layout, Size box) {
    final l10n = AppLocalizations.of(context);
    final area = _onScreen(editor.preview, editor.sourceSize, crop, layout.scale, layout.origin);
    const height = 52.0, gap = 10.0, badge = 30.0;
    var top = area.bottom + gap;
    // 위로 갈 때는 크기 배지를 가리지 않게 그만큼 더 올린다.
    if (top + height > box.height) top = area.top - badge - height - gap;
    if (top < 0) top = area.bottom - height - gap;
    // 확대해서 영역이 화면 밖에 있어도 단추는 캔버스 안에 둔다.
    top = math.max(0.0, math.min(top, box.height - height));
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      height: height,
      child: Align(
        // 영역의 가운데를 따라가되 캔버스를 벗어나지 않는다.
        alignment: Alignment((area.center.dx / box.width * 2 - 1).clamp(-1.0, 1.0), 0),
        child: Material(
          elevation: 3,
          borderRadius: BorderRadius.circular(AppRadius.button),
          color: Theme.of(context).colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton.icon(onPressed: editor.cancelCrop, icon: const AppIcon(AppIcons.close), label: Text(l10n.commonCancel)),
                const SizedBox(width: AppSpacing.sm),
                FilledButton.icon(onPressed: editor.applyCrop, icon: const AppIcon(AppIcons.check), label: Text(l10n.editorCropApply)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 글자를 쓰는 입력 칸. 한글 입력기가 동작하도록 진짜 `TextField`를 쓴다.
class _TextOverlay extends StatefulWidget {
  const _TextOverlay({
    super.key,
    required this.edit,
    required this.fontScale,
    required this.maxWidth,
    required this.onChanged,
    required this.onCommit,
  });

  final TextEdit edit;
  final double fontScale;
  final double maxWidth;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;

  @override
  State<_TextOverlay> createState() => _TextOverlayState();
}

class _TextOverlayState extends State<_TextOverlay> {
  late final _controller = TextEditingController(text: widget.edit.text)
    ..selection = TextSelection.collapsed(offset: widget.edit.text.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shape = widget.edit.annotation;
    final style = shape.textStyle(scale: widget.fontScale);
    final fontSize = style.fontSize!;
    final boxColor = shape.boxColor;
    // 그림이 글자를 그릴 때와 같은 안쪽 여백.
    final padding = boxColor == null ? EdgeInsets.zero : EdgeInsets.symmetric(horizontal: fontSize * 0.3, vertical: fontSize * 0.15);
    // 배경이 없으면 빈 칸도 쓸 자리로 보이게 넉넉히 둔다. 배경이 있으면 결과의 배경 크기와 맞아야 한다.
    final minWidth = fontSize * (boxColor == null ? 4 : 0.6);
    return CustomPaint(
      foregroundPainter: const _TextBoxPainter(),
      child: DecoratedBox(
        decoration: BoxDecoration(color: boxColor, borderRadius: BorderRadius.circular(fontSize * 0.2)),
        child: Padding(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: math.min(minWidth, widget.maxWidth), maxWidth: widget.maxWidth),
            child: IntrinsicWidth(
              child: TextField(
                controller: _controller,
                autofocus: true,
                maxLines: null,
                style: style,
                cursorColor: shape.textColor,
                decoration: const InputDecoration.collapsed(hintText: null),
                onChanged: widget.onChanged,
                // 다른 곳을 누르면 쓰던 글자를 놓는다 (색·크기 단추를 누를 때도 그렇다).
                onTapOutside: (_) => widget.onCommit(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 캔버스 오른쪽 아래의 `− 75% + 맞춤`. 숫자를 누르면 100%.
class _ZoomChip extends StatelessWidget {
  const _ZoomChip({required this.viewport});

  final EditorViewport viewport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mod = Platform.isMacOS ? '⌘' : 'Ctrl+';
    const compact = ButtonStyle(
      visualDensity: VisualDensity(horizontal: -3, vertical: -3),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppSpacing.sm)),
    );
    return Material(
      elevation: 2,
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.button),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '${l10n.editorZoomOut} ($mod−)',
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              icon: const AppIcon(AppIcons.zoomOut),
              onPressed: viewport.canZoomOut ? viewport.zoomOut : null,
            ),
            Tooltip(
              message: '${l10n.editorZoomActual} (${mod}1)',
              child: TextButton(
                style: compact,
                onPressed: viewport.actualSize,
                child: Text(
                  '${(viewport.zoom * 100).round()}%',
                  style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
            ),
            IconButton(
              tooltip: '${l10n.editorZoomIn} ($mod+)',
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              icon: const AppIcon(AppIcons.add),
              onPressed: viewport.canZoomIn ? viewport.zoomIn : null,
            ),
            Tooltip(
              message: '${l10n.editorZoomFitTooltip} (${mod}0)',
              child: TextButton(
                style: compact,
                onPressed: viewport.isFit ? null : viewport.fit,
                child: Text(l10n.editorZoomFit),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 원본 좌표의 사각형이 화면에서 차지하는 곳.
Rect _onScreen(EditDocument document, Size source, Rect rect, double scale, Offset origin) => Rect.fromPoints(
      origin + document.toOutput(rect.topLeft, source) * scale,
      origin + document.toOutput(rect.bottomRight, source) * scale,
    );

/// 글자 영역을 알리는 점선 상자. 글자에 붙지 않게 조금 바깥에 그리고, 어떤 그림 위에서도 보이게 흰 선을 깐다.
void _paintTextBox(Canvas canvas, Rect text) {
  const dash = 5.0, gap = 4.0;
  final box = text.inflate(4);
  final line = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  canvas.drawRect(box, line);
  line.color = _DocumentPainter._blue;
  for (final side in [
    (box.topLeft, box.topRight),
    (box.topRight, box.bottomRight),
    (box.bottomRight, box.bottomLeft),
    (box.bottomLeft, box.topLeft),
  ]) {
    final (from, to) = side;
    final length = (to - from).distance;
    if (length == 0) continue;
    final step = (to - from) / length;
    for (var at = 0.0; at < length; at += dash + gap) {
      canvas.drawLine(from + step * at, from + step * math.min(at + dash, length), line);
    }
  }
}

/// 입력 칸 둘레의 점선 상자. 칸이 있는 동안에만 보이고 결과 이미지에는 들어가지 않는다.
class _TextBoxPainter extends CustomPainter {
  const _TextBoxPainter();

  @override
  void paint(Canvas canvas, Size size) => _paintTextBox(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(_TextBoxPainter oldDelegate) => false;
}

class _DocumentPainter extends CustomPainter {
  const _DocumentPainter({
    required this.source,
    required this.document,
    required this.selected,
    required this.hidden,
    required this.matches,
    required this.crop,
    required this.cropSize,
    required this.badgeStyle,
    required this.scale,
    required this.crisp,
    required this.origin,
    required this.checkerLight,
    required this.checkerDark,
  });

  static const _square = 8.0;

  /// 앵커: 캡처 오버레이와 같은 10px 흰 사각형에 파란 테두리.
  static const _anchor = 10.0;
  static const _blue = Color(0xFF007AFF);

  final ui.Image source;
  final EditDocument document;
  final Annotation? selected;

  /// 입력 칸이 대신 보여 주는 글자의 순번.
  final int? hidden;

  /// 찾은 글자의 자리(원본 좌표).
  final List<Rect> matches;

  /// 자르는 중이면 고른 영역(원본 좌표)과, 적용했을 때의 크기.
  final Rect? crop;
  final Size cropSize;
  final TextStyle badgeStyle;
  final double scale;
  final bool crisp;
  final Offset origin;
  final Color checkerLight;
  final Color checkerDark;

  @override
  void paint(Canvas canvas, Size size) {
    final sourceSize = Size(source.width.toDouble(), source.height.toDouble());
    final image = document.outputSize(sourceSize) * scale;

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.clipRect(Offset.zero & image);
    // 투명한 부분(원형 캡처의 바깥)이 보이도록 체크무늬를 깐다.
    canvas.drawRect(Offset.zero & image, Paint()..color = checkerLight);
    final dark = Paint()..color = checkerDark;
    // 크게 확대하면 칸이 수백만 개가 되므로 보이는 칸만 그린다.
    final visible = (Offset.zero & image).intersect(-origin & size);
    if (!visible.isEmpty) {
      for (var row = (visible.top / _square).floor(); row * _square < visible.bottom; row++) {
        var column = (visible.left / _square).floor();
        if ((column + row).isOdd) column++;
        for (; column * _square < visible.right; column += 2) {
          canvas.drawRect(Rect.fromLTWH(column * _square, row * _square, _square, _square), dark);
        }
      }
    }
    canvas.scale(scale);
    paintDocument(
      canvas,
      source,
      document,
      filterQuality: crisp ? FilterQuality.none : FilterQuality.medium,
      hidden: hidden == null ? const {} : {hidden!},
    );
    canvas.restore();

    for (final match in matches) {
      final box = _onScreen(document, sourceSize, match, scale, origin).inflate(3);
      // 어떤 그림 위에서도 보이게 흰 선을 깐다.
      final line = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawRect(box, line);
      canvas.drawRect(
        box,
        line
          ..color = _blue
          ..strokeWidth = 1.5,
      );
    }

    // 앵커는 이미지 가장자리에서 잘리지 않게 자르기 밖에서, 확대와 무관한 크기로 그린다.
    final area = crop;
    if (area != null) _paintCrop(canvas, Offset.zero & image, _onScreen(document, sourceSize, area, scale, origin), size);
    final shape = selected;
    if (shape == null) return;
    Offset onScreen(Offset p) => origin + document.toOutput(p, sourceSize) * scale;
    final edge = Paint()
      ..color = _blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (shape.kind == ShapeKind.pen) {
      canvas.drawRect(Rect.fromPoints(onScreen(shape.bounds.topLeft), onScreen(shape.bounds.bottomRight)), edge..strokeWidth = 0.75);
      edge.strokeWidth = 1.5;
    }
    if (shape.kind == ShapeKind.mosaic || shape.kind == ShapeKind.blur) {
      final path = Path()
        ..addPolygon([for (final c in [shape.bounds.topLeft, shape.bounds.topRight, shape.bounds.bottomRight, shape.bounds.bottomLeft]) onScreen(c)], true);
      canvas.drawPath(path, edge..strokeWidth = 1);
      edge.strokeWidth = 1.5;
    }
    if (shape.kind == ShapeKind.text) {
      // 글자는 앵커 대신 점선 상자로 고른 것을 보여 준다 (입력 칸과 같은 모양). 90° 단위로만 돌므로 늘 반듯한 사각형이다.
      _paintTextBox(canvas, Rect.fromPoints(onScreen(shape.outline[0]), onScreen(shape.outline[2])));
    }
    if (shape.kind == ShapeKind.number) {
      // 번호 스티커는 앵커 대신 파란 고리로 고른 것을 보여 준다.
      final center = onScreen(shape.points.first);
      final radius = (onScreen(shape.points.first + Offset(shape.diameter / 2, 0)) - center).distance;
      canvas.drawCircle(center, radius + 3, edge);
    }
    for (final handle in shape.handles) {
      _paintAnchor(canvas, onScreen(handle), edge);
    }
  }

  void _paintAnchor(Canvas canvas, Offset center, Paint edge) {
    final box = Rect.fromCenter(center: center, width: _anchor, height: _anchor);
    canvas.drawRect(box, Paint()..color = Colors.white);
    canvas.drawRect(box, edge);
  }

  /// 캡처할 때의 선택 오버레이와 같은 모양: 바깥 45% 어둡게, 흰 1.5px 테두리, 앵커 8개, 왼쪽 위 크기 배지.
  void _paintCrop(Canvas canvas, Rect image, Rect area, Size size) {
    final whole = image.shift(origin);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(whole)
        ..addRect(area),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );
    canvas.drawRect(
      area,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final edge = Paint()
      ..color = _blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final (dx, dy) in boxHandles) {
      _paintAnchor(canvas, Offset(area.center.dx + dx * area.width / 2, area.center.dy + dy * area.height / 2), edge);
    }

    final text = TextPainter(
      text: TextSpan(
        text: '${cropSize.width.round()} × ${cropSize.height.round()}',
        style: badgeStyle,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    const gap = _anchor / 2 + 3;
    var top = area.top - text.height - 4 - gap;
    // 위에 자리가 없으면 영역 안쪽에 둔다.
    if (top < 0) top = area.top + gap;
    final left = math.max(0.0, math.min(area.left, size.width - text.width - 12));
    final badge = Rect.fromLTWH(left, top, text.width + 12, text.height + 4);
    canvas.drawRect(badge, Paint()..color = const Color(0xC8141414));
    text.paint(canvas, badge.topLeft + const Offset(6, 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_DocumentPainter old) =>
      old.source != source ||
      old.document != document ||
      old.selected != selected ||
      old.hidden != hidden ||
      !listEquals(old.matches, matches) ||
      old.crop != crop ||
      old.cropSize != cropSize ||
      old.badgeStyle != badgeStyle ||
      old.scale != scale ||
      old.crisp != crisp ||
      old.origin != origin ||
      old.checkerLight != checkerLight ||
      old.checkerDark != checkerDark;
}
