import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import 'gif_timing.dart';
import 'playback.dart';

/// 필요한 프레임만 풀고, 정한 크기만큼만 들고 있는다.
///
/// GIF는 앞에서부터만 풀 수 있어서, 버린 프레임으로 돌아가면 처음부터 다시 푼다. 긴 녹화는
/// 모든 프레임을 들고 있기에 너무 크다 (720×450 60초 = 약 780MB).
class GifFrames {
  GifFrames._(this._bytes, this._codec, this.byteBudget);

  static const defaultByteBudget = 192 * 1024 * 1024;

  static Future<GifFrames> open(Uint8List bytes, {int byteBudget = defaultByteBudget}) async =>
      GifFrames._(bytes, await ui.instantiateImageCodec(bytes), byteBudget);

  final Uint8List _bytes;
  final int byteBudget;
  ui.Codec _codec;

  /// [_codec]이 다음에 내줄 프레임.
  int _next = 0;

  /// 넣은 순서가 오래된 것부터 (쓰면 뒤로 보낸다).
  final Map<int, ui.Image> _cache = {};
  Future<void> _queue = Future.value();
  bool _disposed = false;

  int get length => _codec.frameCount;

  /// 들고 있는 프레임 수.
  @visibleForTesting
  int get cached => _cache.length;

  /// [index] 프레임의 사본. 부른 쪽이 버린다. 이미 닫았으면 null.
  Future<ui.Image?> frame(int index) {
    // 코덱은 한 번에 하나씩만 풀 수 있으므로 차례대로 처리한다.
    final result = _queue.then((_) => _decode(index));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<ui.Image?> _decode(int index) async {
    if (_disposed) return null;
    final hit = _cache.remove(index);
    if (hit != null) {
      _cache[index] = hit;
      return hit.clone();
    }
    if (index < _next) {
      _codec.dispose();
      _codec = await ui.instantiateImageCodec(_bytes);
      _next = 0;
    }
    while (_next <= index) {
      final decoded = (await _codec.getNextFrame()).image;
      if (_disposed) {
        decoded.dispose();
        return null;
      }
      _keep(_next++, decoded);
    }
    return _cache[index]!.clone();
  }

  void _keep(int index, ui.Image image) {
    _cache.remove(index)?.dispose();
    _cache[index] = image;
    var bytes = _cache.length * image.width * image.height * 4;
    while (bytes > byteBudget && _cache.length > 1) {
      _cache.remove(_cache.keys.first)!.dispose();
      bytes -= image.width * image.height * 4;
    }
  }

  void dispose() {
    _disposed = true;
    for (final image in _cache.values) {
      image.dispose();
    }
    _cache.clear();
    _codec.dispose();
  }
}

/// GIF 재생. 플러그인 없이 프레임을 풀어서 시간에 맞춰 바꾼다.
class GifPlayback extends Playback {
  GifPlayback._(super.item, this._frames, this._durations, ui.Image first) : _image = first {
    var at = Duration.zero;
    for (final d in _durations) {
      _starts.add(at);
      at += d;
    }
    _total = at;
  }

  /// [item]의 GIF를 읽고 첫 장면을 푼다. 읽을 수 없으면 null.
  static Future<GifPlayback?> open(CaptureItem item, {int byteBudget = GifFrames.defaultByteBudget}) async {
    if (item.kind != CaptureKind.gif) return null;
    GifFrames? frames;
    try {
      final bytes = await File(item.path).readAsBytes();
      final durations = gifFrameDurations(bytes);
      frames = await GifFrames.open(bytes, byteBudget: byteBudget);
      // 두 쪽이 센 프레임 수가 다르면 적은 쪽까지만 쓴다.
      final count = durations.length < frames.length ? durations.length : frames.length;
      final first = count == 0 ? null : await frames.frame(0);
      if (first == null) {
        frames.dispose();
        return null;
      }
      return GifPlayback._(item, frames, durations.sublist(0, count), first);
    } catch (e) {
      debugPrint('Snapdock: could not open the GIF: $e');
      frames?.dispose();
      return null;
    }
  }

  final GifFrames _frames;
  final List<Duration> _durations;
  final List<Duration> _starts = [];
  late final Duration _total;

  ui.Image _image;
  int _index = 0;
  bool _playing = false;
  bool _loop = true;
  double _speed = 1;
  bool _disposed = false;
  Timer? _timer;

