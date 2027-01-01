import AVFoundation
import Cocoa
import FlutterMacOS
import ServiceManagement

/// Flutter와 네이티브 캡처를 잇는 MethodChannel.
///
///   permissionStatus   -> Bool        화면 기록 권한이 있는가
///   requestPermission  -> Bool        시스템 권한 요청을 띄운다
///   openPermissionSettings            시스템 설정의 화면 기록 항목을 연다
///   captureRegion {shape}  -> Map?    영역을 고르게 한다. 취소하면 null
///   copyImage {png}                   PNG를 클립보드에 넣는다
///   frameAt {path, ms} -> Map?        영상의 한 장면을 원본 크기 PNG로 ({png, width, height}). 못 뽑으면 null
///   recognizeText {png} -> Map        글자를 읽는다 (TextRecognizer)
enum CaptureChannel {
  static let name = "art.zoomon.snapdock/capture"

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "permissionStatus":
        result(CGPreflightScreenCaptureAccess())
      case "requestPermission":
        result(CGRequestScreenCaptureAccess())
      case "openPermissionSettings":
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
          NSWorkspace.shared.open(url)
        }
        result(nil)
      case "captureRegion":
        let args = call.arguments as? [String: Any]
        let shape = CaptureShape(rawValue: args?["shape"] as? String ?? "") ?? .rect
        Task { @MainActor in
          CaptureOverlayController.shared.run(shape: shape) { outcome in
            respond(outcome, to: result)
          }
        }
#if DEBUG
      case "demoBackdrop":
        let rect = (call.arguments as? [Double]).flatMap { $0.count == 4 ? CGRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) : nil }
        Task { @MainActor in
          if let rect { DemoBackdrop.show(rect) } else { DemoBackdrop.hide() }
          result(nil)
        }
#endif
      case "stopRecording":
        Task { @MainActor in RecordingSession.stopCurrent() }
        result(nil)
      case "configure":
        let args = call.arguments as? [String: Any]
        if let seconds = args?["maxSeconds"] as? Int { CaptureConfig.maxRecordingSeconds = Double(max(1, seconds)) }
        CaptureConfig.imageDirectory = (args?["imageDir"] as? String).map { URL(fileURLWithPath: $0, isDirectory: true) }
        CaptureConfig.videoDirectory = (args?["videoDir"] as? String).map { URL(fileURLWithPath: $0, isDirectory: true) }
        CaptureConfig.workDirectory = (args?["workDir"] as? String).map { URL(fileURLWithPath: $0, isDirectory: true) }
        CaptureConfig.embedMetadata = args?["embedMetadata"] as? Bool ?? false
        result(nil)
      case "launchAtLoginEnabled":
        result(SMAppService.mainApp.status == .enabled)
      case "setLaunchAtLogin":
        let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? false
        do {
          if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
          result(SMAppService.mainApp.status == .enabled)
        } catch {
          result(FlutterError(code: "login_item", message: error.localizedDescription, details: nil))
        }
      case "openFolder":
        let kind = (call.arguments as? [String: Any])?["kind"] as? String
        openSaveFolder(movies: kind == "movies")
        result(nil)
      case "copyFile":
        guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
          result(FlutterError(code: "bad_args", message: "path is required", details: nil))
          return
        }
        copyFileToPasteboard(path)
        result(nil)
      case "saveImage":
        guard let png = ((call.arguments as? [String: Any])?["png"] as? FlutterStandardTypedData)?.data else {
          result(FlutterError(code: "bad_args", message: "png is required", details: nil))
          return
        }
        result(savePNG(png))
      case "saveFile":
        guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
          result(FlutterError(code: "bad_args", message: "path is required", details: nil))
          return
        }
        result(saveFile(path))
      case "frameAt":
        guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
          result(FlutterError(code: "bad_args", message: "path is required", details: nil))
          return
        }
        let ms = (args["ms"] as? NSNumber)?.int64Value ?? 0
        DispatchQueue.global(qos: .userInitiated).async {
          let frame = videoFrame(path: path, ms: ms)
          DispatchQueue.main.async { result(frame) }
        }
      case "recognizeText":
        guard let png = ((call.arguments as? [String: Any])?["png"] as? FlutterStandardTypedData)?.data else {
          result(FlutterError(code: "bad_args", message: "png is required", details: nil))
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let outcome = Result { try TextRecognizer.recognize(png: png) }
          DispatchQueue.main.async {
            switch outcome {
            case .success(let map): result(map)
            case .failure(let error): result(FlutterError(code: "ocr_failed", message: "\(error)", details: nil))
            }
          }
        }
      case "copyImage":
        guard let args = call.arguments as? [String: Any], let png = (args["png"] as? FlutterStandardTypedData)?.data else {
          result(FlutterError(code: "bad_args", message: "png is required", details: nil))
          return
        }
        copyToPasteboard(png)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func respond(_ outcome: Result<CaptureOutcome?, Error>, to result: FlutterResult) {
    switch outcome {
    case .failure(let error):
      if case CaptureError.permissionDenied = error {
        result(FlutterError(code: "permission_denied", message: "Screen recording permission is required", details: nil))
      } else {
        result(FlutterError(code: "capture_failed", message: "\(error)", details: nil))
      }
    case .success(nil):
      result(nil)
    case .success(let outcome?):
      var map: [String: Any] = [
        "action": outcome.action.rawValue,
        "shape": outcome.shape.rawValue,
        "kind": outcome.kind.rawValue,
        "png": FlutterStandardTypedData(bytes: outcome.png),
        "width": outcome.width,
        "height": outcome.height,
      ]
      if outcome.kind == .image {
        switch outcome.action {
        case .copy:
          copyToPasteboard(outcome.png)
        case .save:
          if let path = savePNG(outcome.png) { map["path"] = path }
        case .edit, .text:
          break // 복사도 저장도 하지 않는다. Dart가 PNG를 이어받는다 (편집기, 글자 인식).
        }
      } else {
        map["path"] = outcome.path
        map["durationMs"] = outcome.durationMs
      }
      result(map)
    }
  }

  /// 영상의 [ms] 장면을 원본 크기 PNG로 뽑는다. 방향 정보(회전)는 반영한다.
  private static func videoFrame(path: String, ms: Int64) -> [String: Any]? {
    let generator = AVAssetImageGenerator(asset: AVAsset(url: URL(fileURLWithPath: path)))
    generator.appliesPreferredTrackTransform = true
    // 가까운 키프레임이 아니라 정확히 그 장면을 달라고 한다.
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    let time = CMTime(value: max(0, ms), timescale: 1000)
    guard let image = try? generator.copyCGImage(at: time, actualTime: nil) else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let png = rep.representation(using: .png, properties: [:]) else { return nil }
    return ["png": FlutterStandardTypedData(bytes: png), "width": image.width, "height": image.height]
  }

  private static func copyToPasteboard(_ png: Data) {
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setData(png, forType: .png)
  }

  /// 이미지 또는 영상 저장 폴더를 Finder로 연다. 아직 없으면 만든다.
  private static func openSaveFolder(movies: Bool) {
    guard let folder = CaptureConfig.saveFolder(movies: movies) else { return }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    NSWorkspace.shared.open(folder)
  }

  /// 영상·GIF는 파일 자체를 클립보드에 올린다. Finder나 메신저에 붙여 넣으면 파일로 들어간다.
  private static func copyFileToPasteboard(_ path: String) {
    let url = URL(fileURLWithPath: path)
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.writeObjects([url as NSURL])
    if url.pathExtension.lowercased() == "gif", let data = try? Data(contentsOf: url) {
      pb.setData(data, forType: NSPasteboard.PasteboardType("com.compuserve.gif"))
    }
  }

  /// 임시 폴더의 녹화 파일을 저장 폴더로 복사한다. 영상은 영상 폴더, GIF는 이미지 폴더로 간다.
  private static func saveFile(_ path: String) -> String? {
    let source = URL(fileURLWithPath: path)
    let isGIF = source.pathExtension.lowercased() == "gif"
    guard let folder = CaptureConfig.saveFolder(movies: !isGIF) else { return nil }
    let target = folder.appendingPathComponent(source.lastPathComponent)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
      try FileManager.default.copyItem(at: source, to: target)
      return target.path
    } catch {
      return nil
    }
  }

  /// 이미지 폴더에 `Snapdock 2026-10-21 14.03.05.png` 형태로 저장한다.
  private static func savePNG(_ png: Data) -> String? {
    guard let folder = CaptureConfig.saveFolder(movies: false) else { return nil }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
    let file = folder.appendingPathComponent("Snapdock \(formatter.string(from: Date())).png")
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try png.write(to: file, options: .atomic)
      return file.path
    } catch {
      return nil
    }
  }
}

