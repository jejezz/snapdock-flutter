import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 인식한 낱말과 이미지 안의 위치(픽셀, 왼쪽 위 원점).
@immutable
class RecognizedWord {
  const RecognizedWord(this.text, this.rect);

  final String text;
  final Rect rect;
}

@immutable
class RecognizedLine {
  const RecognizedLine(this.text, this.words);

  final String text;
  final List<RecognizedWord> words;
}

/// 이미지에서 읽은 글자. 네이티브 `recognizeText`가 돌려준 것이다.
@immutable
class RecognizedText {
  const RecognizedText(this.lines, {this.koreanMissing = false});

  final List<RecognizedLine> lines;

  /// 한국어를 쓰는 Windows인데 한국어 인식 구성 요소가 없다.
  final bool koreanMissing;

  /// 줄바꿈은 인식한 줄 그대로 둔다.
  String get text => lines.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join('\n');

  static RecognizedText fromMap(Map<String, Object?> map) => RecognizedText(
        [
          for (final line in _maps(map['lines']))
            RecognizedLine(line['text']! as String, [
              for (final w in _maps(line['words']))
                RecognizedWord(
                  w['text']! as String,
                  Rect.fromLTWH(_number(w['x']), _number(w['y']), _number(w['width']), _number(w['height'])),
                ),
            ]),
        ],
        koreanMissing: map['koreanMissing'] as bool? ?? false,
      );

  static Iterable<Map<String, Object?>> _maps(Object? list) =>
      (list as List<Object?>? ?? const []).map((e) => (e! as Map).cast<String, Object?>());

  static double _number(Object? value) => (value! as num).toDouble();
}
