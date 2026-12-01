import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 그려 넣는 도형의 종류.
enum ShapeKind {
  rect,
  ellipse,
  arrow,
  line,
  pen;

  /// 두 끝점으로 다루는가 (화살표, 직선).
  bool get isSegment => this == arrow || this == line;

  /// 채우기를 고를 수 있는가.
  bool get fillable => this == rect || this == ellipse;
}

/// 선 굵기. 값은 원본 이미지의 픽셀이다.
enum StrokeSize {
  thin(2),
  medium(4),
  thick(8);

  const StrokeSize(this.pixels);
  final double pixels;
}

enum FillStyle { none, translucent, solid }

@immutable
class ShapeStyle {
  const ShapeStyle({this.color = defaultColor, this.width = StrokeSize.medium, this.fill = FillStyle.none});

  static const defaultColor = Color(0xFFE24B4A);

  /// 반투명 채우기의 불투명도.
  static const translucentAlpha = 0.25;

  final Color color;
  final StrokeSize width;
  final FillStyle fill;

  ShapeStyle copyWith({Color? color, StrokeSize? width, FillStyle? fill}) =>
      ShapeStyle(color: color ?? this.color, width: width ?? this.width, fill: fill ?? this.fill);

  Map<String, Object> toJson() => {'color': color.toARGB32(), 'width': width.name, 'fill': fill.name};

  /// 모르는 값은 기본값으로 읽는다.
  static ShapeStyle fromJson(Map<String, Object?> json) => ShapeStyle(
        color: json['color'] is int ? Color(json['color']! as int) : defaultColor,
        width: StrokeSize.values.asNameMap()[json['width']] ?? StrokeSize.medium,
        fill: FillStyle.values.asNameMap()[json['fill']] ?? FillStyle.none,
      );

  @override
  bool operator ==(Object other) => other is ShapeStyle && other.color == color && other.width == width && other.fill == fill;

  @override
  int get hashCode => Object.hash(color, width, fill);
}

/// 상자 모양의 앵커 8개가 어느 변을 움직이는지 (캡처 오버레이와 같은 순서).
const boxHandles = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)];

/// 도형 하나. 좌표는 모두 **원본 이미지**의 픽셀이라서, 회전·반전은 이미지와 도형에 함께 걸린다.
@immutable
class Annotation {
  Annotation({required this.kind, required List<Offset> points, this.style = const ShapeStyle()})
      : assert(points.isNotEmpty),
        points = List.unmodifiable(points);

  final ShapeKind kind;

  /// 펜은 지나간 점들, 나머지는 [시작, 끝] 두 점.
  final List<Offset> points;
  final ShapeStyle style;

