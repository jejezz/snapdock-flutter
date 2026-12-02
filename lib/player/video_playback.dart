import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import 'playback.dart';

/// 영상(MP4) 재생. Windows는 시스템의 Media Foundation(`video_player_win`), macOS는 AVFoundation을 쓴다.
class VideoPlayback extends Playback {
  VideoPlayback._(super.item, this._controller) {
    _controller.addListener(notifyListeners);
  }

  /// 녹화는 두 플랫폼 모두 30fps라서, 프레임 이동은 1/30초씩 한다.
  static const frame = Duration(microseconds: 33333);

  /// 영상을 여는 데 기다리는 최대 시간.
  static const openTimeout = Duration(seconds: 10);

  /// [item]의 영상을 열어 첫 장면을 준비한다. 열 수 없으면(코덱이 없는 PC 등) null.
  static Future<VideoPlayback?> open(CaptureItem item, {Duration timeout = openTimeout}) async {
    if (item.kind != CaptureKind.video) return null;
    final controller = VideoPlayerController.file(File(item.path));
    try {
      await controller.initialize().timeout(timeout);
      await controller.setLooping(true);
      if (controller.value.duration <= Duration.zero) throw StateError('empty video');
    } catch (e) {
      debugPrint('Snapdock: could not open the video: $e');
      // 만들다 실패한 컨트롤러의 dispose()는 끝나지 않고 멈춘다(video_player). 기다리면 열기가 막힌다.
      unawaited(controller.dispose());
      return null;
    }
    return VideoPlayback._(item, controller);
  }

  final VideoPlayerController _controller;

  /// 프레임 이동을 연달아 눌러도 쌓이도록, 마지막으로 가려고 한 곳.
  Duration? _target;
  bool _disposed = false;

  VideoPlayerValue get _value => _controller.value;

  @override
  Size get size => _value.size;

  @override
  Duration get position => _target ?? _value.position;

  @override
  Duration get duration => _value.duration;

  @override
  bool get playing => _value.isPlaying;

  @override
  bool get loop => _value.isLooping;

  @override
  double get speed => _value.playbackSpeed;

  @override
  void setSpeed(double speed) => _controller.setPlaybackSpeed(speed);

  @override
  void play() {
    if (_value.isPlaying) return;
    // 끝까지 본 영상은 처음부터 다시 재생한다.
    final atEnd = !_value.isLooping && _value.position >= _value.duration;
    (atEnd ? _controller.seekTo(Duration.zero) : Future<void>.value()).then((_) {
      if (!_disposed) _controller.play();
    });
  }

  @override
  void pause() => _controller.pause();

  @override
  void toggleLoop() => _controller.setLooping(!_value.isLooping);

  Duration _clamp(Duration position) {
    // 마지막 프레임까지만 간다. 끝 시각 자체는 "다 봤다"는 뜻이라 그림이 없을 수 있다.
    final last = duration > frame ? duration - frame : Duration.zero;
    return position < Duration.zero ? Duration.zero : (position > last ? last : position);
  }

  @override
  Future<void> seek(Duration position) async {
    final target = _target = _clamp(position);
    notifyListeners();
    await _controller.seekTo(target);
    // 그사이 더 나중 요청이 없었으면 실제 위치를 따른다.
    if (_target == target) _target = null;
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> step(int delta) async {
    pause();
    var next = position + frame * delta;
    if (loop) {
      final last = _clamp(duration);
      if (next < Duration.zero) next = last;
      if (next > last) next = Duration.zero;
    }
    await seek(next);
  }

  @override
  Future<VideoFrame?> currentFrame(CaptureController captures) async {
    // 플레이어 위젯을 찍으면 화면 크기가 되고 영상 텍스처는 빠질 수 있어서, 파일에서 원본 크기로 뽑는다.
    try {
      return await captures.videoFrame(item.path, position);
    } catch (e) {
      debugPrint('Snapdock: could not grab the frame: $e');
      return null;
    }
  }

  @override
  Widget buildPicture(BuildContext context) => VideoPlayer(_controller);

  @override
  void dispose() {
    _disposed = true;
    _controller.removeListener(notifyListeners);
    _controller.dispose();
    super.dispose();
  }
}
