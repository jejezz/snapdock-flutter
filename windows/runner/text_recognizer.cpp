#include "text_recognizer.h"

#include "capture_common.h"

#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>
#include <winrt/Windows.System.UserProfile.h>

#include <cstring>
#include <memory>
#include <thread>
#include <utility>

namespace snapdock {
namespace {

using winrt::Windows::Globalization::Language;
using winrt::Windows::Graphics::Imaging::BitmapPixelFormat;
using winrt::Windows::Graphics::Imaging::SoftwareBitmap;
using winrt::Windows::Media::Ocr::OcrEngine;

constexpr UINT kWmDone = WM_APP + 1;
constexpr wchar_t kClassName[] = L"SnapdockTextRecognizer";

struct Job {
  std::vector<uint8_t> png;
  std::function<void(const TextOutcome&)> done;
  TextOutcome outcome;
};

LRESULT CALLBACK WndProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
  if (message == kWmDone) {
    std::unique_ptr<Job> job(reinterpret_cast<Job*>(lparam));
    job->done(job->outcome);
    return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

// 작업 스레드의 결과를 메인 스레드로 넘겨받는 메시지 전용 창.
HWND ReplyWindow() {
  static HWND window = [] {
    WNDCLASSW wc = {};
    wc.lpfnWndProc = WndProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = kClassName;
    RegisterClassW(&wc);
    return CreateWindowExW(0, kClassName, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, wc.hInstance, nullptr);
  }();
  return window;
}

bool IsKorean(const winrt::hstring& tag) {
  return tag.size() >= 2 && _wcsnicmp(tag.c_str(), L"ko", 2) == 0 && (tag.size() == 2 || tag.c_str()[2] == L'-');
}

// 한국어 엔진은 영어도 읽으므로 사용자가 한국어를 쓰면 먼저 고른다.
OcrEngine CreateEngine(bool* korean_missing) {
  bool uses_korean = PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_KOREAN;
  for (const auto& tag : winrt::Windows::System::UserProfile::GlobalizationPreferences::Languages()) {
    if (IsKorean(tag)) uses_korean = true;
  }
  if (uses_korean) {
    Language korean(L"ko");
    if (OcrEngine::IsLanguageSupported(korean)) {
      if (OcrEngine engine = OcrEngine::TryCreateFromLanguage(korean)) return engine;
    }
    *korean_missing = true;
  }
  if (OcrEngine engine = OcrEngine::TryCreateFromUserProfileLanguages()) return engine;
  for (const auto& language : OcrEngine::AvailableRecognizerLanguages()) {
    if (OcrEngine engine = OcrEngine::TryCreateFromLanguage(language)) return engine;
  }
  return nullptr;
}

// 투명한 부분(원형 캡처의 바깥)을 흰색으로 채운다.
void Flatten(Bgra* image) {
  for (size_t i = 0; i + 3 < image->pixels.size(); i += 4) {
    uint8_t* p = &image->pixels[i];
    const int a = p[3];
    if (a == 255) continue;
    for (int c = 0; c < 3; ++c) p[c] = static_cast<uint8_t>((p[c] * a + 255 * (255 - a)) / 255);
    p[3] = 255;
  }
}

// 긴 변이 limit를 넘으면 최근접으로 줄인다. 돌려주는 값은 줄인 비율(1 이하).
double FitInto(Bgra* image, int limit) {
  const int side = max(image->width, image->height);
  if (side <= limit) return 1.0;
  const double scale = static_cast<double>(limit) / side;
  Bgra out;
  out.width = max(1, static_cast<int>(image->width * scale));
  out.height = max(1, static_cast<int>(image->height * scale));
  out.pixels.resize(static_cast<size_t>(out.width) * out.height * 4);
  for (int y = 0; y < out.height; ++y) {
    const size_t sy = min(image->height - 1, static_cast<int>(y / scale));
    for (int x = 0; x < out.width; ++x) {
      const size_t sx = min(image->width - 1, static_cast<int>(x / scale));
      memcpy(&out.pixels[(static_cast<size_t>(y) * out.width + x) * 4],
             &image->pixels[(sy * image->width + sx) * 4], 4);
    }
  }
  *image = std::move(out);
  return scale;
}

void Recognize(const std::vector<uint8_t>& png, TextOutcome* out) {
  Bgra image;
  if (!DecodePng(png, &image)) {
    out->error = "could not decode the image";
    return;
  }
  Flatten(&image);

  OcrEngine engine = CreateEngine(&out->korean_missing);
  if (!engine) {
    // 인식 언어가 하나도 없다. 한국어 사용자에게는 설치 안내를 보여 준다.
    out->ok = out->korean_missing;
    out->error = "no OCR language is installed";
    return;
  }

  const double scale = FitInto(&image, static_cast<int>(OcrEngine::MaxImageDimension()));
  winrt::Windows::Storage::Streams::DataWriter writer;
  writer.WriteBytes(winrt::array_view<const uint8_t>(image.pixels.data(),
                                                     image.pixels.data() + image.pixels.size()));
  SoftwareBitmap bitmap(BitmapPixelFormat::Bgra8, image.width, image.height,
                        winrt::Windows::Graphics::Imaging::BitmapAlphaMode::Premultiplied);
  bitmap.CopyFromBuffer(writer.DetachBuffer());

  const auto recognized = engine.RecognizeAsync(bitmap).get();
  for (const auto& line : recognized.Lines()) {
    TextLine l;
    l.text = line.Text().c_str();
    for (const auto& word : line.Words()) {
      const auto r = word.BoundingRect();
      l.words.push_back({word.Text().c_str(), r.X / scale, r.Y / scale, r.Width / scale, r.Height / scale});
    }
    out->lines.push_back(std::move(l));
  }
  out->ok = true;
}

void Run(Job* job) {
  bool initialized = false;
  try {
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    initialized = true;
    Recognize(job->png, &job->outcome);
  } catch (const winrt::hresult_error& e) {
    job->outcome.ok = false;
    job->outcome.error = winrt::to_string(e.message());
  } catch (...) {
    job->outcome.ok = false;
    job->outcome.error = "text recognition failed";
  }
  if (initialized) winrt::uninit_apartment();
}

}  // namespace

void RecognizeText(std::vector<uint8_t> png, std::function<void(const TextOutcome&)> done) {
  HWND window = ReplyWindow();
  auto job = std::make_unique<Job>();
  job->png = std::move(png);
  job->done = std::move(done);
  if (!window) {
    job->outcome.error = "could not create the reply window";
    job->done(job->outcome);
    return;
  }
  std::thread([window, job = job.release()] {
    Run(job);
    // 앱이 끝나는 중이라 창이 없으면 결과를 버린다. done은 메인 스레드 것이라 여기서 지우지 않는다.
    PostMessageW(window, kWmDone, 0, reinterpret_cast<LPARAM>(job));
  }).detach();
}

}  // namespace snapdock
