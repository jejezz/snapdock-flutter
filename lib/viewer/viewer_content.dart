import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';

/// 창에 띄워 놓고 보거나 고치는 것(편집기, 플레이어) 하나.
abstract interface class ViewerContent {
  /// 보고 있는 캡처 항목.
  int get itemId;

  /// 바꾼 것을 항목에 반영하고 그 항목을 돌려준다. 바꾼 것이 없으면 그대로, 항목이 없으면 null.
  Future<CaptureItem?> commit(CaptureController captures);

  void dispose();
}
