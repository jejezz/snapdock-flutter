import 'dart:typed_data';

/// 테스트용 4×2 GIF. 프레임마다 한 색이고, [colors]의 순번이 팔레트의 색이다.
const gifPalette = [0xFF0000, 0x00FF00, 0x0000FF, 0x000000]; // RGB

const _width = 4, _height = 2;

/// [delays]는 1/100초.
Uint8List sampleGif(List<int> colors, List<int> delays) {
  final bytes = <int>[
    ...'GIF89a'.codeUnits,
    _width, 0, _height, 0,
    0x80 | 0x01, 0, 0, // 전역 색상표 4색
    for (final c in gifPalette) ...[c >> 16, (c >> 8) & 0xFF, c & 0xFF],
    // 반복 재생 확장
    0x21, 0xFF, 11, ...'NETSCAPE2.0'.codeUnits, 3, 1, 0, 0, 0,
  ];
  for (var i = 0; i < colors.length; i++) {
    bytes.addAll([0x21, 0xF9, 4, 0, delays[i] & 0xFF, delays[i] >> 8, 0, 0]);
    bytes.addAll([0x2C, 0, 0, 0, 0, _width, 0, _height, 0, 0]);
    // 압축하지 않은 LZW: 화소마다 "표 비우기"를 앞세우면 코드 크기가 3비트로 남는다.
    final codes = [
      for (var p = 0; p < _width * _height; p++) ...[4, colors[i]],
      5,
    ];
    final data = <int>[];
    var buffer = 0, bits = 0;
    for (final code in codes) {
      buffer |= code << bits;
      bits += 3;
      while (bits >= 8) {
        data.add(buffer & 0xFF);
        buffer >>= 8;
        bits -= 8;
      }
    }
    if (bits > 0) data.add(buffer & 0xFF);
    bytes.addAll([2, data.length, ...data, 0]);
  }
  bytes.add(0x3B);
  return Uint8List.fromList(bytes);
}
