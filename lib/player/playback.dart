import 'package:flutter/widgets.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../viewer/viewer_content.dart';

/// 플레이어가 다루는 재생 하나. 화면([PlayerView])은 이것만 알아서, GIF와 영상이 같은 조작을 쓴다.
abstract class Playback extends ChangeNotifier implements ViewerContent {
  Playback(this.item);

  /// 열 때의 항목 (복사·저장은 이 파일을 쓴다).
  final CaptureItem item;

  @override
  int get itemId => item.id;

  /// 재생은 항목을 바꾸지 않는다.
  @override
  Future<CaptureItem?> commit(CaptureController captures) async => captures.itemById(itemId);

  /// 그림의 크기(픽셀).
  Size get size;

  Duration get position;
  Duration get duration;

  /// 프레임 단위로 보여 줄 위치 (`12 / 80`). 없으면 null.
  String? get frameLabel => null;

  bool get playing;

  /// 고를 수 있는 재생 속도. 1이 원래 속도.
  static const speeds = [0.5, 1.0, 2.0];

  /// 지금 재생 속도. 위치와 길이는 영상의 시간 그대로이고, 흐르는 빠르기만 바뀐다.
  double get speed;

  void setSpeed(double speed);

  /// 끝에서 처음으로 돌아가는가. 녹화가 짧아서 처음에는 켠다.
  bool get loop;

  /// 끝에서 멈춰 있으면 처음부터 재생한다.
  void play();
  void pause();
  void toggle() => playing ? pause() : play();
  void toggleLoop();

  /// [position]의 장면으로 옮긴다. 재생 중이면 거기서 이어 재생한다.
  Future<void> seek(Duration position);

  /// 멈추고 프레임을 [delta]만큼 옮긴다.
  Future<void> step(int delta);

  /// 지금 장면을 원본 크기의 PNG로 뽑는다. 뽑지 못하면 null.
  Future<VideoFrame?> currentFrame(CaptureController captures);

  /// 지금 장면.
  Widget buildPicture(BuildContext context);
}
