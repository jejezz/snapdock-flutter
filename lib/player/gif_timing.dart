import 'dart:typed_data';

/// GIF의 프레임마다의 표시 시간. 모든 프레임을 풀지 않고 파일의 블록만 훑어 읽는다.
///
/// 2/100초보다 짧게 적힌 프레임은 브라우저처럼 1/10초로 본다. GIF가 아니거나 잘려 있으면
/// [FormatException].
List<Duration> gifFrameDurations(Uint8List bytes) {
  var at = 0;
  int byte() {
    if (at >= bytes.length) throw const FormatException('truncated GIF');
    return bytes[at++];
  }

  void skip(int count) {
    at += count;
    if (at > bytes.length) throw const FormatException('truncated GIF');
  }

  /// 길이를 앞세운 조각들을 0 길이까지 건너뛴다.
  void skipBlocks() {
    for (var length = byte(); length != 0; length = byte()) {
      skip(length);
    }
  }

  /// 색상표가 있으면 건너뛴다. [flags]의 맨 위 비트가 있음, 아래 3비트가 크기.
  void skipColorTable(int flags) {
    if (flags & 0x80 != 0) skip(3 * (2 << (flags & 0x07)));
  }

  if (bytes.length < 13 || String.fromCharCodes(bytes, 0, 3) != 'GIF') throw const FormatException('not a GIF');
  skip(10); // 머리말 6 + 화면 너비·높이 4
  final screenFlags = byte();
  skip(2); // 배경색, 화소 비율
  skipColorTable(screenFlags);

  final durations = <Duration>[];
  var delay = 0;
  while (at < bytes.length) {
    switch (byte()) {
      case 0x21: // 확장
        if (byte() == 0xF9) {
          // 그래픽 제어: 길이(4), 설정, 시간(1/100초, 작은 자리부터), 투명색, 0
          skip(2);
          delay = byte() | (byte() << 8);
          skip(2);
        } else {
          skipBlocks();
        }
      case 0x2C: // 그림
        skip(8);
        skipColorTable(byte());
        skip(1); // LZW 최소 코드 크기
        skipBlocks();
        durations.add(Duration(milliseconds: delay < 2 ? 100 : delay * 10));
        delay = 0;
      case 0x3B: // 끝
        return durations;
      default:
        throw const FormatException('unknown GIF block');
    }
  }
  return durations;
}
