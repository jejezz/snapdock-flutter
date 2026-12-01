import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'annotation.dart';

/// 원본에 적용하는 변형. 먼저 좌우로 뒤집고([flipped]), 그다음 시계 방향으로 [quarterTurns]번 돌린다.
/// 회전과 반전을 몇 번 어떤 순서로 해도 이 8가지 상태 중 하나가 된다.
@immutable
class ImageTransform {
  const ImageTransform({this.quarterTurns = 0, this.flipped = false});

  static const identity = ImageTransform();

  /// 0..3
  final int quarterTurns;
  final bool flipped;

  bool get isIdentity => quarterTurns == 0 && !flipped;

  // 아래 네 가지는 모두 "지금 화면에 보이는 그림"을 기준으로 한다.
  ImageTransform rotatedRight() => _of(quarterTurns + 1, flipped);
  ImageTransform rotatedLeft() => _of(quarterTurns - 1, flipped);
  ImageTransform flippedHorizontally() => _of(-quarterTurns, !flipped);
  ImageTransform flippedVertically() => _of(2 - quarterTurns, !flipped);

  static ImageTransform _of(int turns, bool flipped) => ImageTransform(quarterTurns: turns % 4, flipped: flipped);

  /// 크기가 [source]인 원본에 적용한 결과의 크기.
  Size outputSize(Size source) => quarterTurns.isOdd ? Size(source.height, source.width) : source;

  /// 원본 좌표를 결과 좌표로 보내는 4×4 행렬(열 우선). 값이 정수라 픽셀이 어긋나지 않는다.
  Float64List matrix(Size source) {
    final (cos, sin) = switch (quarterTurns) {
      0 => (1.0, 0.0),
      1 => (0.0, 1.0),
      2 => (-1.0, 0.0),
      _ => (0.0, -1.0),
    };
    final mirror = flipped ? -1.0 : 1.0;
    // x' = a·x + c·y + tx,  y' = b·x + d·y + ty
    final a = cos * mirror, b = sin * mirror, c = -sin, d = cos;
    final out = outputSize(source);
    final tx = out.width / 2 - (a * source.width / 2 + c * source.height / 2);
    final ty = out.height / 2 - (b * source.width / 2 + d * source.height / 2);
    return Float64List.fromList([a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]);
  }

  /// [matrix]의 반대: 결과 좌표의 점이 원본의 어디인가.
  Offset toSource(Offset output, Size source) {
    final m = matrix(source);
    final x = output.dx - m[12], y = output.dy - m[13];
    // 회전·반전만 하는 행렬이라 역행렬은 전치행렬이다.
    return Offset(m[0] * x + m[1] * y, m[4] * x + m[5] * y);
  }

  /// 원본의 점이 결과에서 어디인가.
  Offset toOutput(Offset point, Size source) {
    final m = matrix(source);
    return Offset(m[0] * point.dx + m[4] * point.dy + m[12], m[1] * point.dx + m[5] * point.dy + m[13]);
  }

  @override
  bool operator ==(Object other) => other is ImageTransform && other.quarterTurns == quarterTurns && other.flipped == flipped;

  @override
  int get hashCode => Object.hash(quarterTurns, flipped);

  @override
  String toString() => 'ImageTransform(turns: $quarterTurns, flipped: $flipped)';
}

/// 원본 위에 쌓은 편집 내용. 결과 PNG는 원본에 이 문서를 그린 것이라 언제든 다시 고치거나 되돌릴 수 있다.
///
/// 적용 순서는 **자르기 → 크기 조절 → 회전·반전**이다. 자르기와 크기는 원본의 축을 기준으로 적어 두어서,
/// 어떤 순서로 편집해도 회전이 가로세로를 알아서 바꾼다.
@immutable
class EditDocument {
  const EditDocument({
    this.transform = ImageTransform.identity,
    this.shapes = const [],
    this.crop,
    this.scaleX = 1,
    this.scaleY = 1,
  });

  /// 결과의 한 변이 가질 수 있는 최대 픽셀.
  static const maxSide = 10000;

  final ImageTransform transform;

  /// 그린 순서(뒤의 것이 위에 온다). 바꿀 때는 새 목록을 만든다.
  final List<Annotation> shapes;

  /// 남길 영역(원본 픽셀, 정수 좌표). null이면 전체.
  final Rect? crop;

  /// 원본의 가로·세로 방향 배율.
  final double scaleX;
  final double scaleY;

  bool get isResized => scaleX != 1 || scaleY != 1;

