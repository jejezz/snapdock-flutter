#ifndef RUNNER_TEXT_RECOGNIZER_H_
#define RUNNER_TEXT_RECOGNIZER_H_

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

namespace snapdock {

// 좌표는 이미지 픽셀(왼쪽 위 원점).
struct TextWord {
  std::wstring text;
  double x = 0, y = 0, width = 0, height = 0;
};

struct TextLine {
  std::wstring text;
  std::vector<TextWord> words;
};

struct TextOutcome {
  bool ok = false;
  std::string error;
  std::vector<TextLine> lines;
  // 사용자가 한국어를 쓰는데 한국어 인식 구성 요소가 설치돼 있지 않다.
  bool korean_missing = false;
};

// 이미지의 글자를 읽는다 (Windows.Media.Ocr, 기기 안에서만 처리한다). macOS의 TextRecognizer.swift에 해당한다.
// 메인 스레드에서 부른다. 인식은 작업 스레드에서 하고 done은 메인 스레드에서 불린다.
void RecognizeText(std::vector<uint8_t> png, std::function<void(const TextOutcome&)> done);

}  // namespace snapdock

#endif  // RUNNER_TEXT_RECOGNIZER_H_
