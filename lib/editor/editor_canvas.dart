import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'annotation.dart';
import 'edit_document.dart';
import 'edit_render.dart';
import 'editor_controller.dart';

/// 결과를 화면에 맞춰 가운데에 보여 주고, 마우스로 도형을 그리고 고치게 한다.
/// 실제 픽셀보다 크게 늘리지는 않는다.
class EditorCanvas extends StatefulWidget {
  const EditorCanvas({super.key, required this.editor});

  final EditorController editor;

  /// 화면에서의 크기(논리 픽셀): 도형을 잡는 여유, 앵커를 잡는 반지름, 끌기로 보는 거리.
  static const tolerance = 6.0;
  static const handleRadius = 9.0;
  static const slop = 3.0;

  @override
  State<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<EditorCanvas> {
  static const _padding = AppSpacing.lg;

  MouseCursor _cursor = SystemMouseCursors.basic;
  int? _pointer;

  EditorController get editor => widget.editor;

  /// 이미지가 화면의 어디에 얼마 크기로 놓이는가.
  ({double scale, Offset origin}) _layout(Size box) {
    final size = editor.outputSize;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final fit = math.min((box.width - _padding * 2) / size.width, (box.height - _padding * 2) / size.height);
    final scale = math.max(math.min(1 / pixelRatio, fit), 0.001);
    return (scale: scale, origin: Offset((box.width - size.width * scale) / 2, (box.height - size.height * scale) / 2));
  }

  Offset _toSource(Offset local, ({double scale, Offset origin}) layout) =>
      editor.document.transform.toSource((local - layout.origin) / layout.scale, editor.sourceSize);

  void _hover(Offset local, ({double scale, Offset origin}) layout) {
    final target = editor.targetAt(
      _toSource(local, layout),
      tolerance: EditorCanvas.tolerance / layout.scale,
      handleRadius: EditorCanvas.handleRadius / layout.scale,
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
    if (shape == null || shape.kind.isSegment) return SystemMouseCursors.precise;
    final transform = editor.document.transform;
    final from = transform.toOutput(shape.bounds.center, editor.sourceSize);
    final (dx, dy) = boxHandles[index];
    final to = transform.toOutput(shape.bounds.center + Offset(dx.toDouble(), dy.toDouble()), editor.sourceSize);
    final d = to - from;
    if (d.dx.abs() < 0.5) return SystemMouseCursors.resizeUpDown;
    if (d.dy.abs() < 0.5) return SystemMouseCursors.resizeLeftRight;
    return d.dx * d.dy > 0 ? SystemMouseCursors.resizeUpLeftDownRight : SystemMouseCursors.resizeUpRightDownLeft;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: LayoutBuilder(
        builder: (context, box) {
          final layout = _layout(box.biggest);
          return MouseRegion(
            cursor: _cursor,
            onHover: (event) => _hover(event.localPosition, layout),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (_pointer != null || event.buttons != kPrimaryButton) return;
                _pointer = event.pointer;
                editor.pointerDown(
                  _toSource(event.localPosition, layout),
                  tolerance: EditorCanvas.tolerance / layout.scale,
                  handleRadius: EditorCanvas.handleRadius / layout.scale,
                );
              },
              onPointerMove: (event) {
                if (event.pointer != _pointer) return;
                editor.pointerMove(
                  _toSource(event.localPosition, layout),
                  slop: EditorCanvas.slop / layout.scale,
                  constrain: HardwareKeyboard.instance.isShiftPressed,
                );
              },
              onPointerUp: (event) {
                if (event.pointer != _pointer) return;
                _pointer = null;
                editor.pointerUp();
                _hover(event.localPosition, layout);
              },
              onPointerCancel: (event) {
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
                  scale: layout.scale,
                  origin: layout.origin,
                  checkerLight: scheme.surface,
                  checkerDark: scheme.outlineVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DocumentPainter extends CustomPainter {
  const _DocumentPainter({
    required this.source,
    required this.document,
    required this.selected,
    required this.scale,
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
  final double scale;
  final Offset origin;
  final Color checkerLight;
  final Color checkerDark;

  @override
  void paint(Canvas canvas, Size size) {
    final sourceSize = Size(source.width.toDouble(), source.height.toDouble());
    final image = document.transform.outputSize(sourceSize) * scale;

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.clipRect(Offset.zero & image);
    // 투명한 부분(원형 캡처의 바깥)이 보이도록 체크무늬를 깐다.
    canvas.drawRect(Offset.zero & image, Paint()..color = checkerLight);
    final dark = Paint()..color = checkerDark;
    for (var row = 0; row * _square < image.height; row++) {
      for (var column = row % 2; column * _square < image.width; column += 2) {
        canvas.drawRect(Rect.fromLTWH(column * _square, row * _square, _square, _square), dark);
      }
    }
    canvas.scale(scale);
    paintDocument(canvas, source, document, filterQuality: FilterQuality.medium);
    canvas.restore();

    // 앵커는 이미지 가장자리에서 잘리지 않게 자르기 밖에서, 확대와 무관한 크기로 그린다.
    final shape = selected;
    if (shape == null) return;
    Offset onScreen(Offset p) => origin + document.transform.toOutput(p, sourceSize) * scale;
    final edge = Paint()
      ..color = _blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (shape.kind == ShapeKind.pen) {
      canvas.drawRect(Rect.fromPoints(onScreen(shape.bounds.topLeft), onScreen(shape.bounds.bottomRight)), edge..strokeWidth = 0.75);
      edge.strokeWidth = 1.5;
    }
    for (final handle in shape.handles) {
      final box = Rect.fromCenter(center: onScreen(handle), width: _anchor, height: _anchor);
      canvas.drawRect(box, Paint()..color = Colors.white);
      canvas.drawRect(box, edge);
    }
  }

  @override
  bool shouldRepaint(_DocumentPainter old) =>
      old.source != source ||
      old.document != document ||
      old.selected != selected ||
      old.scale != scale ||
      old.origin != origin ||
      old.checkerLight != checkerLight ||
      old.checkerDark != checkerDark;
}
