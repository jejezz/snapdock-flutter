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
@immutable
class EditDocument {
  const EditDocument({this.transform = ImageTransform.identity, this.shapes = const []});

  final ImageTransform transform;

  /// 그린 순서(뒤의 것이 위에 온다). 바꿀 때는 새 목록을 만든다.
  final List<Annotation> shapes;

  /// 원본 그대로인가.
  bool get isEmpty => transform.isIdentity && shapes.isEmpty;

  EditDocument copyWith({ImageTransform? transform, List<Annotation>? shapes}) => EditDocument(
        transform: transform ?? this.transform,
        shapes: shapes == null ? this.shapes : List.unmodifiable(shapes),
      );

  Map<String, Object> toJson() => {
        'version': 1,
        'turns': transform.quarterTurns,
        'flipped': transform.flipped,
        if (shapes.isNotEmpty) 'shapes': [for (final s in shapes) s.toJson()],
      };

  static EditDocument fromJson(Map<String, Object?> json) => EditDocument(
        transform: ImageTransform(
          quarterTurns: (json['turns']! as int) % 4,
          flipped: json['flipped']! as bool,
        ),
        shapes: List.unmodifiable([
          for (final raw in (json['shapes'] as List<Object?>? ?? const []))
            ?Annotation.fromJson((raw! as Map).cast<String, Object?>()),
        ]),
      );

  @override
  bool operator ==(Object other) => other is EditDocument && other.transform == transform && listEquals(other.shapes, shapes);

  @override
  int get hashCode => Object.hash(transform, Object.hashAll(shapes));
}
