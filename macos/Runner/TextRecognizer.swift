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

    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["ko-KR", "en-US"]
    request.usesLanguageCorrection = true
    try VNImageRequestHandler(cgImage: image).perform([request])

    let size = CGSize(width: image.width, height: image.height)
    let lines: [[String: Any]] = (request.results ?? []).compactMap { observation in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      return ["text": candidate.string, "words": words(of: candidate, in: size)]
    }
    return ["lines": lines]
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