// MARK: - README 데모 (디버그 빌드 전용)
#if DEBUG
/// README 데모를 녹화할 영역을 깔끔한 배경으로 덮는다. 뒤에 있는 사용자 창이 녹화에 들어가지 않게 하고,
/// 독(메인 창)은 그 위로 올린다. tool/readme/demo.sh가 쓴다.
@MainActor
enum DemoBackdrop {
  private static var window: NSWindow?

  /// `rect`는 화면 좌표(포인트, 왼쪽 위 원점).
  static func show(_ rect: CGRect) {
    let primary = NSScreen.screens[0].frame.height
    let frame = NSRect(x: rect.minX, y: primary - rect.maxY, width: rect.width, height: rect.height)
    let backdrop = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    backdrop.level = NSWindow.Level(rawValue: 4)
    backdrop.isOpaque = true
    backdrop.hasShadow = false
    backdrop.ignoresMouseEvents = true
    backdrop.isReleasedWhenClosed = false
    backdrop.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let view = NSView(frame: NSRect(origin: .zero, size: frame.size))
    view.wantsLayer = true
    let gradient = CAGradientLayer()
    gradient.frame = view.bounds
    gradient.colors = [
      NSColor(srgbRed: 0.93, green: 0.95, blue: 0.99, alpha: 1).cgColor,
      NSColor(srgbRed: 0.84, green: 0.88, blue: 0.97, alpha: 1).cgColor,
    ]
    gradient.startPoint = CGPoint(x: 0, y: 1)
    gradient.endPoint = CGPoint(x: 1, y: 0)
    view.layer?.addSublayer(gradient)
    backdrop.contentView = view
    window = backdrop
    backdrop.orderFrontRegardless()
    for w in NSApp.windows where w is MainFlutterWindow { w.level = NSWindow.Level(rawValue: 5) }
  }

  static func hide() {
    window?.orderOut(nil)
    window = nil
    for w in NSApp.windows where w is MainFlutterWindow { w.level = .floating }
  }
}
#endif
