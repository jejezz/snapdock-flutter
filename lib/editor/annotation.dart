import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/app_theme.dart';

/// 그려 넣는 도형의 종류.
enum ShapeKind {
  rect,
  ellipse,
  arrow,
  line,
  pen,

  /// 굵고 반투명한 직선. 아래 그림에 곱해서 글자가 비쳐 보인다.
  highlighter,

  /// 번호가 적힌 동그라미. 점 하나로 놓는다.
  number,

  /// 글자. 점 하나(왼쪽 위)로 놓고, 크기는 굵기 단계, 배경은 채우기로 고른다.
  text,

  /// 영역을 네모 칸으로 뭉갠다. 개인정보를 가리는 데 쓴다.
  mosaic,

  /// 영역을 흐리게 한다.
  blur;

  /// 색을 고르는 도형인가. 모자이크와 흐리게는 그림을 가공할 뿐이라 색이 없다.
  bool get hasColor => this != mosaic && this != blur;

  /// 두 끝점으로 다루는가 (화살표, 직선, 형광펜).
  bool get isSegment => this == arrow || this == line || this == highlighter;

  /// 채우기를 고를 수 있는가. 글자에서는 배경 상자다.
  bool get fillable => this == rect || this == ellipse || this == text;
}

/// 선 굵기. 값은 원본 이미지의 픽셀이다.
enum StrokeSize {
  thin(2),
  medium(4),
  thick(8);

  const StrokeSize(this.pixels);
  final double pixels;

  /// 번호 스티커의 지름(원본 픽셀).
  double get badge => switch (this) {
        thin => 28,
        medium => 40,
        thick => 60,
      };

  /// 글자 크기(원본 픽셀).
  double get fontSize => switch (this) {
        thin => 20,
        medium => 32,
        thick => 52,
      };

  /// 모자이크 한 칸의 변(원본 픽셀). 강도 단계가 높을수록 크다.
  double get mosaicBlock => switch (this) {
        thin => 10,
        medium => 18,
        thick => 32,
      };

  /// 흐리게 할 때의 번짐 정도(가우시안 표준편차, 원본 픽셀).
  double get blurSigma => switch (this) {
        thin => 5,
        medium => 9,
        thick => 16,
      };
}

enum FillStyle { none, translucent, solid }

@immutable
class ShapeStyle {
  const ShapeStyle({this.color = defaultColor, this.width = StrokeSize.medium, this.fill = FillStyle.none});

  static const defaultColor = Color(0xFFE24B4A);

  /// 형광펜은 노랑으로 시작한다. 빨강으로 곱하면 글자가 붉게 물든다.
  static const highlighter = ShapeStyle(color: Color(0xFFF2D335));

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

/// 색 위에 올리는 글자색: 바탕이 밝으면 검정, 어두우면 흰색.
Color readableOn(Color background) => background.computeLuminance() > 0.55 ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

/// 상자 모양의 앵커 8개가 어느 변을 움직이는지 (캡처 오버레이와 같은 순서).
const boxHandles = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)];

/// 도형 하나. 좌표는 모두 **원본 이미지**의 픽셀이라서, 회전·반전은 이미지와 도형에 함께 걸린다.
@immutable
class Annotation {
  Annotation({
    required this.kind,
    required List<Offset> points,
    this.style = const ShapeStyle(),
    this.value,
    this.text,
    this.thickness,
    this.turns = 0,
    this.mirrored = false,
  })  : assert(points.isNotEmpty),
        points = List.unmodifiable(points);

  final ShapeKind kind;

  /// 펜은 지나간 점들, 번호 스티커는 가운데 한 점, 글자는 왼쪽 위 한 점, 나머지는 [시작, 끝] 두 점.
  final List<Offset> points;
  final ShapeStyle style;

  /// 번호 스티커의 번호.
  final int? value;

  /// 글자의 내용.
  final String? text;

