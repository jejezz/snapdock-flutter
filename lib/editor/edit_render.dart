import 'dart:typed_data';
import 'dart:ui' as ui;

import 'edit_document.dart';

/// 문서를 [canvas]에 결과 픽셀 크기로 그린다. 화면 미리보기와 내보내기가 같은 함수를 쓴다.
void paintDocument(
  ui.Canvas canvas,
  ui.Image source,
  EditDocument document, {
  ui.FilterQuality filterQuality = ui.FilterQuality.none,
  Set<int> hidden = const {},
}) {
  final size = ui.Size(source.width.toDouble(), source.height.toDouble());
  final crop = document.cropRect(size);
  canvas.save();
  canvas.transform(document.matrix(size));
  canvas.drawImageRect(source, crop, crop, ui.Paint()..filterQuality = filterQuality);
  // 도형은 원본 좌표라서 이미지와 같은 변형 안에서 그린다. 잘라 낸 곳으로 삐져나온 부분은 그리지 않는다.
  canvas.clipRect(crop);
  for (var i = 0; i < document.shapes.length; i++) {
    // 입력 칸에서 고치는 글자는 칸이 대신 보여 주므로 그리지 않는다.
    if (!hidden.contains(i)) document.shapes[i].paint(canvas, source: source);
  }
  canvas.restore();
}

/// 문서를 결과 해상도의 PNG로 만든다. 투명한 부분은 그대로 남는다.
Future<Uint8List> renderPng(ui.Image source, EditDocument document) async {
  final out = document.outputSize(ui.Size(source.width.toDouble(), source.height.toDouble()));
  // 크기를 바꾸지 않으면 픽셀을 그대로 옮기고, 줄일 때는 고르게 섞고 키울 때는 부드럽게 잇는다.
  final quality = !document.isResized
      ? ui.FilterQuality.none
      : (document.scaleX < 1 || document.scaleY < 1 ? ui.FilterQuality.medium : ui.FilterQuality.high);
  final recorder = ui.PictureRecorder();
  paintDocument(ui.Canvas(recorder), source, document, filterQuality: quality);
  final picture = recorder.endRecording();
  final image = await picture.toImage(out.width.round(), out.height.round());
  picture.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('could not encode the edited image');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    image.dispose();
  }
}
