import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// 캔버스에서 그림을 얼마나 크게, 어디에 보여 줄지. 문서와 상관없는 보기 상태라 저장하지 않는다.
///
/// 배율 [zoom]은 "그림 1픽셀 = 화면 1픽셀"이 1(100%)이다. 처음은 **화면 맞춤**이고, 맞춤은 창 크기를
/// 따라가며 100%보다 크게 늘리지 않는다.
class EditorViewport extends ChangeNotifier {
  /// 그림과 캔버스 가장자리 사이의 여백(논리 픽셀).
  static const padding = 16.0;
  static const minZoom = 0.1;
  static const maxZoom = 8.0;

  /// 확대·축소 단추가 멈추는 배율.
  static const steps = [0.1, 0.25, 1 / 3, 0.5, 2 / 3, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0];

  /// null이면 화면 맞춤.
  double? _zoom;

  /// 가운데에서 얼마나 옮겼는가(논리 픽셀).
  Offset _pan = Offset.zero;

  Size _box = Size.zero;
  Size _image = const Size(1, 1);
  double _pixelRatio = 1;

  bool get isFit => _zoom == null;

  /// 캔버스와 그림의 크기를 알려 준다. 화면을 그리는 중에 부르므로 알리지 않는다.
  void measure({required Size box, required Size image, required double pixelRatio}) {
    _box = box;
    _image = image;
    _pixelRatio = pixelRatio;
  }

  double get _fitZoom {
    final fit = math.min((_box.width - padding * 2) / _image.width, (_box.height - padding * 2) / _image.height);
    return math.max(math.min(1.0, fit * _pixelRatio), 0.001);
  }

  /// 지금 배율. 1이 100%.
  double get zoom => _zoom ?? _fitZoom;

  /// 아주 큰 그림은 맞춤 배율까지는 줄일 수 있다.
  double get _lowest => math.min(minZoom, _fitZoom);

  bool get canZoomIn => zoom < maxZoom - 1e-9;
  bool get canZoomOut => zoom > _lowest + 1e-9;

  /// 그림 1픽셀이 차지하는 논리 픽셀.
  double get scale => zoom / _pixelRatio;

  /// 그림의 왼쪽 위가 놓이는 곳.
  Offset get origin => _centered(scale) + _clamp(_pan, scale);

  Offset _centered(double scale) => Offset((_box.width - _image.width * scale) / 2, (_box.height - _image.height * scale) / 2);

  /// 그림이 캔버스보다 큰 방향으로만, 가장자리가 여백 안으로 들어올 때까지 옮긴다.
  Offset _clamp(Offset pan, double scale) {
    double axis(double value, double image, double box) {
      final reach = math.max(0.0, (image * scale - box) / 2 + padding);
      return image * scale <= box - padding * 2 ? 0 : value.clamp(-reach, reach);
    }

    return Offset(axis(pan.dx, _image.width, _box.width), axis(pan.dy, _image.height, _box.height));
  }

  /// 옮길 수 있는가 (그림이 캔버스보다 큰가).
  bool get canPan => _image.width * scale > _box.width - padding * 2 || _image.height * scale > _box.height - padding * 2;

  void fit() {
    _zoom = null;
    _pan = Offset.zero;
    notifyListeners();
  }

  void actualSize() => setZoom(1);

  void zoomIn() => setZoom(steps.firstWhere((s) => s > zoom * 1.001, orElse: () => maxZoom));

  void zoomOut() => setZoom(steps.lastWhere((s) => s < zoom / 1.001, orElse: () => _lowest));

  void zoomBy(double factor, {Offset? focus}) => setZoom(zoom * factor, focus: focus);

  /// 배율을 바꾼다. [focus](캔버스 좌표, 없으면 가운데) 밑의 그림은 그 자리에 남는다.
  void setZoom(double value, {Offset? focus}) {
    final next = value.clamp(_lowest, maxZoom);
    final at = focus ?? _box.center(Offset.zero);
    final point = (at - origin) / scale;
    final nextScale = next / _pixelRatio;
    _zoom = next;
    _pan = _clamp(at - point * nextScale - _centered(nextScale), nextScale);
    notifyListeners();
  }

  void panBy(Offset delta) {
    final next = _clamp(_clamp(_pan, scale) + delta, scale);
    if (next == _pan) return;
    _pan = next;
    notifyListeners();
  }
}