  /// 굵기 단계 대신 쓰는 형광펜의 굵기(원본 픽셀). 찾은 글자의 높이에 맞춘 것만 가지며, 굵기 단계를 바꾸면 없어진다.
  final double? thickness;

  /// 글자를 놓을 때 이미지가 돌아가 있던 정도. 글자는 그때 화면에서 똑바로 보이게 놓이고, 나중에
  /// 이미지를 돌리거나 뒤집으면 그만큼 함께 돈다.
  final int turns;
  final bool mirrored;

  /// 번호 스티커의 지름.
  double get diameter => style.width.badge;

  /// 선의 실제 굵기. 형광펜은 같은 굵기 단계라도 네 배로 굵다.
  double get strokeWidth => thickness ?? (kind == ShapeKind.highlighter ? style.width.pixels * 4 : style.width.pixels);

  // ---- 글자: 놓을 때의 화면 방향(지역 좌표)과 원본 좌표 사이의 변환 ----

  /// 원본의 벡터를 글자의 지역 좌표(놓을 때의 화면 방향)로 보내는 2×2: x' = a·x + c·y, y' = b·x + d·y.
  (double a, double b, double c, double d) get _toLocal {
    final (cos, sin) = switch (turns % 4) {
      0 => (1.0, 0.0),
      1 => (0.0, 1.0),
      2 => (-1.0, 0.0),
      _ => (0.0, -1.0),
    };
    final mirror = mirrored ? -1.0 : 1.0;
    return (cos * mirror, sin * mirror, -sin, cos);
  }

  Offset _local(Offset sourceVector) {
    final (a, b, c, d) = _toLocal;
    return Offset(a * sourceVector.dx + c * sourceVector.dy, b * sourceVector.dx + d * sourceVector.dy);
  }

  /// 회전만 하는 변환이라 역은 전치다.
  Offset _source(Offset local) {
    final (a, b, c, d) = _toLocal;
    return Offset(a * local.dx + b * local.dy, c * local.dx + d * local.dy);
  }

  static final _sizes = <String, Size>{};

  /// 글자 상자의 크기(지역 좌표): 글자와 배경의 안쪽 여백. 같은 것을 자주 재므로 기억해 둔다.
  Size get textSize {
    final key = '${style.width.fontSize}|${style.fill != FillStyle.none}|$text';
    final known = _sizes[key];
    if (known != null) return known;
    final painter = _textPainter()..layout();
    final size = Size(painter.width + 2 * _padX, painter.height + 2 * _padY);
    painter.dispose();
    if (_sizes.length > 200) _sizes.clear();
    return _sizes[key] = size;
  }

  double get _padX => style.fill == FillStyle.none ? 0 : style.width.fontSize * 0.3;
  double get _padY => style.fill == FillStyle.none ? 0 : style.width.fontSize * 0.15;

  /// 글자색: 배경을 채우면 그 위에서 읽히는 색, 아니면 고른 색.
  Color get textColor => style.fill == FillStyle.solid ? readableOn(style.color) : style.color;

  /// 배경 상자의 색. 없으면 null.
  Color? get boxColor => switch (style.fill) {
        FillStyle.none => null,
        FillStyle.translucent => style.color.withValues(alpha: style.color.a * ShapeStyle.translucentAlpha),
        FillStyle.solid => style.color,
      };

  /// 화면 글자 크기에 [scale]을 곱한 글자 모양. 입력 칸과 그림이 같은 모양을 쓴다.
  TextStyle textStyle({double scale = 1}) => TextStyle(
        color: textColor,
        fontSize: style.width.fontSize * scale,
        fontWeight: FontWeight.w700,
        height: 1.25,
        fontFamily: AppFonts.family,
        fontFamilyFallback: AppFonts.fallback,
      );