  Rect get bounds {
    var left = points.first.dx, right = left, top = points.first.dy, bottom = top;
    for (final p in points) {
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      top = math.min(top, p.dy);
      bottom = math.max(bottom, p.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// 크기를 바꾸는 앵커의 위치. 화살표·직선은 두 끝, 나머지는 둘러싼 상자의 8곳.
  List<Offset> get handles {
    if (kind.isSegment) return points;
    final r = bounds;
    return [
      for (final (dx, dy) in boxHandles)
        Offset(
          dx < 0 ? r.left : (dx > 0 ? r.right : r.center.dx),
          dy < 0 ? r.top : (dy > 0 ? r.bottom : r.center.dy),
        ),
    ];
  }

  Annotation copyWith({List<Offset>? points, ShapeStyle? style}) =>
      Annotation(kind: kind, points: points ?? this.points, style: style ?? this.style);

  Annotation moved(Offset delta) => copyWith(points: [for (final p in points) p + delta]);

  /// 앵커 [handle]을 [to]로 옮긴 모양. [constrain]이면 정사각형·정원, 45° 단위를 지킨다.
  Annotation resized(int handle, Offset to, {bool constrain = false}) {
    if (kind.isSegment) {
      final other = points[1 - handle];
      final end = constrain ? constrainEnd(kind, other, to) : to;
      return copyWith(points: handle == 0 ? [end, other] : [other, end]);
    }
    final old = bounds;
    final (dx, dy) = boxHandles[handle];
    var target = to;
    // 모서리를 Shift로 끌면 맞은편 모서리를 붙잡고 정사각형을 지킨다.
    if (constrain && dx != 0 && dy != 0 && kind != ShapeKind.pen) {
      target = constrainEnd(kind, Offset(dx < 0 ? old.right : old.left, dy < 0 ? old.bottom : old.top), to);
    }
    final left = dx < 0 ? target.dx : old.left;
    final right = dx > 0 ? target.dx : old.right;
    final top = dy < 0 ? target.dy : old.top;
    final bottom = dy > 0 ? target.dy : old.bottom;
    if (kind != ShapeKind.pen) return copyWith(points: [Offset(left, top), Offset(right, bottom)]);
    // 펜은 점들을 새 상자에 비례해 옮긴다. 반대쪽으로 넘기면 뒤집힌다. 폭이 0이면 그 방향은 그대로 둔다.
    double map(double v, double from, double length, double start, double end) =>
        length == 0 ? v : start + (v - from) / length * (end - start);
    return copyWith(
      points: [
        for (final p in points)
          Offset(map(p.dx, old.left, old.width, left, right), map(p.dy, old.top, old.height, top, bottom)),
      ],
    );
  }

  /// [point]가 이 도형 위인가. 속이 빈 상자·타원은 테두리만 잡힌다. [tolerance]는 여유(원본 픽셀).
  bool hits(Offset point, double tolerance) {
    final reach = tolerance + style.width.pixels / 2;
    switch (kind) {
      case ShapeKind.rect:
        final r = bounds;
        if (!r.inflate(reach).contains(point)) return false;
        if (style.fill != FillStyle.none) return true;
        final inner = r.deflate(reach);
        return inner.width <= 0 || inner.height <= 0 || !inner.contains(point);
      case ShapeKind.ellipse:
        final r = bounds;
        final rx = r.width / 2, ry = r.height / 2;
        if (rx < 1 || ry < 1) return r.inflate(reach).contains(point);
        final offset = point - r.center;
        final d = math.sqrt(math.pow(offset.dx / rx, 2) + math.pow(offset.dy / ry, 2));
        if (style.fill != FillStyle.none && d <= 1) return true;
        return (d - 1).abs() * math.min(rx, ry) <= reach;
      case ShapeKind.arrow:
        // 머리는 선보다 넓다.
        if ((point - points.last).distance <= math.max(reach, _headLength / 2 + tolerance)) return true;
        return _distanceToSegment(point, points.first, points.last) <= reach;
      case ShapeKind.line:
      case ShapeKind.pen:
        if (points.length == 1) return (point - points.first).distance <= reach;
        for (var i = 1; i < points.length; i++) {
          if (_distanceToSegment(point, points[i - 1], points[i]) <= reach) return true;
        }
        return false;
    }
  }

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final length = ab.distanceSquared;
    if (length == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / length).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  double get _headLength => math.max(style.width.pixels * 5, 12);

  void paint(Canvas canvas) {
    final stroke = Paint()
      ..color = style.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.width.pixels
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = style.fill == FillStyle.translucent
          ? style.color.withValues(alpha: style.color.a * ShapeStyle.translucentAlpha)
          : style.color;

    switch (kind) {
      case ShapeKind.rect:
        if (style.fill != FillStyle.none) canvas.drawRect(bounds, fill);
        canvas.drawRect(bounds, stroke..strokeJoin = StrokeJoin.miter);
      case ShapeKind.ellipse:
        if (style.fill != FillStyle.none) canvas.drawOval(bounds, fill);
        canvas.drawOval(bounds, stroke);
      case ShapeKind.line:
        canvas.drawLine(points.first, points.last, stroke);
      case ShapeKind.arrow:
        final from = points.first, tip = points.last;
        final length = (tip - from).distance;
        if (length == 0) return;
        final direction = (tip - from) / length;
        final head = math.min(_headLength, length);
        final base = tip - direction * head;
        final side = Offset(-direction.dy, direction.dx) * (head * 0.55);
        // 선은 머리의 밑변까지만 긋는다. 끝까지 그으면 뾰족한 끝이 뭉툭해진다.
        if (length > head) canvas.drawLine(from, base + direction, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo((base + side).dx, (base + side).dy)
            ..lineTo((base - side).dx, (base - side).dy)
            ..close(),
          Paint()..color = style.color,
        );
      case ShapeKind.pen:
        if (points.length == 1) {
          canvas.drawCircle(points.first, style.width.pixels / 2, Paint()..color = style.color);
          return;
        }
        // 점 사이의 가운데를 지나는 곡선으로 이어 꺾임을 부드럽게 한다.
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (var i = 1; i < points.length - 1; i++) {
          final middle = (points[i] + points[i + 1]) / 2;
          path.quadraticBezierTo(points[i].dx, points[i].dy, middle.dx, middle.dy);
        }
        path.lineTo(points.last.dx, points.last.dy);
        canvas.drawPath(path, stroke);
    }
  }

  Map<String, Object> toJson() => {
        'kind': kind.name,
        'points': [
          for (final p in points) ...[p.dx, p.dy],
        ],
        ...style.toJson(),
      };

  /// 모르는 종류(나중 버전의 도구)면 null.
  static Annotation? fromJson(Map<String, Object?> json) {
    final kind = ShapeKind.values.asNameMap()[json['kind']];
    final raw = json['points'];
    if (kind == null || raw is! List || raw.length < 2) return null;
    return Annotation(
      kind: kind,
      points: [for (var i = 0; i + 1 < raw.length; i += 2) Offset((raw[i] as num).toDouble(), (raw[i + 1] as num).toDouble())],
      style: ShapeStyle.fromJson(json),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Annotation && other.kind == kind && other.style == style && listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(kind, style, Object.hashAll(points));

  @override
  String toString() => 'Annotation(${kind.name}, $points)';
}

/// Shift를 누르고 끌 때의 끝점: 상자·타원은 정사각형, 직선·화살표는 45° 단위.
Offset constrainEnd(ShapeKind kind, Offset start, Offset end) {
  final d = end - start;
  if (kind.isSegment) {
    const step = math.pi / 4;
    final angle = (d.direction / step).round() * step;
    final unit = Offset.fromDirection(angle);
    // 마우스 위치를 그 방향에 내린 발까지.
    final length = d.dx * unit.dx + d.dy * unit.dy;
    return roundPoint(start + unit * length);
  }
  if (kind == ShapeKind.pen) return end;
  final side = math.max(d.dx.abs(), d.dy.abs());
  return start + Offset(d.dx < 0 ? -side : side, d.dy < 0 ? -side : side);
}

/// 좌표는 0.1 픽셀까지만 둔다 (저장하는 목록이 커지지 않게).
Offset roundPoint(Offset p) => Offset((p.dx * 10).roundToDouble() / 10, (p.dy * 10).roundToDouble() / 10);