  /// 장면을 풀고 있으면 그 일. 한 번에 하나만 한다.
  Future<void>? _decoding;

  /// 지금 장면의 순번.
  int get index => _index;
  int get frameCount => _durations.length;

  /// 지금 화면에 있는 그림.
  ui.Image get image => _image;

  @override
  Size get size => Size(_image.width.toDouble(), _image.height.toDouble());

  @override
  Duration get position => _starts[_index];

  @override
  Duration get duration => _total;

  @override
  String get frameLabel => '${_index + 1} / $frameCount';

  @override
  bool get playing => _playing;

  @override
  bool get loop => _loop;

  @override
  double get speed => _speed;

  @override
  void setSpeed(double speed) {
    if (speed == _speed) return;
    _speed = speed;
    // 재생 중이면 지금 장면의 남은 시간을 새 속도로 다시 센다.
    if (_playing) _schedule();
    notifyListeners();
  }

  @override
  void play() {
    if (_playing || frameCount < 2) return;
    _playing = true;
    if (!_loop && _index == frameCount - 1) {
      _show(0).then((_) => _schedule());
    } else {
      _schedule();
    }
    notifyListeners();
  }

  @override
  void pause() {
    _timer?.cancel();
    if (!_playing) return;
    _playing = false;
    notifyListeners();
  }

  @override
  void toggleLoop() {
    _loop = !_loop;
    notifyListeners();
  }

  @override
  Future<void> seek(Duration position) {
    var target = 0;
    while (target + 1 < frameCount && _starts[target + 1] <= position) {
      target++;
    }
    return _jump(target);
  }

  @override
  Future<void> step(int delta) {
    pause();
    var target = _index + delta;
    // 반복 재생이면 끝에서 이어지고, 아니면 끝에 멈춘다.
    target = _loop ? target % frameCount : target.clamp(0, frameCount - 1);
    return _jump(target);
  }

  Future<void> _jump(int target) async {
    if (target == _index) return;
    _timer?.cancel();
    await _show(target);
    _schedule();
  }

  /// 재생 중이면 지금 장면의 시간이 지난 뒤 다음으로 간다.
  void _schedule() {
    _timer?.cancel();
    if (!_playing || _disposed) return;
    // 다음 장면을 미리 풀어 두면 넘어갈 때 기다리지 않는다.
    if (_index + 1 < frameCount) _frames.frame(_index + 1).then((image) => image?.dispose());
    _timer = Timer(Duration(microseconds: (_durations[_index].inMicroseconds / _speed).round()), () async {
      if (_index == frameCount - 1 && !_loop) {
        _playing = false;
        notifyListeners();
        return;
      }
      await _show((_index + 1) % frameCount);
      _schedule();
    });
  }

  /// 위치는 바로 옮기고, 그림은 풀리는 대로 바꾼다.
  Future<void> _show(int target) {
    _index = target;
    notifyListeners();
    return _decoding ??= _decodeLatest();
  }

  /// 푸는 동안 위치가 또 바뀌면 그 사이의 장면은 건너뛰고 마지막 위치를 푼다
  /// (탐색 막대를 끌 때 밀리지 않게).
  Future<void> _decodeLatest() async {
    try {
      var shown = -1;
      while (shown != _index && !_disposed) {
        final target = _index;
        final next = await _frames.frame(target);
        if (next == null) return;
        if (_disposed) return next.dispose();
        shown = target;
        // RawImage는 자기 사본을 그리므로 옛 그림은 바로 버려도 된다.
        _image.dispose();
        _image = next;
        notifyListeners();
      }
    } finally {
      _decoding = null;
    }
  }

  @override
  Future<VideoFrame?> currentFrame(CaptureController captures) async {
    // 화면에 있는 그림이 바뀔 수 있으니 사본으로 인코딩한다.
    final image = _image.clone();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return null;
      return VideoFrame(png: bytes.buffer.asUint8List(), width: image.width, height: image.height);
    } finally {
      image.dispose();
    }
  }

  @override
  Widget buildPicture(BuildContext context) => RawImage(image: _image, fit: BoxFit.fill, filterQuality: FilterQuality.medium);

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _image.dispose();
    _frames.dispose();
    super.dispose();
  }
}
