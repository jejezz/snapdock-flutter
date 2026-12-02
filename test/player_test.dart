import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/player/gif_playback.dart';
import 'package:snapdock/player/gif_timing.dart';
import 'package:snapdock/player/player_view.dart';

import 'gif_fixture.dart';

const _red = 0xFF0000FF, _green = 0x00FF00FF, _blue = 0x0000FFFF, _black = 0x000000FF; // RGBA
const _rgba = [_red, _green, _blue, _black];

Future<int> _color(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.getUint32(0);

CaptureItem _item(String path, {CaptureKind kind = CaptureKind.gif}) => CaptureItem(
      id: 1,
      kind: kind,
      path: path,
      previewPath: path,
      width: 4,
      height: 2,
      shape: CaptureShape.rect,
      createdAt: DateTime(2026),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('snapdock_player_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  CaptureItem file(Uint8List bytes) {
    final path = '${dir.path}${Platform.pathSeparator}1.gif';
    File(path).writeAsBytesSync(bytes);
    return _item(path);
  }

  group('timing', () {
    test('reads each frame delay, and treats very short ones as a tenth of a second', () {
      final durations = gifFrameDurations(sampleGif([0, 1, 2, 3], [10, 25, 0, 300]));
      expect(durations.map((d) => d.inMilliseconds), [100, 250, 100, 3000]);
    });

    test('rejects files that are not a whole GIF', () {
      final good = sampleGif([0, 1], [10, 10]);
      expect(() => gifFrameDurations(Uint8List.fromList('not a gif at all'.codeUnits)), throwsFormatException);
      expect(() => gifFrameDurations(good.sublist(0, good.length - 6)), throwsFormatException);
    });
  });

  group('frames', () {
    for (final budget in [GifFrames.defaultByteBudget, 1]) {
      test('any frame can be reached in any order (budget $budget)', () async {
        final frames = await GifFrames.open(sampleGif([0, 1, 2, 3, 1], [10, 10, 10, 10, 10]), byteBudget: budget);
        addTearDown(frames.dispose);
        expect(frames.length, 5);
        for (final i in [0, 3, 1, 4, 4, 0, 2]) {
          final image = (await frames.frame(i))!;
          expect(await _color(image), _rgba[[0, 1, 2, 3, 1][i]], reason: 'frame $i');
          image.dispose();
        }
        expect(frames.cached, budget == 1 ? 1 : 5);
      });
    }

    test('requests made together come back in order, and nothing after closing', () async {
      final frames = await GifFrames.open(sampleGif([0, 1, 2], [10, 10, 10]), byteBudget: 1);
      final images = await Future.wait([frames.frame(2), frames.frame(0), frames.frame(1)]);
      expect([for (final i in images) await _color(i!)], [_blue, _red, _green]);
      frames.dispose();
      expect(await frames.frame(0), isNull);
    });
  });

  group('playback', () {
    Future<GifPlayback> open({List<int> delays = const [10, 20, 30]}) async {
      final playback = (await GifPlayback.open(file(sampleGif([0, 1, 2], delays))))!;
      addTearDown(playback.dispose);
      return playback;
    }

    Future<void> until(bool Function() done) async {
      final limit = DateTime.now().add(const Duration(seconds: 5));
      while (!done()) {
        if (DateTime.now().isAfter(limit)) fail('timed out');
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    test('starts on the first frame and knows its length', () async {
      final p = await open();
      expect(p.duration, const Duration(milliseconds: 600));
      expect(p.position, Duration.zero);
      expect(p.frameLabel, '1 / 3');
      expect(p.size, const Size(4, 2));
      expect(await _color(p.image), _red);
      expect(p.playing, isFalse);
      expect(p.loop, isTrue);
    });

    test('seeking lands on the frame on screen at that time', () async {
      final p = await open();
      await p.seek(const Duration(milliseconds: 299));
      expect(p.index, 1);
      expect(await _color(p.image), _green);
      await p.seek(const Duration(milliseconds: 300));
      expect(p.index, 2);
      expect(p.position, const Duration(milliseconds: 300));
      await p.seek(const Duration(seconds: 99));
      expect(p.index, 2);
      await p.seek(Duration.zero);
      expect(await _color(p.image), _red);
    });

    test('seeking many times at once ends on the last place asked for', () async {
      final p = await open();
      await Future.wait([
        for (final ms in [600, 0, 150, 400, 150]) p.seek(Duration(milliseconds: ms)),
      ]);
      expect(p.index, 1);
      expect(await _color(p.image), _green);
    });

    test('stepping wraps while looping and stops at the ends otherwise', () async {
      final p = await open();
      await p.step(-1);
      expect(p.index, 2);
      expect(await _color(p.image), _blue);
      await p.step(1);
      expect(p.index, 0);
      p.toggleLoop();
      await p.step(-1);
      expect(p.index, 0);
      await p.step(5);
      expect(p.index, 2);
    });

    test('playing moves through the frames and starts over', () async {
      final p = await open(delays: [3, 3, 3]);
      final seen = <int>[];
      p.addListener(() {
        if (seen.isEmpty || seen.last != p.index) seen.add(p.index);
      });
      p.play();
      await until(() => seen.length >= 5);
      p.pause();
      expect(seen.take(5), [0, 1, 2, 0, 1]);
      final stopped = p.index;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(p.index, stopped);
    });

    test('without loop it stops on the last frame, and play starts from the top', () async {
      final p = await open(delays: [3, 3, 3])
        ..toggleLoop();
      p.play();
      await until(() => !p.playing);
      expect(p.index, 2);
      expect(await _color(p.image), _blue);
      p.play();
      await until(() => p.index == 0);
      expect(p.playing, isTrue);
      await until(() => !p.playing);
      expect(p.index, 2);
    });

    test('stepping pauses', () async {
      final p = await open()
        ..play();
      await p.step(1);
      expect(p.playing, isFalse);
    });

    test('a broken file or another kind of item does not open', () async {
      expect(await GifPlayback.open(file(Uint8List.fromList([1, 2, 3]))), isNull);
      expect(await GifPlayback.open(_item('${dir.path}/missing.gif')), isNull);
      expect(await GifPlayback.open(_item('x.mp4', kind: CaptureKind.video)), isNull);
    });
  });

  testWidgets('a faster or slower speed changes how long each frame stays, not the time shown', (tester) async {
    late GifPlayback playback;
    await tester.runAsync(() async {
      playback = (await GifPlayback.open(file(sampleGif([0, 1, 2, 3, 0, 1], [10, 10, 10, 10, 10, 10]))))!;
      // 프레임을 한 번씩 풀어 두면 이후 넘어가는 것은 시간만으로 정해진다.
      for (var i = 5; i >= 0; i--) {
        await playback.seek(Duration(milliseconds: i * 100));
      }
    });
    addTearDown(playback.dispose);
    expect(playback.speed, 1);
    expect(playback.duration, const Duration(milliseconds: 600), reason: 'the length stays the length of the recording');

    // 프레임을 넘기는 일에 진짜 비동기가 끼므로 조금씩 흘리며 사이마다 진짜 시간도 흘려 준다.
    // 그래서 프레임마다 몇 밀리초씩 늦어지는 것을 감안해 경계에서 먼 값으로 확인한다.
    Future<void> advance(int ms) async {
      for (var t = 0; t < ms; t += 5) {
        await tester.pump(const Duration(milliseconds: 5));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
    }

    Future<int> frameAfter(double speed, int ms) async {
      playback.pause();
      await tester.runAsync(() => playback.seek(Duration.zero));
      playback.setSpeed(speed);
      playback.play();
      await advance(ms);
      playback.pause();
      return playback.index;
    }

    expect(await frameAfter(1, 250), 2);
    expect(await frameAfter(2, 250), inInclusiveRange(4, 5));
    expect(await frameAfter(0.5, 250), 1);
    expect(playback.position, const Duration(milliseconds: 100));

    // 재생 중에 바꾸면 바로 새 속도로 간다.
    await tester.runAsync(() => playback.seek(Duration.zero));
    playback.setSpeed(1);
    playback.play();
    await advance(150);
    expect(playback.index, 1);
    playback.setSpeed(2);
    await advance(140);
    expect(playback.index, 3, reason: 'at the old speed it would still be on frame 2');
    playback.pause();
  });

  testWidgets('the screen plays by itself and answers keys, buttons and the slider', (tester) async {
    tester.view.physicalSize = const Size(960, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late GifPlayback playback;
    await tester.runAsync(() async {
      playback = (await GifPlayback.open(file(sampleGif([0, 1, 2], [500, 500, 500]))))!;
    });
    addTearDown(playback.dispose);
    var closed = 0, copied = 0;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: PlayerView(
        playback: playback,
        onClose: () async => closed++,
        onCopy: () async => copied++,
        onSave: () async => true,
        onFrameToImage: () async => true,
      ),
    ));

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
    }

    await settle();
    expect(playback.playing, isTrue);
    expect(find.text('GIF'), findsOneWidget);
    expect(find.text('4 × 2 · 0:15'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await settle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(playback.playing, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle();
    expect(find.text('3 / 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('다음 프레임 (→)'));
    await settle();
    expect(find.text('3 / 3'), findsOneWidget);

    // 탐색 막대의 왼쪽 끝.
    final slider = tester.getRect(find.byType(Slider));
    await tester.tapAt(slider.centerLeft + const Offset(2, 0));
    await settle();
    expect(find.text('1 / 3'), findsOneWidget);
    expect(playback.playing, isFalse, reason: 'it was paused before the slider was touched');

    // 막대를 만진 뒤에도 방향키는 프레임을 옮긴다.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle();
    expect(find.text('2 / 3'), findsOneWidget);

    // 그림을 누르면 재생한다. 단추를 누른 뒤의 Space는 재생·일시정지다.
    await tester.tapAt(const Offset(480, 250));
    await tester.pump();
    expect(playback.playing, isTrue);
    await tester.tap(find.byTooltip('반복 재생'));
    await tester.pump();
    expect(playback.loop, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(playback.playing, isFalse);

    // 재생 속도: 누르면 목록이 열리고, 고르면 바뀐다.
    expect(find.text('1×'), findsOneWidget);
    await tester.tap(find.byTooltip('재생 속도'));
    await tester.pumpAndSettle();
    expect(find.text('0.5×'), findsOneWidget);
    await tester.tap(find.widgetWithText(PopupMenuItem<double>, '2×'));
    await tester.pumpAndSettle();
    expect(playback.speed, 2);
    expect(find.text('2×'), findsOneWidget);

    await tester.tap(find.text('복사'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 2));
    expect([closed, copied], [1, 1]);
    expect(tester.takeException(), isNull);
    playback.pause();
    await tester.pumpWidget(const SizedBox());
  });
}