  /// 원본 그대로인가.
  bool get isEmpty => transform.isIdentity && shapes.isEmpty && crop == null && !isResized;

  EditDocument copyWith({ImageTransform? transform, List<Annotation>? shapes}) => EditDocument(
        transform: transform ?? this.transform,
        shapes: shapes == null ? this.shapes : List.unmodifiable(shapes),
        crop: crop,
        scaleX: scaleX,
        scaleY: scaleY,
      );

  /// 자르기를 바꾼다. null이면 전체를 남긴다.
  EditDocument withCrop(Rect? crop) =>
      EditDocument(transform: transform, shapes: shapes, crop: crop, scaleX: scaleX, scaleY: scaleY);

  EditDocument withScale(double x, double y) =>
      EditDocument(transform: transform, shapes: shapes, crop: crop, scaleX: x, scaleY: y);

  /// 자르기와 크기 조절을 뺀 모습 (자르기 화면에서 전체를 보여 줄 때).
  EditDocument uncropped() => EditDocument(transform: transform, shapes: shapes);

  /// 크기가 [source]인 원본에서 남는 영역.
  Rect cropRect(Size source) => crop ?? Offset.zero & source;

  /// 자르고 크기를 바꾼 결과(돌리기 전). 늘 정수다.
  Size _scaled(Size source) {
    final c = cropRect(source);
    double side(double v) => v.roundToDouble().clamp(1, maxSide).toDouble();
    return Size(side(c.width * scaleX), side(c.height * scaleY));
  }

  /// 결과 이미지의 크기(픽셀).
  Size outputSize(Size source) => transform.outputSize(_scaled(source));

  /// 원본 좌표를 결과 좌표로 보내는 4×4 행렬(열 우선).
  Float64List matrix(Size source) {
    final c = cropRect(source), scaled = _scaled(source);
    // 정수로 맞춘 크기에 꼭 들어맞는 배율.
    final kx = scaled.width / c.width, ky = scaled.height / c.height;
    final m = transform.matrix(scaled);
    final a = m[0] * kx, b = m[1] * kx, cc = m[4] * ky, d = m[5] * ky;
    final tx = m[12] - a * c.left - cc * c.top;
    final ty = m[13] - b * c.left - d * c.top;
    return Float64List.fromList([a, b, 0, 0, cc, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]);
  }

  /// 원본의 점이 결과에서 어디인가.
  Offset toOutput(Offset point, Size source) {
    final c = cropRect(source), scaled = _scaled(source);
    return transform.toOutput(
      Offset((point.dx - c.left) * scaled.width / c.width, (point.dy - c.top) * scaled.height / c.height),
      scaled,
    );
  }

  /// 결과 좌표의 점이 원본의 어디인가.
  Offset toSource(Offset output, Size source) {
    final c = cropRect(source), scaled = _scaled(source);
    final p = transform.toSource(output, scaled);
    return Offset(p.dx * c.width / scaled.width + c.left, p.dy * c.height / scaled.height + c.top);
  }

  Map<String, Object> toJson() => {
        'version': 1,
        'turns': transform.quarterTurns,
        'flipped': transform.flipped,
        if (shapes.isNotEmpty) 'shapes': [for (final s in shapes) s.toJson()],
        if (crop != null) 'crop': [crop!.left, crop!.top, crop!.width, crop!.height],
        if (isResized) 'scale': [scaleX, scaleY],
      };

  static EditDocument fromJson(Map<String, Object?> json) {
    List<double>? numbers(String key) => (json[key] as List<Object?>?)?.map((v) => (v! as num).toDouble()).toList();
    final crop = numbers('crop'), scale = numbers('scale');
    return EditDocument(
      transform: ImageTransform(
        quarterTurns: (json['turns']! as int) % 4,
        flipped: json['flipped']! as bool,
      ),
      shapes: List.unmodifiable([
        for (final raw in (json['shapes'] as List<Object?>? ?? const []))
          ?Annotation.fromJson((raw! as Map).cast<String, Object?>()),
      ]),
      crop: crop == null ? null : Rect.fromLTWH(crop[0], crop[1], crop[2], crop[3]),
      scaleX: scale?[0] ?? 1,
      scaleY: scale?[1] ?? 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EditDocument &&
      other.transform == transform &&
      other.crop == crop &&
      other.scaleX == scaleX &&
      other.scaleY == scaleY &&
      listEquals(other.shapes, shapes);

  @override
  int get hashCode => Object.hash(transform, crop, scaleX, scaleY, Object.hashAll(shapes));
}
