import 'dart:typed_data';
import 'dart:ui' as ui;

import 'edit_document.dart';

/// 문서를 [canvas]에 원본 픽셀 크기로 그린다. 화면 미리보기와 내보내기가 같은 함수를 쓴다.
void paintDocument(
  ui.Canvas canvas,
  ui.Image source,
  EditDocument document, {
  ui.FilterQuality filterQuality = ui.FilterQuality.none,
}) {
  final size = ui.Size(source.width.toDouble(), source.height.toDouble());
  canvas.save();
  canvas.transform(document.transform.matrix(size));
  canvas.drawImage(source, ui.Offset.zero, ui.Paint()..filterQuality = filterQuality);
  // 도형은 원본 좌표라서 이미지와 같은 변형 안에서 그린다.
  for (final shape in document.shapes) {
    shape.paint(canvas);
  }
  canvas.restore();
}

/// 문서를 원본 해상도의 PNG로 만든다. 투명한 부분은 그대로 남는다.
Future<Uint8List> renderPng(ui.Image source, EditDocument document) async {
  final out = document.transform.outputSize(ui.Size(source.width.toDouble(), source.height.toDouble()));
  final recorder = ui.PictureRecorder();
  paintDocument(ui.Canvas(recorder), source, document);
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
