import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/player/video_playback.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// 영상 플러그인을 흉내 낸다. 재생하는 척만 하고, 위치는 부른 대로 둔다.
class FakeVideoPlatform extends VideoPlayerPlatform {
  final calls = <String>[];
  final events = StreamController<VideoEvent>.broadcast();

  Duration duration = const Duration(seconds: 3);
  Size size = const Size(640, 360);
  Duration position = Duration.zero;
  bool failToCreate = false;

  /// 만드는 일이 끝나지 않는다.
  bool hangOnCreate = false;

  @override
  Future<void> init() async {}

  @override
  Future<void> dispose(int playerId) async => calls.add('dispose');

  @override
  Future<int?> create(DataSource dataSource) async {
    if (failToCreate) throw PlatformException(code: 'codec', message: 'no codec');
    if (hangOnCreate) return Completer<int?>().future;
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    scheduleMicrotask(() => events.add(VideoEvent(eventType: VideoEventType.initialized, duration: duration, size: size)));
    return events.stream;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async => calls.add('loop $looping');

  @override
  Future<void> play(int playerId) async => calls.add('play');

  @override
  Future<void> pause(int playerId) async => calls.add('pause');

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async => calls.add('speed $speed');

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    calls.add('seek ${position.inMilliseconds}');
    this.position = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async => position;

  @override
  Widget buildView(int playerId) => const SizedBox();
}

CaptureItem _video({CaptureKind kind = CaptureKind.video}) => CaptureItem(
      id: 1,
      kind: kind,
      path: 'rec.mp4',
      previewPath: 'rec.png',
      width: 640,
      height: 360,
      shape: CaptureShape.rect,
      createdAt: DateTime(2026),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeVideoPlatform platform;
  setUp(() {
    platform = FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
  });
  tearDown(() => platform.events.close());

  Future<VideoPlayback> open() async {
    final playback = (await VideoPlayback.open(_video()))!;
    addTearDown(playback.dispose);
    return playback;
  }

  test('opens a recording and loops by default', () async {
    final p = await open();
    expect(p.size, const Size(640, 360));
    expect(p.duration, const Duration(seconds: 3));
    expect(p.position, Duration.zero);
    expect(p.loop, isTrue);
    expect(p.playing, isFalse);
    expect(p.frameLabel, isNull);
    expect(platform.calls, contains('loop true'));
  });

  test('a file the PC cannot play, or another kind of item, does not open', () async {
    platform.failToCreate = true;
    expect(await VideoPlayback.open(_video()), isNull);
    platform.failToCreate = false;
    expect(await VideoPlayback.open(_video(kind: CaptureKind.gif)), isNull);
    expect(await VideoPlayback.open(_video(kind: CaptureKind.image)), isNull);
  });

  test('play, pause and toggle follow the player', () async {
    final p = await open();
    var notified = 0;
    p.addListener(() => notified++);
    p.play();
    await pumpEventQueue();
    expect(p.playing, isTrue);
    expect(platform.calls, contains('play'));
    p.toggle();
    await pumpEventQueue();
    expect(p.playing, isFalse);
    expect(notified, greaterThan(0));
    p.toggleLoop();
    await pumpEventQueue();
    expect(p.loop, isFalse);
  });

  test('the speed goes to the player when it plays', () async {
    final p = await open();
    expect(p.speed, 1);
    p.setSpeed(2);
    await pumpEventQueue();
    expect(p.speed, 2);
    p.play();
    await pumpEventQueue();
    expect(platform.calls, contains('speed 2.0'));
    p.pause();
    p.setSpeed(0.5);
    await pumpEventQueue();
    expect(p.speed, 0.5);
    expect(p.position, Duration.zero, reason: 'the time shown is the recording\'s own');
  });

  test('seeking stays on the last picture', () async {
    final p = await open();
    await p.seek(const Duration(milliseconds: 1500));
    expect(p.position, const Duration(milliseconds: 1500));
    await p.seek(const Duration(seconds: 99));
    expect(p.position, const Duration(seconds: 3) - VideoPlayback.frame);
    await p.seek(const Duration(seconds: -5));
    expect(p.position, Duration.zero);
  });

  test('stepping moves a frame, adds up when pressed quickly, and wraps while looping', () async {
    final p = await open();
    final steps = [p.step(1), p.step(1), p.step(1)];
    expect(p.position, VideoPlayback.frame * 3, reason: 'it already shows where it is going');
    await Future.wait(steps);
    expect(platform.position, VideoPlayback.frame * 3);

    await p.seek(Duration.zero);
    await p.step(-1);
    expect(p.position, const Duration(seconds: 3) - VideoPlayback.frame, reason: 'loop: back from the start to the end');
    await p.step(1);
    expect(p.position, Duration.zero);

    p.toggleLoop();
    await pumpEventQueue();
    await p.step(-1);
    expect(p.position, Duration.zero);
  });

  test('stepping pauses', () async {
    final p = await open();
    p.play();
    await pumpEventQueue();
    await p.step(1);
    expect(p.playing, isFalse);
    expect(platform.calls, contains('pause'));
  });

  test('after watching to the end it starts again from the top', () async {
    final p = await open();
    p.toggleLoop();
    p.play();
    await pumpEventQueue();
    platform.events.add(VideoEvent(eventType: VideoEventType.completed));
    await pumpEventQueue();
    expect(p.playing, isFalse);
    expect(p.position, p.duration);

    platform.calls.clear();
    p.play();
    await pumpEventQueue();
    expect(platform.calls, containsAllInOrder(['seek 0', 'play']));
    expect(p.playing, isTrue);
  });

  test('a player that never finishes opening gives up instead of blocking', () async {
    platform.hangOnCreate = true;
    final watch = Stopwatch()..start();
    expect(await VideoPlayback.open(_video(), timeout: const Duration(milliseconds: 50)), isNull);
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('closing it releases the player', () async {
    final p = (await VideoPlayback.open(_video()))!;
    p.dispose();
    await pumpEventQueue();
    expect(platform.calls, contains('dispose'));
  });
}
