// 진짜 플러그인(Windows는 Media Foundation, macOS는 AVFoundation)으로 MP4를 재생해 본다.
// 위젯 테스트는 가짜 플랫폼을 쓰므로, 영상이 실제로 열리고 움직이는지는 여기서만 확인한다.
//
//   flutter test integration_test/video_playback_test.dart -d windows --dart-define=SNAPDOCK_TEST_MP4=C:\경로\영상.mp4
//
// SNAPDOCK_TEST_MP4가 없으면 건너뛴다. H.264 MP4면 아무 파일이나 된다(Snapdock으로 녹화한 것이면 가장 좋다).

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/player/video_playback.dart';

const _path = String.fromEnvironment('SNAPDOCK_TEST_MP4');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a real MP4 plays, pauses, steps and seeks', (tester) async {
    final item = CaptureItem(
      id: 1,
      kind: CaptureKind.video,
      path: _path,
      previewPath: _path,
      width: 1,
      height: 1,
      shape: CaptureShape.rect,
      createdAt: DateTime(2026),
    );
    final playback = (await VideoPlayback.open(item))!;
    addTearDown(playback.dispose);
    debugPrint('video: ${playback.size} ${playback.duration}');
    expect(playback.size.width, greaterThan(0));
    expect(playback.duration, greaterThan(const Duration(seconds: 1)));
    expect(playback.loop, isTrue);

    await tester.pumpWidget(MaterialApp(home: Center(child: SizedBox(width: 320, height: 180, child: Builder(builder: playback.buildPicture)))));

    Future<void> wait(Duration d) async {
      final until = DateTime.now().add(d);
      while (DateTime.now().isBefore(until)) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    playback.play();
    await wait(const Duration(milliseconds: 1500));
    expect(playback.playing, isTrue);
    final playing = playback.position;
    debugPrint('after 1.5 s of playing: $playing');
    expect(playing, greaterThan(const Duration(milliseconds: 500)));

    playback.pause();
    await wait(const Duration(milliseconds: 400));
    expect(playback.playing, isFalse);
    final paused = playback.position;
    await wait(const Duration(milliseconds: 600));
    expect(playback.position, paused, reason: 'stays put while paused');

    await playback.seek(const Duration(milliseconds: 1000));
    await wait(const Duration(milliseconds: 300));
    debugPrint('after seeking to 1.000 s: ${playback.position}');
    expect((playback.position - const Duration(seconds: 1)).abs(), lessThan(const Duration(milliseconds: 200)));

    final before = playback.position;
    await playback.step(1);
    await wait(const Duration(milliseconds: 300));
    await playback.step(1);
    await wait(const Duration(milliseconds: 300));
    debugPrint('two frames on: ${playback.position} (from $before)');
    expect(playback.position, greaterThan(before));
    expect(playback.position - before, lessThan(const Duration(milliseconds: 300)));
    await playback.step(-2);
    await wait(const Duration(milliseconds: 300));
    expect((playback.position - before).abs(), lessThan(const Duration(milliseconds: 40)));

    // 속도: 시작한 뒤 잠시(탐색 직후 재생은 0.4~0.8초 늦게 움직이기 시작한다) 기다렸다가
    // 두 시각 사이에 영상이 얼마나 갔는지로 잰다.
    Future<double> rateAt(double speed) async {
      playback.pause();
      await playback.seek(Duration.zero);
      await wait(const Duration(milliseconds: 300));
      playback.setSpeed(speed);
      playback.play();
      await wait(const Duration(milliseconds: 1200));
      final from = playback.position;
      await wait(const Duration(milliseconds: 800));
      final to = playback.position;
      playback.pause();
      return (to - from).inMilliseconds / 800;
    }

    final fast = await rateAt(2);
    final slow = await rateAt(0.5);
    final normal = await rateAt(1);
    debugPrint('measured speed: 2x -> $fast, 0.5x -> $slow, 1x -> $normal');
    expect(fast, inInclusiveRange(1.6, 2.4));
    expect(slow, inInclusiveRange(0.35, 0.65), reason: "the position is reported every 0.1 s");
    expect(normal, inInclusiveRange(0.8, 1.2));
    playback.setSpeed(1);

    // 끝까지 보면 멈추고, 다시 재생하면 처음부터 간다.
    playback.toggleLoop();
    await wait(const Duration(milliseconds: 200));
    expect(playback.loop, isFalse);
    await playback.seek(playback.duration - const Duration(milliseconds: 300));
    playback.play();
    await wait(const Duration(milliseconds: 1500));
    debugPrint('at the end: ${playback.position} playing=${playback.playing}');
    expect(playback.playing, isFalse);
    playback.play();
    await wait(const Duration(milliseconds: 600));
    debugPrint('replayed: ${playback.position} playing=${playback.playing}');
    expect(playback.playing, isTrue);
    expect(playback.position, lessThan(const Duration(seconds: 2)));
  }, skip: _path.isEmpty);

  testWidgets('the native side hands back a real frame at its original size', (tester) async {
    final item = CaptureItem(
      id: 1,
      kind: CaptureKind.video,
      path: _path,
      previewPath: _path,
      width: 1,
      height: 1,
      shape: CaptureShape.rect,
      createdAt: DateTime(2026),
    );
    final playback = (await VideoPlayback.open(item))!;
    addTearDown(playback.dispose);
    final service = CaptureService();

    for (final at in [Duration.zero, playback.duration ~/ 2, playback.duration - const Duration(milliseconds: 50)]) {
      final frame = await service.frameAt(_path, at);
      expect(frame, isNotNull, reason: 'at $at');
      expect(frame!.png.sublist(1, 4), 'PNG'.codeUnits);
      expect(Size(frame.width.toDouble(), frame.height.toDouble()), playback.size, reason: 'the video size at $at');
      final image = (await (await ui.instantiateImageCodec(frame.png)).getNextFrame()).image;
      final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      var distinct = <int>{};
      for (var i = 0; i < pixels.lengthInBytes; i += 4 * 997) {
        distinct.add(pixels.getUint32(i));
      }
      debugPrint('frame at $at: ${frame.width}×${frame.height}, ${distinct.length} distinct colors in a sample');
      expect(distinct.length, greaterThan(1), reason: 'not a blank picture at $at');
      expect(pixels.getUint8(3), 255, reason: 'opaque');
    }
    expect(await service.frameAt('${_path}_missing.mp4', Duration.zero), isNull);
  });
}