  TextPainter _textPainter() => TextPainter(
        // 빈 글자도 한 줄 높이는 있다.
        text: TextSpan(text: (text ?? '').isEmpty ? ' ' : text, style: textStyle()),
        textDirection: TextDirection.ltr,
      );

  /// 글자 상자의 네 모서리(원본 좌표).
  List<Offset> get outline {
    final size = textSize;
    return [for (final corner in [Offset.zero, Offset(size.width, 0), Offset(size.width, size.height), Offset(0, size.height)]) points.first + _source(corner)];
  }

  Rect get bounds {
    if (kind == ShapeKind.number) return Rect.fromCircle(center: points.first, radius: diameter / 2);
    if (kind == ShapeKind.text) return Rect.fromPoints(_boundsOf(outline).topLeft, _boundsOf(outline).bottomRight);
    return _boundsOf(points);
  }

  static Rect _boundsOf(List<Offset> points) {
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
    // 번호 스티커는 크기를 바꾸지 않는다(굵기 단계로 고른다). 선택은 화면의 고리로 보여 준다.
    if (kind == ShapeKind.number || kind == ShapeKind.text) return const [];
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

  Annotation copyWith({List<Offset>? points, ShapeStyle? style, String? text}) => Annotation(
        kind: kind,
        points: points ?? this.points,
        style: style ?? this.style,
        value: value,
        text: text ?? this.text,
        thickness: style == null || style.width == this.style.width ? thickness : null,
        turns: turns,
        mirrored: mirrored,
      );

  Annotation moved(Offset delta) => copyWith(points: [for (final p in points) p + delta]);

  /// 앵커 [handle]을 [to]로 옮긴 모양. [constrain]이면 정사각형·정원, 45° 단위를 지킨다.
  Annotation resized(int handle, Offset to, {bool constrain = false}) {
    if (kind == ShapeKind.number || kind == ShapeKind.text) return this;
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
    final reach = tolerance + strokeWidth / 2;
    switch (kind) {
      case ShapeKind.number:
        return (point - points.first).distance <= diameter / 2 + tolerance;
      case ShapeKind.text:
        final size = textSize;
        return (Offset.zero & size).inflate(tolerance).contains(_local(point - points.first));
      case ShapeKind.mosaic:
      case ShapeKind.blur:
        // 속이 채워진 영역처럼 어디를 눌러도 잡힌다.
        return bounds.inflate(tolerance).contains(point);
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
      case ShapeKind.highlighter:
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

  /// 도형을 그린다. 모자이크와 흐리게는 아래 원본 그림이 필요해서 [source]를 받는다.
  void paint(Canvas canvas, {ui.Image? source}) {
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
      case ShapeKind.highlighter:
        // 곱하기로 그려서 아래 글자는 그대로 보이고 바탕만 물든다. 끝은 평평하게 자른다.
        canvas.drawLine(
          points.first,
          points.last,
          Paint()
            ..color = style.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.butt
            ..blendMode = BlendMode.multiply,
        );
      case ShapeKind.number:
        _paintNumber(canvas);
      case ShapeKind.text:
        _paintText(canvas);
      case ShapeKind.mosaic:
        if (source != null) _paintMosaic(canvas, source);
      case ShapeKind.blur:
        if (source != null) _paintBlur(canvas, source);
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

  /// 영역 안의 원본을 [StrokeSize.mosaicBlock] 칸으로 뭉갠다. 원본을 칸 수만큼의 작은 그림으로 줄여(칸마다 평균)
  /// 그것을 가까운 점으로 다시 키워 그린다. 칸은 원본 픽셀 기준이라 화면 배율과 상관없이 결과와 같다.
  /// 아래에 이미 그린 도형은 이 영역에서 함께 가려진다.
  void _paintMosaic(Canvas canvas, ui.Image source) {
    final image = Offset.zero & Size(source.width.toDouble(), source.height.toDouble());
    final region = bounds.intersect(image);
    if (region.width < 1 || region.height < 1) return;
    final block = style.width.mosaicBlock;
    final cols = (region.width / block).ceil(), rows = (region.height / block).ceil();
    // 칸 수만큼 덮는 원본 조각. 이미지 끝을 넘으면 끝까지만 쓴다.
    final piece = Rect.fromLTWH(
      region.left,
      region.top,
      math.min(cols * block, image.right - region.left),
      math.min(rows * block, image.bottom - region.top),
    );
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      source,
      piece,
      Rect.fromLTWH(0, 0, cols.toDouble(), rows.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final tiny = picture.toImageSync(cols, rows);
    picture.dispose();
    canvas.save();
    canvas.clipRect(region);
    canvas.drawImageRect(tiny, Rect.fromLTWH(0, 0, cols.toDouble(), rows.toDouble()), piece, Paint()..filterQuality = FilterQuality.none);
    canvas.restore();
    tiny.dispose();
  }

  /// 영역 안의 원본을 흐리게 그린다. 가장자리가 번진 색을 끌어오도록 영역보다 조금 넓게 흐린 뒤 영역으로 자른다.
  void _paintBlur(Canvas canvas, ui.Image source) {
    final image = Offset.zero & Size(source.width.toDouble(), source.height.toDouble());
    final region = bounds.intersect(image);
    if (region.width < 1 || region.height < 1) return;
    final sigma = style.width.blurSigma;
    final layer = region.inflate(sigma * 3).intersect(image);
    canvas.save();
    canvas.clipRect(region);
    canvas.saveLayer(layer, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp));
    canvas.drawImageRect(source, layer, layer, Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
    canvas.restore();
  }

  void _paintText(Canvas canvas) {
    if ((text ?? '').isEmpty) return;
    final (a, b, c, d) = _toLocal;
    canvas.save();
    canvas.translate(points.first.dx, points.first.dy);
    // 지역 좌표에서 원본 좌표로: 놓을 때 화면에서 똑바로 보이도록 이미지의 변환을 거꾸로 건다.
    canvas.transform(Float64List.fromList([a, c, 0, 0, b, d, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
    final size = textSize;
    final box = boxColor;
    if (box != null) {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(style.width.fontSize * 0.2)), Paint()..color = box);
    }
    final painter = _textPainter();
    painter.layout();
    painter.paint(canvas, Offset(_padX, _padY));
    painter.dispose();
    canvas.restore();
  }

  void _paintNumber(Canvas canvas) {
    final center = points.first, radius = diameter / 2;
    canvas.drawCircle(center, radius, Paint()..color = style.color);
    // 어떤 바탕에서도 보이게 흰 테두리를 두른다.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = diameter * 0.06,
    );
    final text = '${value ?? 0}';
    final scale = switch (text.length) { 1 => 0.58, 2 => 0.48, _ => 0.38 };
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: readableOn(style.color),
          fontSize: diameter * scale,
          fontWeight: FontWeight.w800,
          fontFamily: AppFonts.family,
          fontFamilyFallback: AppFonts.fallback,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
    painter.dispose();
  }

  Map<String, Object> toJson() => {
        'kind': kind.name,
        'points': [
          for (final p in points) ...[p.dx, p.dy],
        ],
        ...style.toJson(),
        'value': ?value,
        'text': ?text,
        'thickness': ?thickness,
        if (turns != 0) 'turns': turns,
        if (mirrored) 'mirrored': true,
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
      value: json['value'] as int?,
      text: json['text'] as String?,
      thickness: (json['thickness'] as num?)?.toDouble(),
      turns: json['turns'] as int? ?? 0,
      mirrored: json['mirrored'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Annotation &&
      other.kind == kind &&
      other.style == style &&
      other.value == value &&
      other.text == text &&
      other.thickness == thickness &&
      other.turns == turns &&
      other.mirrored == mirrored &&
      listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(kind, style, value, text, thickness, turns, mirrored, Object.hashAll(points));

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
