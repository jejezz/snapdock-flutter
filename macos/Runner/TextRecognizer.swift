import CoreGraphics
import Foundation
import ImageIO
import Vision

/// 이미지에서 글자를 읽는다 (Vision, 기기 안에서만 처리한다). Windows의 text_recognizer.cpp에 해당한다.
///
/// 돌려주는 맵: `{lines: [{text, words: [{text, x, y, width, height}]}]}`. 좌표는 이미지 픽셀(왼쪽 위 원점).
enum TextRecognizer {
  enum Failure: Error { case badImage }

  /// 오래 걸리므로 메인 스레드 밖에서 부른다.
  static func recognize(png: Data) throws -> [String: Any] {
    guard let source = CGImageSourceCreateWithData(png as CFData, nil),
          let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let image = flatten(decoded)
    else { throw Failure.badImage }

    let observations: [VNRecognizedTextObservation]
    do {
      observations = try observe(image, cpuOnly: false)
    } catch {
      // 앱이 켜진 동안 Vision의 모델 캐시(~/Library/Caches/<번들 ID>)가 지워지면 앱을 다시 켤 때까지 계속 실패한다.
      // CPU로는 그 캐시 없이도 읽는다.
      NSLog("Snapdock: text recognition failed, retrying on the CPU: \(error)")
      observations = try observe(image, cpuOnly: true)
    }

    let size = CGSize(width: image.width, height: image.height)
    let lines: [[String: Any]] = observations.compactMap { observation in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      return ["text": candidate.string, "words": words(of: candidate, in: size)]
    }
    return ["lines": lines]
  }

  private static func observe(_ image: CGImage, cpuOnly: Bool) throws -> [VNRecognizedTextObservation] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["ko-KR", "en-US"]
    request.usesLanguageCorrection = true
    if cpuOnly {
      for (stage, devices) in try request.supportedComputeStageDevices {
        let cpu = devices.first { if case .cpu = $0 { return true } else { return false } }
        if let cpu { request.setComputeDevice(cpu, for: stage) }
      }
    }
    try VNImageRequestHandler(cgImage: image).perform([request])
    return request.results ?? []
  }

  private static func words(of candidate: VNRecognizedText, in size: CGSize) -> [[String: Any]] {
    candidate.string.split(whereSeparator: \.isWhitespace).compactMap { word in
      guard let box = try? candidate.boundingBox(for: word.startIndex..<word.endIndex)?.boundingBox else { return nil }
      // Vision은 0~1 좌표에 왼쪽 아래 원점이다.
      return [
        "text": String(word),
        "x": Double(box.minX * size.width),
        "y": Double((1 - box.maxY) * size.height),
        "width": Double(box.width * size.width),
        "height": Double(box.height * size.height),
      ]
    }
  }

  /// 투명한 부분(원형 캡처의 바깥)을 흰색으로 채운다.
  private static func flatten(_ image: CGImage) -> CGImage? {
    guard let context = CGContext(
      data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return nil }
    let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(rect)
    context.draw(image, in: rect)
    return context.makeImage()
  }
}
