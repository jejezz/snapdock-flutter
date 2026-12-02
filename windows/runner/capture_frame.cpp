#include "capture_frame.h"

#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <propvarutil.h>
#include <wrl/client.h>

#include <cstring>

namespace snapdock {
namespace {

using Microsoft::WRL::ComPtr;

// 시각이 이만큼(100ns 단위) 안이면 목표 장면으로 본다. 30fps 프레임 하나의 절반보다 조금 크다.
constexpr LONGLONG kTolerance = 200000;
// 탐색한 자리에서 목표까지 읽어 넘길 샘플의 최대 수 (키프레임 사이가 길어도 멈추지 않게).
constexpr int kMaxSkipped = 600;

struct MfSession {
  bool ok = false;
  MfSession() { ok = SUCCEEDED(MFStartup(MF_VERSION, MFSTARTUP_LITE)); }
  ~MfSession() {
    if (ok) MFShutdown();
  }
};

}  // namespace

bool ReadVideoFrame(const std::wstring& path, int64_t position_ms, Bgra* out) {
  MfSession mf;
  if (!mf.ok) return false;

  ComPtr<IMFAttributes> attributes;
  if (FAILED(MFCreateAttributes(&attributes, 1))) return false;
  // H.264(YUV)를 RGB로 바꿔 주는 변환기를 리더가 붙이게 한다.
  attributes->SetUINT32(MF_SOURCE_READER_ENABLE_VIDEO_PROCESSING, TRUE);

  ComPtr<IMFSourceReader> reader;
  if (FAILED(MFCreateSourceReaderFromURL(path.c_str(), attributes.Get(), &reader))) return false;

  reader->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE);
  reader->SetStreamSelection(MF_SOURCE_READER_FIRST_VIDEO_STREAM, TRUE);

  ComPtr<IMFMediaType> wanted;
  if (FAILED(MFCreateMediaType(&wanted))) return false;
  wanted->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  wanted->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32);
  if (FAILED(reader->SetCurrentMediaType(MF_SOURCE_READER_FIRST_VIDEO_STREAM, nullptr, wanted.Get()))) return false;

  const LONGLONG target = position_ms * 10000LL;
  if (target > 0) {
    PROPVARIANT position;
    PropVariantInit(&position);
    position.vt = VT_I8;
    position.hVal.QuadPart = target;
    const HRESULT seek = reader->SetCurrentPosition(GUID_NULL, position);
    PropVariantClear(&position);
    if (FAILED(seek)) return false;
  }

  // 탐색은 목표 앞의 키프레임에서 시작할 수 있으므로, 목표 시각에 닿는 첫 샘플까지 읽는다.
  // 끝을 넘겼으면 마지막으로 읽은 샘플을 쓴다.
  ComPtr<IMFSample> chosen;
  for (int i = 0; i < kMaxSkipped; i++) {
    DWORD flags = 0;
    LONGLONG stamp = 0;
    ComPtr<IMFSample> sample;
    const HRESULT hr =
        reader->ReadSample(MF_SOURCE_READER_FIRST_VIDEO_STREAM, 0, nullptr, &flags, &stamp, &sample);
    if (FAILED(hr) || (flags & MF_SOURCE_READERF_ERROR)) break;
    if (sample) {
      chosen = sample;
      if (stamp + kTolerance >= target) break;
    }
    if (flags & MF_SOURCE_READERF_ENDOFSTREAM) break;
  }
  if (!chosen) return false;

  ComPtr<IMFMediaType> actual;
  if (FAILED(reader->GetCurrentMediaType(MF_SOURCE_READER_FIRST_VIDEO_STREAM, &actual))) return false;
  UINT32 width = 0, height = 0;
  if (FAILED(MFGetAttributeSize(actual.Get(), MF_MT_FRAME_SIZE, &width, &height)) || width == 0 || height == 0) return false;

  ComPtr<IMFMediaBuffer> buffer;
  if (FAILED(chosen->ConvertToContiguousBuffer(&buffer))) return false;

  // H.264는 16의 배수로 부호화되어 보이는 영역(display aperture)이 더 작을 수 있다. 재생과 같은 크기로 자른다.
  UINT32 crop_x = 0, crop_y = 0, out_w = width, out_h = height;
  MFVideoArea area = {};
  if (SUCCEEDED(actual->GetBlob(MF_MT_MINIMUM_DISPLAY_APERTURE, reinterpret_cast<UINT8*>(&area), sizeof(area), nullptr))) {
    const UINT32 x = static_cast<UINT32>(area.OffsetX.value), y = static_cast<UINT32>(area.OffsetY.value);
    const UINT32 w = static_cast<UINT32>(area.Area.cx), h = static_cast<UINT32>(area.Area.cy);
    if (w > 0 && h > 0 && x + w <= width && y + h <= height) {
      crop_x = x;
      crop_y = y;
      out_w = w;
      out_h = h;
    }
  }

  out->width = static_cast<int>(out_w);
  out->height = static_cast<int>(out_h);
  out->pixels.assign(static_cast<size_t>(out_w) * out_h * 4, 0);

  // 2D 버퍼는 첫 줄 위치와 줄 간격(음수면 아래서부터 쌓인 것)을 알려 주어 방향을 따로 챙기지 않아도 된다.
  const size_t row = static_cast<size_t>(width) * 4;
  const size_t out_row = static_cast<size_t>(out_w) * 4;
  const size_t skip = static_cast<size_t>(crop_x) * 4;
  ComPtr<IMF2DBuffer> flat;
  if (SUCCEEDED(buffer.As(&flat))) {
    BYTE* first = nullptr;
    LONG pitch = 0;
    if (FAILED(flat->Lock2D(&first, &pitch)) || !first) return false;
    for (UINT32 y = 0; y < out_h; y++) {
      memcpy(&out->pixels[y * out_row], first + static_cast<LONGLONG>(crop_y + y) * pitch + skip, out_row);
    }
    flat->Unlock2D();
  } else {
    // RGB 버퍼는 보통 아래서부터 쌓여 있다(DIB).
    BYTE* data = nullptr;
    DWORD length = 0;
    if (FAILED(buffer->Lock(&data, nullptr, &length)) || !data) return false;
    if (length < row * height) {
      buffer->Unlock();
      return false;
    }
    UINT32 stride = 0;
    const bool bottom_up = FAILED(actual->GetUINT32(MF_MT_DEFAULT_STRIDE, &stride)) || static_cast<INT32>(stride) < 0;
    for (UINT32 y = 0; y < out_h; y++) {
      const UINT32 at = crop_y + y;
      memcpy(&out->pixels[y * out_row], data + (bottom_up ? height - 1 - at : at) * row + skip, out_row);
    }
    buffer->Unlock();
  }
  // RGB32의 알파 바이트는 0으로 오므로 불투명하게 채운다.
  for (size_t i = 3; i < out->pixels.size(); i += 4) out->pixels[i] = 255;
  return true;
}

}  // namespace snapdock
