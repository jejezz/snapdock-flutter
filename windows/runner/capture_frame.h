#ifndef RUNNER_CAPTURE_FRAME_H_
#define RUNNER_CAPTURE_FRAME_H_

// 영상(MP4)의 한 장면을 원본 크기 그대로 뽑는다 (Media Foundation의 IMFSourceReader).

#include <cstdint>
#include <string>

#include "capture_common.h"

namespace snapdock {

// [path] 영상의 [position_ms] 장면을 [out]에 담는다. 열 수 없거나 장면이 없으면 false.
// 위치는 영상 안(플레이어가 마지막 프레임까지만 가므로 항상 안)이어야 한다.
bool ReadVideoFrame(const std::wstring& path, int64_t position_ms, Bgra* out);

}  // namespace snapdock

#endif  // RUNNER_CAPTURE_FRAME_H_
