#include "flutter_window.h"

#include <optional>

#include "capture_channel.h"
#include "flutter/generated_plugin_registrant.h"
#include "single_instance.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

// window_manager의 destroy()는 PostQuitMessage(0)만 부른다. 그러면 메시지 루프가 먼저 끝나고
// 창이 살아 있는 채로 이 소멸자가 돈다. 멤버(flutter_controller_)가 해제되는 도중 창 프로시저로
// 메시지가 다시 들어와 반쯤 해제된 컨트롤러를 건드리면 flutter_windows.dll에서 크래시하고,
// 그 덤프를 쓰는 동안 종료가 수십 초 걸렸다. 컨트롤러를 먼저 비우고(OnDestroy) 창을 닫는다.
FlutterWindow::~FlutterWindow() {
  Destroy();
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  title_bar_ = std::make_unique<TitleBar>(
      flutter_controller_->engine()->messenger(), GetHandle());
  snapdock::RegisterCaptureChannel(flutter_controller_->engine()->messenger(), GetHandle());
  snapdock::MarkMainWindow(GetHandle(), flutter_controller_->engine()->messenger());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // window_manager가 창 표시를 맡는다(main.dart: 배치가 끝나고 첫 프레임이 그려진 뒤에
  // show()를 부른다). 여기서 첫 프레임에 바로 보여버리면, 아직 최종 모니터·배율로 옮기기 전의
  // 창이 먼저 보였다가 자리 잡으며 커졌다 줄었다 하는 게 비친다 (window_manager README
  // "Make sure you don't call Show() in windows/runner/flutter_window.cpp").

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  snapdock::UnmarkMainWindow(GetHandle());
  title_bar_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Before anything that may consume the message (plugins included).
  if (title_bar_) {
    title_bar_->HandleMessage(message, wparam);
  }

  // 작업 표시줄 등에서 두 번째로 실행한 프로세스가 보낸 "앞으로 나와라" 신호.
  if (message == snapdock::ActivateInstanceMessage()) {
    snapdock::NotifyActivated();
    return 0;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
